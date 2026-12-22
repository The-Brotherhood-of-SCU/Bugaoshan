import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:bugaoshan/models/balance_recharge.dart';
import 'package:bugaoshan/models/balance_record.dart';
import 'package:bugaoshan/providers/app_config_provider.dart';
import 'package:bugaoshan/scu_backend/payapp/balance_query_service.dart';
import 'package:bugaoshan/scu_backend/payapp/payapp_api_service.dart';
import 'package:bugaoshan/scu_backend/payapp/payapp_auth.dart';
import 'package:bugaoshan/services/balance/balance_room_share_codec.dart';
import 'package:bugaoshan/services/balance/balance_trend_calculator.dart';
import 'package:bugaoshan/services/database_service.dart';
import 'package:bugaoshan/utils/app_log.dart';
import 'package:bugaoshan/utils/storage_keys.dart';

part 'balance_query_state.dart';

const _keyBindingInfo = 'balance_query_binding';
const _keyCurrentRoomIndex = 'balance_query_current_room';

/// 电费查询类型常量,与 SCU 缴费平台 API 一致:
///   - 1 = 照明电费
///   - 2 = 空调电费
const int kBalanceTypeElectric = 1;
const int kBalanceTypeAc = 2;

const _balanceHistoryRetention = Duration(days: 365);
const _balanceCacheDuration = Duration(minutes: 30);
const _autoSampleMinInterval = Duration(hours: 2);
const _orderSyncCacheDuration = Duration(minutes: 30);
const _orderPendingTrackWindow = Duration(days: 7);
const _orderSyncPageSize = 20;
const _orderSyncMaxPages = 10;

/// 余额查询状态管理。
///
/// 余额（电费/空调）是房间维度的公共数据，不属于任何单个账号：
/// 历史记录按房间标识（roomKey）共享，绑定与当前房间全局持久化，
/// 不按登录账号隔离。同一寝室的不同账号看到并复用同一份数据，
/// 避免重复查询（见 `docs/decisions/0005-remove-balance-history-account-isolation.md`）。
class BalanceQueryProvider extends ChangeNotifier {
  static const String _tag = 'BalanceQueryProvider';

  final SharedPreferences _prefs;
  final PayAppApiService _payappApi;
  final DatabaseService _db;
  final PayAppAuth _payAppAuth;
  final AppConfigProvider _appConfig;
  final DateTime Function() _now;

  final _balanceEntries = <_BalanceCacheKey, _ResourceEntry<RoomInfo>>{};
  final _trendEntries = <_TrendCacheKey, _TrendEntry>{};
  final _orderSyncUpdatedAt = <_OrderSyncKey, DateTime>{};
  final _orderSyncInFlight = <_OrderSyncKey, Future<void>>{};
  final _campusEntry = _ResourceEntry<List<CampusItem>>();
  final _buildingEntries = <String, _ResourceEntry<List<BuildingItem>>>{};
  final _unitEntries = <String, _ResourceEntry<List<UnitItem>>>{};

  bool _lastPayAppReady = false;
  bool _autoSampling = false;

  BalanceQueryProvider(
    this._prefs,
    this._payappApi,
    this._db,
    this._payAppAuth,
    this._appConfig, {
    DateTime Function()? now,
  }) : _now = now ?? DateTime.now {
    _loadBindingInfo();
    _payAppAuth.addListener(_onPayAppAuthChanged);
    _lastPayAppReady = _payAppAuth.isReady;
  }

  /// PayAppAuth 状态变化：isReady 由 false→true 时（登录成功或 SSO 重连），
  /// 若用户开启了自动采样开关且距上次采样已超过 [_autoSampleMinInterval]（2 小时），
  /// 则静默采样一次并增量同步本人充值记录，提高采样密度、缩小未知充值盲区。
  void _onPayAppAuthChanged() {
    final ready = _payAppAuth.isReady;
    if (ready && !_lastPayAppReady) {
      unawaited(_maybeAutoSample());
    }
    _lastPayAppReady = ready;
  }

  Future<void> _maybeAutoSample() async {
    if (_autoSampling) return;
    if (!_appConfig.autoSampleBalanceOnLogin.value) return;
    final binding = currentBinding;
    if (binding == null) return;

    _autoSampling = true;
    try {
      final roomKey = _roomKeyFor(binding);
      final thresholdUtc = _now().toUtc().subtract(_autoSampleMinInterval);
      final electricRecords = await _db.getBalanceRecords(
        roomKey: roomKey,
        balanceType: kBalanceTypeElectric,
        since: thresholdUtc,
      );
      final acRecords = await _db.getBalanceRecords(
        roomKey: roomKey,
        balanceType: kBalanceTypeAc,
        since: thresholdUtc,
      );

      if (electricRecords.isEmpty) {
        try {
          await _loadBalanceFor(binding, kBalanceTypeElectric, force: true);
        } catch (e, logStackTrace) {
          AppLog.e(
            _tag,
            '_maybeAutoSample 失败',
            error: e,
            stackTrace: logStackTrace,
          );
        }
      }
      if (acRecords.isEmpty) {
        try {
          await _loadBalanceFor(binding, kBalanceTypeAc, force: true);
        } catch (e, logStackTrace) {
          AppLog.e(
            _tag,
            '_maybeAutoSample 失败',
            error: e,
            stackTrace: logStackTrace,
          );
        }
      }
    } catch (e, logStackTrace) {
      AppLog.e(
        _tag,
        '_maybeAutoSample 失败',
        error: e,
        stackTrace: logStackTrace,
      );
    } finally {
      _autoSampling = false;
    }
  }

  List<RoomBinding> _bindings = [];
  List<RoomBinding> get bindings => List.unmodifiable(_bindings);

  int _currentIndex = 0;
  int get currentIndex => _currentIndex;

  RoomBinding? get currentBinding =>
      _bindings.isNotEmpty && _currentIndex < _bindings.length
      ? _bindings[_currentIndex]
      : null;

  bool _isSwitching = false;
  bool get isSwitching => _isSwitching;

  BalanceResourceState<RoomInfo> balanceStateFor(int balanceType) {
    final binding = currentBinding;
    if (binding == null) return const BalanceResourceState<RoomInfo>();
    final entry = _balanceEntryFor(binding, balanceType);
    if (!_isFresh(entry, _balanceCacheDuration)) {
      // 缓存到期后 UI 不展示旧余额；随后 ensureBalance 会将其置为 loading
      // 并发起新请求。
      return BalanceResourceState<RoomInfo>(
        isLoading: entry.isLoading,
        error: entry.error,
      );
    }
    return entry.state;
  }

  RoomInfo? balanceInfoFor(int balanceType) =>
      balanceStateFor(balanceType).value;

  RoomInfo? get electricInfo => balanceInfoFor(kBalanceTypeElectric);
  RoomInfo? get acInfo => balanceInfoFor(kBalanceTypeAc);

  BalanceResourceState<List<CampusItem>> get campusState => _campusEntry.state;

  BalanceResourceState<List<BuildingItem>> buildingState(String schoolCode) =>
      _buildingEntries
          .putIfAbsent(schoolCode, _ResourceEntry<List<BuildingItem>>.new)
          .state;

  BalanceResourceState<List<UnitItem>> unitState(
    String schoolCode,
    String regCode,
  ) => _unitEntries
      .putIfAbsent(
        _unitKey(schoolCode, regCode),
        _ResourceEntry<List<UnitItem>>.new,
      )
      .state;

  void _loadBindingInfo() {
    final json = _prefs.getString(_keyBindingInfo);
    if (json != null) {
      try {
        final List<dynamic> list = jsonDecode(json);
        _bindings = list
            .map((e) => RoomBinding.fromJson(e as Map<String, dynamic>))
            .toList();
      } catch (e, logStackTrace) {
        AppLog.e(
          _tag,
          '_loadBindingInfo 失败',
          error: e,
          stackTrace: logStackTrace,
        );
      }
    }
    _currentIndex = _prefs.getInt(_keyCurrentRoomIndex) ?? 0;
    if (_currentIndex < 0 || _currentIndex >= _bindings.length) {
      _currentIndex = _bindings.isEmpty ? 0 : _bindings.length - 1;
    }
    notifyListeners();
  }

  Future<void> _saveBindingInfo() async {
    final json = jsonEncode(_bindings.map((e) => e.toJson()).toList());
    await _prefs.setString(_keyBindingInfo, json);
    await _prefs.setInt(_keyCurrentRoomIndex, _currentIndex);
  }

  Future<void> addBinding(RoomBinding binding) async {
    _bindings.add(binding);
    _currentIndex = _bindings.length - 1;
    await _saveBindingInfo();
    notifyListeners();
    ensureCurrentBalances();
  }

  Future<void> removeBinding(int index) async {
    if (index < 0 || index >= _bindings.length) return;
    final removed = _bindings[index];
    final roomKey = _roomKeyFor(removed);
    _bindings.removeAt(index);
    if (index < _currentIndex) {
      _currentIndex--;
    } else if (_currentIndex >= _bindings.length) {
      _currentIndex = _bindings.isEmpty ? 0 : _bindings.length - 1;
    }
    _evictBalanceEntriesFor(removed);
    await _saveBindingInfo();
    notifyListeners();
    // 同步删除该房间的历史余额与充值记录,避免残留。
    try {
      await _db.deleteBalanceRecordsByRoom(roomKey);
      await _db.deleteBalanceRechargesByRoom(roomKey);
    } catch (e, logStackTrace) {
      AppLog.e(_tag, 'removeBinding 失败', error: e, stackTrace: logStackTrace);
    }
    ensureCurrentBalances();
  }

  Future<void> switchBinding(int index) async {
    if (index < 0 || index >= _bindings.length) return;
    _currentIndex = index;
    await _prefs.setInt(_keyCurrentRoomIndex, _currentIndex);
    _isSwitching = true;
    notifyListeners();

    try {
      final binding = currentBinding!;
      await _payappApi.verificationRoom(
        cusNo: binding.cusNo,
        type: kBalanceTypeElectric,
        cusName: binding.cusName,
        schoolCode: binding.schoolCode,
        regCode: binding.regCode,
        unitCode: binding.unitCode,
        roomNo: binding.roomNo,
      );
    } finally {
      _isSwitching = false;
      notifyListeners();
      ensureCurrentBalances();
    }
  }

  /// 返回当前房间+类型的内存缓存；不存在或满 30 分钟时重新请求。
  Future<RoomInfo> ensureBalance(int balanceType) async {
    final binding = currentBinding;
    if (binding == null) throw BalanceQueryException('未绑定房间');
    return _loadBalanceFor(binding, balanceType);
  }

  /// 清空当前值并强制向服务端请求最新余额。
  Future<RoomInfo> refreshBalance(int balanceType) async {
    final binding = currentBinding;
    if (binding == null) throw BalanceQueryException('未绑定房间');
    return _loadBalanceFor(binding, balanceType, force: true);
  }

  /// 为首次进入、切换和新增绑定发起静默加载，错误保留在 Provider 状态中。
  void ensureCurrentBalances() {
    if (currentBinding == null || _isSwitching) return;
    unawaited(_silentlyEnsureBalance(kBalanceTypeElectric));
    unawaited(_silentlyEnsureBalance(kBalanceTypeAc));
  }

  Future<void> _silentlyEnsureBalance(int balanceType) async {
    try {
      await ensureBalance(balanceType);
    } catch (logError, logStackTrace) {
      AppLog.e(
        _tag,
        '_silentlyEnsureBalance 失败',
        error: logError,
        stackTrace: logStackTrace,
      );
      // 错误由 balanceStateFor 暴露给 UI，不让后台预热形成未处理异常。
    }
  }

  Future<RoomInfo> _loadBalanceFor(
    RoomBinding binding,
    int balanceType, {
    bool force = false,
  }) {
    final roomKey = _roomKeyFor(binding);
    final entry = _balanceEntries.putIfAbsent(
      _BalanceCacheKey(roomKey, balanceType),
      _ResourceEntry<RoomInfo>.new,
    );
    return _loadResource(
      entry,
      () => _payappApi.queryRoomInfo(
        cusNo: binding.cusNo,
        type: balanceType,
        cusName: binding.cusName,
      ),
      cacheDuration: _balanceCacheDuration,
      clearValueOnLoad: true,
      force: force,
      onLoaded: (info) async {
        if (_bindings.any((item) => _roomKeyFor(item) == roomKey)) {
          await _recordHistory(info, binding, balanceType);
        }
      },
    );
  }

  /// 兼容现有调用：原方法语义是每次都请求，故委托强制刷新。
  Future<RoomInfo> queryElectricInfo() => refreshBalance(kBalanceTypeElectric);

  /// 兼容现有调用：原方法语义是每次都请求，故委托强制刷新。
  Future<RoomInfo> queryAcInfo() => refreshBalance(kBalanceTypeAc);

  Future<List<CampusItem>> getCampusList() {
    return _loadResource(
      _campusEntry,
      _payappApi.getCampus,
      clearValueOnLoad: false,
    );
  }

  Future<List<BuildingItem>> getArchitectureList(String schoolCode) {
    final entry = _buildingEntries.putIfAbsent(
      schoolCode,
      _ResourceEntry<List<BuildingItem>>.new,
    );
    return _loadResource(
      entry,
      () => _payappApi.getArchitecture(schoolCode),
      clearValueOnLoad: false,
    );
  }

  Future<List<UnitItem>> getUnitList(String schoolCode, String regCode) {
    final entry = _unitEntries.putIfAbsent(
      _unitKey(schoolCode, regCode),
      _ResourceEntry<List<UnitItem>>.new,
    );
    return _loadResource(
      entry,
      () => _payappApi.getUnit(schoolCode, regCode),
      clearValueOnLoad: false,
    );
  }

  Future<bool> verifyRoom(
    String cusNo,
    int type,
    String cusName,
    String schoolCode,
    String regCode,
    String unitCode,
    String roomNo,
  ) {
    return _payappApi.verificationRoom(
      cusNo: cusNo,
      type: type,
      cusName: cusName,
      schoolCode: schoolCode,
      regCode: regCode,
      unitCode: unitCode,
      roomNo: roomNo,
    );
  }

  Future<T> _loadResource<T>(
    _ResourceEntry<T> entry,
    Future<T> Function() loader, {
    Duration? cacheDuration,
    required bool clearValueOnLoad,
    bool force = false,
    Future<void> Function(T value)? onLoaded,
  }) {
    final isFresh = cacheDuration == null
        ? entry.value != null
        : _isFresh(entry, cacheDuration);
    if (!force && isFresh) return Future.value(entry.value!);

    final inFlight = entry.inFlight;
    if (inFlight != null) return inFlight;

    entry.isLoading = true;
    entry.error = null;
    if (clearValueOnLoad) {
      entry.value = null;
      entry.updatedAt = null;
    }
    notifyListeners();

    Future<T> execute() async {
      try {
        final loaded = await loader();
        if (onLoaded != null) await onLoaded(loaded);
        entry.value = loaded;
        entry.updatedAt = _now();
        return loaded;
      } catch (e, logStackTrace) {
        AppLog.e(_tag, 'execute 失败', error: e, stackTrace: logStackTrace);
        entry.error = e;
        rethrow;
      } finally {
        entry.isLoading = false;
        entry.inFlight = null;
        notifyListeners();
      }
    }

    final future = execute();
    entry.inFlight = future;
    return future;
  }

  /// 读取当前房间和日期范围对应的趋势快照。
  BalanceTrendState trendStateFor({
    required int balanceType,
    DateTime? since,
    DateTime? until,
  }) {
    final binding = currentBinding;
    if (binding == null) return const BalanceTrendState();
    return _trendEntryFor(binding, balanceType, since, until).state;
  }

  /// 确保指定房间、余额类型和日期范围的趋势历史已加载。
  ///
  /// [syncOrders] 为 true 时会先静默尝试增量同步当前账号的 `queryOrder`
  /// 充值记录（受 30 分钟节流保护，[force] 为 true 时强制刷新）；网络或登录
  /// 异常不会阻塞本地趋势展示。
  Future<void> ensureTrend({
    required int balanceType,
    DateTime? since,
    DateTime? until,
    bool force = false,
    bool syncOrders = true,
  }) async {
    final binding = currentBinding;
    if (binding == null) return;
    final roomKey = _roomKeyFor(binding);
    final entry = _trendEntryFor(binding, balanceType, since, until);
    if (!force && entry.records != null) return;
    final pending = entry.inFlight;
    if (pending != null) return pending;

    entry.isLoading = true;
    entry.error = null;
    if (force) {
      entry.records = null;
      entry.trend = const TrendResult.empty();
    }
    notifyListeners();

    final from = since ?? _now().toUtc().subtract(_balanceHistoryRetention);
    Future<void> load() async {
      try {
        if (syncOrders) {
          await _silentlySyncOrdersFor(
            binding,
            balanceType,
            force: force,
            exceptEntry: entry,
          );
        }
        final records = await _db.getBalanceRecords(
          roomKey: roomKey,
          balanceType: balanceType,
          since: from,
          until: until,
        );
        final recharges = await _db.getBalanceRecharges(
          roomKey: roomKey,
          balanceType: balanceType,
          since: from.subtract(BalanceTrendCalculator.creditDelayTolerance),
          until: until?.add(BalanceTrendCalculator.creditDelayTolerance),
        );
        entry.records = List.unmodifiable(records);
        entry.trend = BalanceTrendCalculator.calculate(
          entry.records!,
          recharges: recharges,
        );
      } catch (e, logStackTrace) {
        AppLog.e(_tag, 'load 失败', error: e, stackTrace: logStackTrace);
        entry.error = e;
        rethrow;
      } finally {
        entry.isLoading = false;
        entry.inFlight = null;
        notifyListeners();
      }
    }

    final request = load();
    entry.inFlight = request;
    return request;
  }

  /// 导出当前房间同步数据（默认明文 JSON，[compress] 为 true 时 Gzip 压缩；
  /// 含原始订单号去重，不含学号姓名）。
  Future<String> exportRoomShareJson(
    int balanceType, {
    DateTime? since,
    bool compress = false,
  }) async {
    final binding = currentBinding;
    if (binding == null) throw BalanceQueryException('未绑定房间');
    final roomKey = _roomKeyFor(binding);
    final from = since ?? _now().toUtc().subtract(_balanceHistoryRetention);
    final records = await _db.getBalanceRecords(
      roomKey: roomKey,
      balanceType: balanceType,
      since: from,
    );
    final recharges = await _db.getBalanceRecharges(
      roomKey: roomKey,
      balanceType: balanceType,
      since: from,
      onlyCredited: true,
    );
    return compress
        ? BalanceRoomShareCodec.encodeGzip(
            roomKey: roomKey,
            balanceType: balanceType,
            records: records,
            recharges: recharges,
          )
        : BalanceRoomShareCodec.encodeJson(
            roomKey: roomKey,
            balanceType: balanceType,
            records: records,
            recharges: recharges,
          );
  }

  /// 导入舍友分享的 JSON / Gzip 数据，按原始 `orderNo` 与采样时间戳幂等去重。
  Future<BalanceRoomImportResult> importRoomShareJson({
    required int balanceType,
    required String rawJson,
  }) async {
    final binding = currentBinding;
    if (binding == null) throw BalanceQueryException('未绑定房间');
    final roomKey = _roomKeyFor(binding);
    final BalanceRoomSharePayload payload;
    try {
      payload = BalanceRoomShareCodec.decode(rawJson);
    } on FormatException catch (e) {
      throw BalanceQueryException(e.message);
    }
    if (payload.roomKey != roomKey || payload.balanceType != balanceType) {
      throw BalanceQueryException('导入数据的房间或电费类型与当前页面不一致');
    }

    final existing = await _db.getBalanceRecharges(
      roomKey: roomKey,
      balanceType: balanceType,
    );
    final knownOrderNos = {for (final r in existing) r.orderNo};

    final toInsert = <BalanceRecharge>[
      for (final incoming in payload.recharges)
        if (knownOrderNos.add(incoming.orderNo)) incoming,
    ];
    final addedRecords = await _db.insertBalanceRecordsDedup(payload.records);
    await _db.upsertBalanceRecharges(toInsert);
    if (addedRecords > 0 || toInsert.isNotEmpty) {
      _invalidateTrendCache(roomKey, balanceType);
      notifyListeners();
    }
    return BalanceRoomImportResult(
      addedRecords: addedRecords,
      addedRecharges: toInsert.length,
    );
  }

  Future<void> _silentlySyncOrdersFor(
    RoomBinding binding,
    int balanceType, {
    bool force = false,
    _TrendEntry? exceptEntry,
  }) async {
    try {
      await _syncOrdersFor(
        binding,
        balanceType,
        force: force,
        exceptEntry: exceptEntry,
      );
    } catch (e, logStackTrace) {
      AppLog.e(
        _tag,
        '_silentlySyncOrdersFor 失败',
        error: e,
        stackTrace: logStackTrace,
      );
    }
  }

  /// 解析当前用于 `queryOrder` 的学号：优先使用当前登录账号已持久化的
  /// `kScuUserNumber`（避免同设备切换舍友账号时传错人，也补救绑定时学号为空的老数据），
  /// 未获取到时回退至绑定记录中的 `cusNo`。
  String _effectiveCusNoFor(RoomBinding binding) {
    final active = (_prefs.getString(kScuUserNumber) ?? '').trim();
    return active.isNotEmpty ? active : binding.cusNo.trim();
  }

  Future<void> _syncOrdersFor(
    RoomBinding binding,
    int balanceType, {
    bool force = false,
    _TrendEntry? exceptEntry,
  }) {
    final cusNo = _effectiveCusNoFor(binding);
    if (cusNo.isEmpty) return Future.value();

    final roomKey = _roomKeyFor(binding);
    final key = _OrderSyncKey(roomKey, balanceType, cusNo);
    final lastUpdated = _orderSyncUpdatedAt[key];
    if (!force &&
        lastUpdated != null &&
        _now().difference(lastUpdated) < _orderSyncCacheDuration) {
      return Future.value();
    }
    final inFlight = _orderSyncInFlight[key];
    if (inFlight != null) return inFlight;

    Future<void> run() async {
      try {
        final nowUtc = _now().toUtc();
        final cutoff = nowUtc.subtract(_balanceHistoryRetention);
        final pendingCutoff = nowUtc.subtract(_orderPendingTrackWindow);
        final existing = await _db.getBalanceRecharges(
          roomKey: roomKey,
          balanceType: balanceType,
        );
        final existingStates = {
          for (final r in existing) r.orderNo: r.orderState,
        };
        final pendingOrderNos = <String>{
          for (final r in existing)
            if (r.orderState == BalanceRecharge.statePaidPending &&
                !r.timestamp.isBefore(pendingCutoff))
              r.orderNo,
        };

        final toUpsert = <BalanceRecharge>[];
        var totalPages = 1;
        for (int page = 1; page <= totalPages && page <= _orderSyncMaxPages; page++) {
          final orderPage = await _payappApi.queryOrder(
            cusNo: cusNo,
            type: balanceType,
            pageIndex: page,
            pageSize: _orderSyncPageSize,
          );
          if (orderPage.pages > 0) {
            totalPages = orderPage.pages;
          }
          if (orderPage.rows.isEmpty) break;

          var allOlderThanCutoff = true;
          var sawMatchingRow = false;
          var allMatchingAlreadyTerminal = true;

          for (final item in orderPage.rows) {
            final ts = item.timestamp;
            if (item.orderNo.isEmpty || ts == null) continue;
            if (!ts.isBefore(cutoff)) {
              allOlderThanCutoff = false;
            }
            if (!binding.matchesFeeName(item.feeName)) continue;

            sawMatchingRow = true;
            final previousState = existingStates[item.orderNo];
            final prevTerminal =
                previousState == BalanceRecharge.stateCredited ||
                previousState == BalanceRecharge.stateUnpaid;
            if (!prevTerminal) {
              allMatchingAlreadyTerminal = false;
            }
            pendingOrderNos.remove(item.orderNo);

            if (!ts.isBefore(cutoff)) {
              toUpsert.add(
                BalanceRecharge(
                  orderNo: item.orderNo,
                  roomKey: roomKey,
                  balanceType: balanceType,
                  timestamp: ts,
                  amountYuan: item.rechargeAmt,
                  orderState: item.orderState,
                  source: BalanceRecharge.sourceApiSelf,
                ),
              );
            }
          }

          if (allOlderThanCutoff) break;
          if (sawMatchingRow &&
              allMatchingAlreadyTerminal &&
              pendingOrderNos.isEmpty) {
            break;
          }
        }

        if (toUpsert.isNotEmpty) {
          await _db.upsertBalanceRecharges(toUpsert);
        }
        await _db.deleteBalanceRechargesBefore(cutoff);
        _orderSyncUpdatedAt[key] = _now();
        if (toUpsert.isNotEmpty) {
          _invalidateTrendCache(roomKey, balanceType, except: exceptEntry);
        }
      } finally {
        unawaited(_orderSyncInFlight.remove(key));
      }
    }

    final future = run();
    _orderSyncInFlight[key] = future;
    return future;
  }

  void _invalidateTrendCache(
    String roomKey,
    int balanceType, {
    _TrendEntry? except,
  }) {
    _trendEntries.removeWhere(
      (key, value) =>
          key.roomKey == roomKey &&
          key.balanceType == balanceType &&
          !identical(value, except),
    );
  }

  /// 拉取指定房间+类型的历史记录(默认 1 年)。
  ///
  /// 保留给非 UI 调用方兼容；趋势页面通过 [trendStateFor] 读取状态。
  Future<List<BalanceRecord>> getBalanceHistory({
    required int balanceType,
    DateTime? since,
    DateTime? until,
  }) async {
    await ensureTrend(balanceType: balanceType, since: since, until: until);
    return trendStateFor(
      balanceType: balanceType,
      since: since,
      until: until,
    ).records;
  }

  _ResourceEntry<RoomInfo> _balanceEntryFor(
    RoomBinding binding,
    int balanceType,
  ) => _balanceEntries.putIfAbsent(
    _BalanceCacheKey(_roomKeyFor(binding), balanceType),
    _ResourceEntry<RoomInfo>.new,
  );

  void _evictBalanceEntriesFor(RoomBinding binding) {
    final roomKey = _roomKeyFor(binding);
    _balanceEntries.removeWhere((key, _) => key.roomKey == roomKey);
    _trendEntries.removeWhere((key, _) => key.roomKey == roomKey);
    _orderSyncUpdatedAt.removeWhere((key, _) => key.roomKey == roomKey);
  }

  _TrendEntry _trendEntryFor(
    RoomBinding binding,
    int balanceType,
    DateTime? since,
    DateTime? until,
  ) {
    final key = _TrendCacheKey(_roomKeyFor(binding), balanceType, since, until);
    return _trendEntries.putIfAbsent(key, _TrendEntry.new);
  }

  bool _isFresh<T>(_ResourceEntry<T> entry, Duration cacheDuration) {
    final updatedAt = entry.updatedAt;
    return entry.value != null &&
        updatedAt != null &&
        _now().difference(updatedAt) < cacheDuration;
  }

  /// 房间标识：仅由房间属性构成，不包含账号信息。
  ///
  /// 余额是房间维度的公共数据，同一房间在不同账号下共享历史记录。
  String _roomKeyFor(RoomBinding binding) {
    return '${binding.schoolCode}_${binding.regCode}_${binding.unitCode}_${binding.roomNo}';
  }

  String _unitKey(String schoolCode, String regCode) =>
      '${schoolCode}_$regCode';

  /// 仅在成功请求后记录一条历史快照。失败不影响主流程。
  Future<void> _recordHistory(
    RoomInfo info,
    RoomBinding binding,
    int balanceType,
  ) async {
    try {
      final now = _now().toUtc();
      final balance = double.tryParse(info.balance);
      if (balance == null) {
        // 余额解析失败时跳过记录，避免把 0 写进历史污染趋势图。
        return;
      }
      final record = BalanceRecord(
        roomKey: _roomKeyFor(binding),
        balanceType: balanceType,
        timestamp: now,
        balance: balance,
        price: double.tryParse(info.price) ?? 0,
      );
      await _db.insertBalanceRecord(record);
      await _db.deleteBalanceRecordsBefore(
        now.subtract(_balanceHistoryRetention),
      );
      _invalidateTrendCache(record.roomKey, balanceType);
    } catch (e, logStackTrace) {
      AppLog.e(_tag, '_recordHistory 失败', error: e, stackTrace: logStackTrace);
    }
  }

  @override
  void dispose() {
    _payAppAuth.removeListener(_onPayAppAuthChanged);
    super.dispose();
  }
}
