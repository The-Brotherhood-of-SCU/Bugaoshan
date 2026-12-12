import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:bugaoshan/scu_backend/core/scu_auth.dart';
import 'package:bugaoshan/scu_backend/core/scu_exceptions.dart';
import 'package:bugaoshan/scu_backend/wfw/wfw_api_service.dart';
import 'package:bugaoshan/scu_backend/wfw/wfw_auth.dart';
import 'package:bugaoshan/utils/app_log.dart';
import 'package:bugaoshan/widgets/common/retryable_error_widget.dart';

enum NetworkDeviceLoadState { idle, loading, loaded, error }

/// 校园网设备的会话级状态。
///
/// 页面通过 [ensureLoaded] 和 [refresh] 主动加载。根登录态失效时清空数据，
/// 微服务重连由当前请求处理，其他功能建立微服务会话不会触发设备查询。
class NetworkDeviceProvider extends ChangeNotifier {
  static const String _tag = 'NetworkDeviceProvider';

  NetworkDeviceProvider(this._api, this._wfwAuth, this._scuAuth) {
    _scuAuth.addListener(_onScuAuthChanged);
  }

  final WfwApiService _api;
  final WfwAuth _wfwAuth;
  final ScuAuth _scuAuth;

  List<Map<String, dynamic>> _devices = const [];
  NetworkDeviceLoadState _state = NetworkDeviceLoadState.idle;
  LoadErrorType? _error;
  Future<void>? _loadFuture;
  int _generation = 0;

  bool _isOfflining = false;
  String? _offliningDeviceId;
  LoadErrorType? _offlineError;
  int _operationGeneration = 0;

  List<Map<String, dynamic>> get devices => List.unmodifiable(_devices);
  NetworkDeviceLoadState get state => _state;
  LoadErrorType? get error => _error;
  bool get isOfflining => _isOfflining;
  String? get offliningDeviceId => _offliningDeviceId;
  LoadErrorType? get offlineError => _offlineError;

  void _onScuAuthChanged() {
    if (!_scuAuth.isReady) clear();
  }

  /// 进入页面时按需建立微服务会话，复用本次登录已加载的列表。
  Future<void> ensureLoaded() => _load(force: false);

  /// 主动刷新。认证与列表查询合并为同一个任务，并发调用共享结果。
  Future<void> refresh() => _load(force: true);

  Future<void> _load({required bool force}) {
    final existing = _loadFuture;
    if (existing != null) return existing;

    if (!_scuAuth.isReady) {
      _state = NetworkDeviceLoadState.error;
      _error = LoadErrorType.sessionExpired;
      notifyListeners();
      return Future<void>.value();
    }
    if (!force && _wfwAuth.isReady && _state == NetworkDeviceLoadState.loaded) {
      return Future<void>.value();
    }

    // 先登记任务，让 loading 通知期间重入的调用也能复用这次查询。
    final completer = Completer<void>();
    _loadFuture = completer.future;
    completer.complete(_fetchDevices(++_generation));
    return completer.future;
  }

  Future<void> _fetchDevices(int generation) async {
    _state = NetworkDeviceLoadState.loading;
    _error = null;
    notifyListeners();
    try {
      if (!_wfwAuth.isReady) {
        await _wfwAuth.ensureAuthenticated();
        if (!_isCurrent(generation)) return;
      }
      final devices = await _api.fetchNetworkDevices();
      if (!_isCurrent(generation)) return;
      _devices = List.unmodifiable(devices);
      _state = NetworkDeviceLoadState.loaded;
    } catch (error, stackTrace) {
      AppLog.e(_tag, '查询校园网设备失败', error: error, stackTrace: stackTrace);
      if (!_isCurrent(generation)) return;
      _state = NetworkDeviceLoadState.error;
      _error = _mapError(error);
    } finally {
      if (_isCurrent(generation)) {
        _loadFuture = null;
        notifyListeners();
      }
    }
  }

  /// 下线设备并在成功后刷新列表。
  ///
  /// 返回值仅表示下线请求是否成功；刷新失败会写入列表资源错误，用户仍可
  /// 手动刷新。
  Future<bool> forceOffline(Map<String, dynamic> device) async {
    if (_isOfflining || !_scuAuth.isReady || !_wfwAuth.isReady) return false;
    final deviceId = device['device_id']?.toString();
    final ip = device['ip']?.toString();
    if (deviceId == null || deviceId.isEmpty || ip == null || ip.isEmpty) {
      _offlineError = LoadErrorType.loadFailed;
      notifyListeners();
      return false;
    }

    final generation = ++_operationGeneration;
    _isOfflining = true;
    _offliningDeviceId = deviceId;
    _offlineError = null;
    notifyListeners();

    try {
      await _api.forceNetworkDeviceOffline(deviceId: deviceId, ip: ip);
      if (!_isOperationCurrent(generation)) return false;
      await refresh();
      return _isOperationCurrent(generation);
    } catch (error, logStackTrace) {
      AppLog.e(
        _tag,
        'forceOffline 失败',
        error: error,
        stackTrace: logStackTrace,
      );
      if (_isOperationCurrent(generation)) {
        _offlineError = _mapError(error);
      }
      return false;
    } finally {
      if (_isOperationCurrent(generation)) {
        _isOfflining = false;
        _offliningDeviceId = null;
        notifyListeners();
      }
    }
  }

  void clear() {
    _generation++;
    _operationGeneration++;
    _loadFuture = null;
    _devices = const [];
    _state = NetworkDeviceLoadState.idle;
    _error = null;
    _isOfflining = false;
    _offliningDeviceId = null;
    _offlineError = null;
    notifyListeners();
  }

  bool _isCurrent(int generation) => generation == _generation;
  bool _isOperationCurrent(int generation) =>
      generation == _operationGeneration;

  LoadErrorType _mapError(Object error) {
    if (error is UnauthenticatedException) {
      return LoadErrorType.sessionExpired;
    }
    return campusNetworkErrorType(LoadErrorType.networkError);
  }

  @override
  void dispose() {
    _generation++;
    _operationGeneration++;
    _scuAuth.removeListener(_onScuAuthChanged);
    super.dispose();
  }
}
