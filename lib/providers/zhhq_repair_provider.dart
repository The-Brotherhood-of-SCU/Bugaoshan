import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:bugaoshan/injection/injector.dart';
import 'package:bugaoshan/models/repair.dart';
import 'package:bugaoshan/scu_backend/zhhq/zhhq_api_service.dart';
import 'package:bugaoshan/scu_backend/core/auth_state.dart';
import 'package:bugaoshan/scu_backend/core/scu_auth.dart';
import 'package:bugaoshan/scu_backend/core/scu_exceptions.dart';
import 'package:bugaoshan/scu_backend/zhhq/zhhq_auth.dart';
import 'package:bugaoshan/utils/app_logger.dart';
import 'package:bugaoshan/widgets/common/retryable_error_widget.dart';

enum RepairLoadState { idle, loading, loaded, error }

/// 智慧后勤在线报修（zhhq）的会话级状态。
///
/// 页面只读取本 Provider 的地址/项目/工单列表与提交状态；zhhq 会话失效后
/// 的 token 重建、API 重试和旧异步结果屏蔽均由底层认证/API 层及本类负责。
class ZhhqRepairProvider extends ChangeNotifier {
  static const String _tag = 'ZhhqRepairProvider';

  ZhhqRepairProvider(this._api, this._auth, this._scuAuth, {AppLogger? logger})
    : _log = logger ?? getIt<AppLogger>() {
    _lastAuthReady = _auth.isReady;
    _lastScuAuthState = _scuAuth.state;
    _auth.addListener(_onAuthChanged);
    _scuAuth.addListener(_onScuAuthChanged);
    if (_canLoad) {
      final initialGeneration = _generation;
      Future.microtask(() {
        if (_isCurrent(initialGeneration)) {
          unawaited(ensureLoaded());
        }
      });
    }
  }

  final ZhhqApiService _api;
  final ZhhqAuth _auth;
  final ScuAuth _scuAuth;
  final AppLogger _log;

  List<RepairAddress> _addresses = const [];
  List<RepairTicket> _tickets = const [];
  RepairLoadState _state = RepairLoadState.idle;
  LoadErrorType? _error;
  Future<void>? _loadFuture;
  int _generation = 0;

  bool _isSubmitting = false;
  String? _submitError;
  int _operationGeneration = 0;
  bool _lastAuthReady = false;
  AuthState _lastScuAuthState = AuthState.unknown;

  // 工单列表状态（activeTemplateData/list 一次加载全部，无分页）
  bool _isLoadingTickets = false;
  bool _ticketsLoaded = false;
  Future<void>? _ticketsFuture;

  List<RepairAddress> get addresses => List.unmodifiable(_addresses);
  List<RepairTicket> get tickets => List.unmodifiable(_tickets);
  RepairLoadState get state => _state;
  LoadErrorType? get error => _error;
  bool get isSubmitting => _isSubmitting;

  /// 是否正在加载工单列表。
  bool get isLoadingTickets => _isLoadingTickets;

  /// 提交失败时的具体错误文案（服务端返回）；无则 null。
  String? get submitError => _submitError;

  void _onAuthChanged() {
    final ready = _auth.isReady;
    final becameReady = ready && !_lastAuthReady;
    _lastAuthReady = ready;
    if (ready) {
      if (becameReady) {
        unawaited(ensureLoaded());
      }
    } else if (_auth.authFailed) {
      // 认证失败（超时/SSO 失败）：进入错误态供页面显示重试，
      // 避免因 isReady 恒为 false 而无限转圈。
      if (_state != RepairLoadState.error) {
        _state = RepairLoadState.error;
        _error = LoadErrorType.networkError;
        notifyListeners();
      }
    } else {
      clear();
    }
  }

  void _onScuAuthChanged() {
    final current = _scuAuth.state;
    final becameReady =
        current == AuthState.ready && _lastScuAuthState != AuthState.ready;
    _lastScuAuthState = current;
    if (current == AuthState.unknown) {
      // 仅真正登出才清数据；SCU 会话过期（expired，等待 refresh）不清 ——
      // zhhq tokenKey 与 SCU 会话独立，过期期间仍可走快速路径请求。
      clear();
    } else if (becameReady) {
      unawaited(ensureLoaded());
    }
  }

  /// 是否可以发起业务请求：zhhq tokenKey 就绪即可（与 SCU 会话独立）。
  bool get _canLoad => _auth.isReady;

  /// 是否可以发起业务请求（tokenKey 已就绪，不依赖 SCU 会话）。
  bool get isReadyForRequest => _canLoad;

  /// 若当前会话已有数据则复用；显式下拉刷新请使用 [refresh]。
  Future<void> ensureLoaded() => _load(force: false);

  /// 重新请求地址。并发刷新合并为同一个请求。
  Future<void> refresh() => _load(force: true);

  /// 进入页面时调用：确保后勤会话后就绪并加载地址（幂等）。
  ///
  /// 启动阶段不再预热子系统，因此本方法承担首次认证职责。
  Future<void> ensureSession() async {
    if (_canLoad) {
      await ensureLoaded();
      return;
    }
    if (!await _ensureAuthReady()) return;
    await _load(force: false);
  }

  /// 认证失败后重试：重新走 [ZhhqAuth] 认证，成功后强制刷新地址。
  Future<void> retryAuth() async {
    if (!await _ensureAuthReady()) return;
    await _load(force: true);
  }

  /// 确保 zhhq 会话就绪；失败时落错误态并返回 false。
  Future<bool> _ensureAuthReady() async {
    if (_canLoad) return true;
    // 真正登出才不可重试；SCU 会话过期可以（getClient 内部会 refresh）
    if (_scuAuth.state == AuthState.unknown) {
      _state = RepairLoadState.error;
      _error = LoadErrorType.sessionExpired;
      notifyListeners();
      return false;
    }

    _state = RepairLoadState.loading;
    _error = null;
    notifyListeners();

    try {
      await _auth.ensureAuthenticated();
    } on UnauthenticatedException catch (error, logStackTrace) {
      _log.e(
        _tag,
        'ensureSession: 认证失败',
        error: error,
        stackTrace: logStackTrace,
        category: LogCategory.business,
      );
      _state = RepairLoadState.error;
      _error = LoadErrorType.sessionExpired;
      notifyListeners();
      return false;
    } catch (error, logStackTrace) {
      _log.e(
        _tag,
        'ensureSession: 认证失败',
        error: error,
        stackTrace: logStackTrace,
        category: LogCategory.business,
      );
      _state = RepairLoadState.error;
      _error = LoadErrorType.networkError;
      notifyListeners();
      return false;
    }

    if (!_auth.isReady) {
      _state = RepairLoadState.error;
      _error = LoadErrorType.networkError;
      notifyListeners();
      return false;
    }
    return true;
  }

  Future<void> _load({required bool force}) {
    // 不 gate SCU 会话：tokenKey 就绪走快速路径；未就绪时 API 层
    // `_auth.getClient()` 自动走 SSO 自愈（SCU 真登出时页面已由
    // LoginRequiredWidget 拦截，不会到这里）。
    if (!force && _state == RepairLoadState.loaded) {
      return Future<void>.value();
    }
    final existing = _loadFuture;
    if (existing != null) return existing;

    final generation = ++_generation;
    _state = RepairLoadState.loading;
    _error = null;
    notifyListeners();

    Future<void> execute() async {
      try {
        // 只加载地址（快速接口）；工单列表由 [loadTickets] 独立加载，
        // 避免 oneNetPublish/myList 服务端慢（pageSize 大时可达 20s）阻塞页面。
        final addresses = await _api.fetchAddresses();
        if (!_isCurrent(generation)) return;
        _addresses = List.unmodifiable(addresses);
        _state = RepairLoadState.loaded;
        _log.d(
          _tag,
          'loaded: addresses=${addresses.length}',
          category: LogCategory.business,
        );
      } catch (error, logStackTrace) {
        _log.e(
          _tag,
          'execute 失败',
          error: error,
          stackTrace: logStackTrace,
          category: LogCategory.business,
        );
        if (!_isCurrent(generation)) return;
        _state = RepairLoadState.error;
        _error = _mapError(error);
      } finally {
        if (_isCurrent(generation)) {
          _loadFuture = null;
          notifyListeners();
        }
      }
    }

    final future = execute();
    _loadFuture = future;
    return future;
  }

  /// 加载我的报修工单列表。
  ///
  /// 使用 `activeTemplateData/list`（快、返回中文状态），一次加载全部；
  /// 不再需要分页。userId 从常用地址取（[RepairAddress.userId]）。
  ///
  /// 并发语义（单飞）：
  /// - 非 force：已加载则直接返回；有进行中的加载则复用同一个 future。
  /// - force：**等待**进行中的加载完成后重新拉取一次，保证调用方
  ///   （详情页撤回/评价成功后）拿到最新状态，而不是被旧结果吞掉。
  Future<void> loadTickets({bool force = false}) async {
    if (!_canLoad) return;
    if (!force && _ticketsLoaded) return;
    final userId = _addresses.isEmpty ? '' : _addresses.first.userId;
    if (userId.isEmpty) return;

    final inFlight = _ticketsFuture;
    if (inFlight != null) {
      if (!force) return inFlight;
      // force：等当前加载完成后再拉一次（若已是最新则结果相同，无副作用）
      try {
        await inFlight;
      } catch (logError, logStackTrace) {
        _log.e(
          _tag,
          'loadTickets 失败',
          error: logError,
          stackTrace: logStackTrace,
          category: LogCategory.business,
        );
        // 前一次失败不阻塞本次重新拉取
      }
      if (!_canLoad || userId.isEmpty) return;
    }

    final future = _fetchTickets(userId);
    _ticketsFuture = future;
    return future;
  }

  Future<void> _fetchTickets(String userId) async {
    _isLoadingTickets = true;
    notifyListeners();
    try {
      final tickets = await _api.fetchDynamicTickets(userId: userId);
      _tickets = List.unmodifiable(tickets);
      _ticketsLoaded = true;
      _log.d(
        _tag,
        'tickets loaded: ${tickets.length}',
        category: LogCategory.business,
      );
    } catch (error, logStackTrace) {
      _log.e(
        _tag,
        '_fetchTickets 失败',
        error: error,
        stackTrace: logStackTrace,
        category: LogCategory.business,
      );
    } finally {
      _isLoadingTickets = false;
      _ticketsFuture = null;
      notifyListeners();
    }
  }

  /// 获取工单详情（详情页用）。失败抛异常（页面临时展示）。
  Future<RepairTicketDetail> fetchTicketDetail({required String id}) {
    return _api.fetchRepairDetail(id: id);
  }

  /// 查询当前工单是否允许撤回；失败返回 false。
  Future<bool> ifAllowWithdrawRepair({required String id}) async {
    try {
      return await _api.ifAllowWithdrawRepair(id: id);
    } on ScuException catch (logError, logStackTrace) {
      _log.e(
        _tag,
        'ifAllowWithdrawRepair 失败',
        error: logError,
        stackTrace: logStackTrace,
        category: LogCategory.business,
      );
      return false;
    }
  }

  /// 撤回报修工单；成功后工单列表需重新拉取（由调用方触发 force 刷新）。
  Future<void> withdrawRepair({required String id}) async {
    await _api.withdrawRepair(id: id);
    // 标记列表过期：列表展示最新状态需重新拉取（见 _openDetail 返回刷新）。
    // 不在操作点立即 force 拉取——activeTemplateData/list 服务端可能
    // 尚未同步最新状态（评价/撤回写库需短暂时间），过早刷新会拿到旧数据；
    // 返回列表后再刷新（自然间隔数百 ms），才大概率命中已同步的数据。
    _ticketsLoaded = false;
  }

  /// 评价报修工单；成功后工单列表需重新拉取（由调用方触发 force 刷新）。
  Future<void> evaluateRepair({
    required String repairId,
    required List<Map<String, dynamic>> common,
    String content = '',
    List<String> labels = const [],
  }) async {
    await _api.evaluateRepair(
      repairId: repairId,
      common: common,
      content: content,
      labels: labels,
    );
    // 标记列表过期：列表展示最新状态需重新拉取（见 _openDetail 返回刷新）。
    // 不在操作点立即 force 拉取——activeTemplateData/list 服务端可能
    // 尚未同步最新状态（评价/撤回写库需短暂时间），过早刷新会拿到旧数据；
    // 返回列表后再刷新（自然间隔数百 ms），才大概率命中已同步的数据。
    _ticketsLoaded = false;
  }

  /// 获取工单评价项（维修质量/维修态度/维修速度等）。失败返回空列表。
  Future<List<RepairEvaluateProject>> fetchEvaluateProjects() async {
    try {
      return await _api.fetchEvaluateProjects();
    } on ScuException catch (logError, logStackTrace) {
      _log.e(
        _tag,
        'fetchEvaluateProjects 失败',
        error: logError,
        stackTrace: logStackTrace,
        category: LogCategory.business,
      );
      return const [];
    }
  }

  /// 新增常用报修地址，成功后刷新地址列表。
  Future<bool> addAddress({
    required String areaId,
    required String areaName,
    required String addressDetail,
    required String phone,
    String userName = '',
    bool isCommon = false,
  }) async {
    if (!_canLoad || _isSubmitting) return false;

    final generation = ++_operationGeneration;
    _isSubmitting = true;
    _submitError = null;
    notifyListeners();

    try {
      await _api.saveAddress(
        areaId: areaId,
        areaName: areaName,
        addressDetail: addressDetail,
        phone: phone,
        userName: userName,
        isCommon: isCommon,
      );
      if (!_isOperationCurrent(generation)) return false;
      await refresh();
      return _isOperationCurrent(generation);
    } catch (error, logStackTrace) {
      _log.e(
        _tag,
        'addAddress 失败',
        error: error,
        stackTrace: logStackTrace,
        category: LogCategory.business,
      );
      if (_isOperationCurrent(generation)) {
        _submitError = _extractMessage(error);
      }
      return false;
    } finally {
      if (_isOperationCurrent(generation)) {
        _isSubmitting = false;
        notifyListeners();
      }
    }
  }

  /// 上传报修图片，返回服务端 path。失败抛异常（由页面捕获提示）。
  Future<String> uploadImage({required File file}) {
    return _api.uploadImage(file: file);
  }

  /// 提交报修工单，成功后刷新列表。
  Future<bool> submitTicket(Map<String, dynamic> payload) async {
    if (!_canLoad || _isSubmitting) return false;

    final generation = ++_operationGeneration;
    _isSubmitting = true;
    _submitError = null;
    notifyListeners();

    try {
      await _api.submitTicket(payload);
      if (!_isOperationCurrent(generation)) return false;
      // 提交成功后工单列表需重新拉取（下次页面重建时触发）
      _ticketsLoaded = false;
      await refresh();
      return _isOperationCurrent(generation);
    } catch (error, logStackTrace) {
      _log.e(
        _tag,
        'submitTicket 失败',
        error: error,
        stackTrace: logStackTrace,
        category: LogCategory.business,
      );
      if (_isOperationCurrent(generation)) {
        _submitError = _extractMessage(error);
      }
      return false;
    } finally {
      if (_isOperationCurrent(generation)) {
        _isSubmitting = false;
        notifyListeners();
      }
    }
  }

  /// 获取可预约日期。失败返回空列表（页面降级为不选时间）。
  Future<List<String>> fetchBookDates() async {
    try {
      return await _api.fetchBookDates();
    } on ScuException catch (logError, logStackTrace) {
      _log.e(
        _tag,
        'fetchBookDates 失败',
        error: logError,
        stackTrace: logStackTrace,
        category: LogCategory.business,
      );
      return const [];
    }
  }

  /// 获取某日期的可预约时段。失败返回空列表。
  Future<List<String>> fetchBookTimes(String date) async {
    try {
      return await _api.fetchBookTimes(date);
    } on ScuException catch (logError, logStackTrace) {
      _log.e(
        _tag,
        'fetchBookTimes 失败',
        error: logError,
        stackTrace: logStackTrace,
        category: LogCategory.business,
      );
      return const [];
    }
  }

  /// 按区域获取维修项目。失败返回空列表。
  Future<List<RepairProject>> fetchProjects(String areaId) async {
    try {
      return await _api.fetchProjects(areaId);
    } on ScuException catch (logError, logStackTrace) {
      _log.e(
        _tag,
        'fetchProjects 失败',
        error: logError,
        stackTrace: logStackTrace,
        category: LogCategory.business,
      );
      return const [];
    }
  }

  /// 提交前预取维修负责部门（areaId + projectId）。失败返回 null。
  Future<RepairAcceptDept?> fetchAcceptDept({
    required String areaId,
    required String projectId,
  }) async {
    try {
      return await _api.fetchAcceptDept(areaId: areaId, projectId: projectId);
    } on ScuException catch (logError, logStackTrace) {
      _log.e(
        _tag,
        'fetchAcceptDept 失败',
        error: logError,
        stackTrace: logStackTrace,
        category: LogCategory.business,
      );
      return null;
    }
  }

  /// 获取报修区域树（新增地址用）。失败返回空列表。
  Future<List<RepairAreaNode>> fetchAreaTree() async {
    try {
      return await _api.fetchAreaTreeNodes();
    } on ScuException catch (logError, logStackTrace) {
      _log.e(
        _tag,
        'fetchAreaTree 失败',
        error: logError,
        stackTrace: logStackTrace,
        category: LogCategory.business,
      );
      return const [];
    }
  }

  void clear() {
    _generation++;
    _operationGeneration++;
    _loadFuture = null;
    _addresses = const [];
    _tickets = const [];
    _state = RepairLoadState.idle;
    _error = null;
    _isSubmitting = false;
    _submitError = null;
    _isLoadingTickets = false;
    _ticketsLoaded = false;
    _ticketsFuture = null;
    notifyListeners();
  }

  bool _isCurrent(int generation) => generation == _generation;
  bool _isOperationCurrent(int generation) =>
      generation == _operationGeneration;

  /// 从异常中提取可供 UI 展示的具体文案；无则返回 null。
  static String? _extractMessage(Object error) {
    if (error is ScuException) {
      final message = error.message;
      if (message.isNotEmpty && message != '未登录或登录已过期') {
        return message;
      }
    }
    return null;
  }

  LoadErrorType _mapError(Object error) {
    if (error is UnauthenticatedException) {
      return LoadErrorType.sessionExpired;
    }
    return LoadErrorType.networkError;
  }

  @override
  void dispose() {
    _generation++;
    _operationGeneration++;
    _auth.removeListener(_onAuthChanged);
    _scuAuth.removeListener(_onScuAuthChanged);
    super.dispose();
  }
}
