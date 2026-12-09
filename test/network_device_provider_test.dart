import 'dart:async';

import 'package:bugaoshan/providers/network_device_provider.dart';
import 'package:bugaoshan/scu_backend/wfw/wfw_api_service.dart';
import 'package:bugaoshan/scu_backend/core/auth_state.dart';
import 'package:bugaoshan/scu_backend/core/scu_auth.dart';
import 'package:bugaoshan/scu_backend/core/scu_exceptions.dart';
import 'package:bugaoshan/scu_backend/wfw/wfw_auth.dart';
import 'package:bugaoshan/widgets/common/retryable_error_widget.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:bugaoshan/injection/injector.dart';
import 'package:bugaoshan/utils/app_logger.dart';

void main() {
  late AppLogger logger;
  setUp(() async {
    await getIt.reset();
    logger = AppLogger();
    getIt.registerSingleton<AppLogger>(logger);
  });
  tearDown(() async => getIt.reset());
  test('concurrent ensure calls share a single list request', () async {
    final api = _ControllableNetworkApi();
    final provider = _readyProvider(api);

    final first = provider.ensureDevices();
    final second = provider.ensureDevices();
    expect(api.deviceRequests, hasLength(1));
    expect(provider.state, NetworkDeviceLoadState.loading);

    api.completeDevices(0, [
      {'device_id': 'device-1', 'ip': '10.0.0.1'},
    ]);
    await Future.wait([first, second]);

    expect(provider.state, NetworkDeviceLoadState.loaded);
    expect(provider.devices.single['device_id'], 'device-1');
    provider.dispose();
  });

  test('a completed request after clear cannot restore old devices', () async {
    final api = _ControllableNetworkApi();
    final provider = _readyProvider(api);

    final request = provider.ensureDevices();
    provider.clear();
    api.completeDevices(0, [
      {'device_id': 'old-device', 'ip': '10.0.0.2'},
    ]);
    await request;

    expect(provider.state, NetworkDeviceLoadState.idle);
    expect(provider.devices, isEmpty);
    provider.dispose();
  });

  test('authentication errors map to session-expired state', () async {
    final api = _ControllableNetworkApi();
    final provider = _readyProvider(api);

    final request = provider.ensureDevices();
    api.failDevices(0, const UnauthenticatedException());
    await request;

    expect(provider.state, NetworkDeviceLoadState.error);
    expect(provider.error, LoadErrorType.sessionExpired);
    expect(logger.entries.single.level, LogLevel.error);
    expect(logger.entries.single.category, LogCategory.business);
    expect(logger.entries.single.stackTrace, isNotNull);
    provider.dispose();
  });

  test(
    'force offline refreshes the list after the operation succeeds',
    () async {
      final api = _ControllableNetworkApi();
      final provider = _readyProvider(api);
      final device = {'device_id': 'device-1', 'ip': '10.0.0.1'};

      final initial = provider.ensureDevices();
      api.completeDevices(0, [device]);
      await initial;

      final offline = provider.forceOffline(device);
      expect(provider.isOfflining, isTrue);
      expect(api.offlineRequests, hasLength(1));

      api.completeOffline(0);
      await Future<void>.delayed(Duration.zero);
      expect(api.deviceRequests, hasLength(2));
      api.completeDevices(1, const []);

      expect(await offline, isTrue);
      expect(provider.isOfflining, isFalse);
      expect(provider.devices, isEmpty);
      provider.dispose();
    },
  );

  test('does not fetch until both SCU and WFW sessions are ready', () async {
    final api = _ControllableNetworkApi();
    final scuAuth = _FakeScuAuth(AuthState.unknown);
    final wfwAuth = _FakeWfwAuth(AuthState.ready);
    final provider = NetworkDeviceProvider(api, wfwAuth, scuAuth);

    await provider.ensureDevices();
    expect(api.deviceRequests, isEmpty);
    expect(provider.state, NetworkDeviceLoadState.idle);

    scuAuth.setState(AuthState.ready);
    await Future<void>.delayed(Duration.zero);
    expect(api.deviceRequests, hasLength(1));

    api.completeDevices(0, const []);
    await Future<void>.delayed(Duration.zero);
    provider.dispose();
  });

  test('loads when WFW becomes ready after SCU login', () async {
    final api = _ControllableNetworkApi();
    final scuAuth = _FakeScuAuth(AuthState.ready);
    final wfwAuth = _FakeWfwAuth(AuthState.unknown);
    final provider = NetworkDeviceProvider(api, wfwAuth, scuAuth);

    await provider.ensureDevices();
    expect(api.deviceRequests, isEmpty);

    wfwAuth.setState(AuthState.ready);
    await Future<void>.delayed(Duration.zero);
    expect(api.deviceRequests, hasLength(1));

    api.completeDevices(0, const []);
    await Future<void>.delayed(Duration.zero);
    provider.dispose();
  });

  test('ensureSession 在微服务未就绪时先认证再加载', () async {
    final api = _ControllableNetworkApi();
    final wfwAuth = _FakeWfwAuth(AuthState.unknown);
    final provider = NetworkDeviceProvider(
      api,
      wfwAuth,
      _FakeScuAuth(AuthState.ready),
    );

    final request = provider.ensureSession();
    await Future<void>.delayed(Duration.zero);

    expect(wfwAuth.ensureCalls, 1);
    expect(api.deviceRequests, hasLength(1));

    api.completeDevices(0, const []);
    await request;
    expect(provider.state, NetworkDeviceLoadState.loaded);
    provider.dispose();
  });

  test('ensureSession 认证被拒时落 sessionExpired，不发业务请求', () async {
    final api = _ControllableNetworkApi();
    final wfwAuth = _FakeWfwAuth(
      AuthState.unknown,
      ensureError: const UnauthenticatedException(),
    );
    final provider = NetworkDeviceProvider(
      api,
      wfwAuth,
      _FakeScuAuth(AuthState.ready),
    );

    await provider.ensureSession();

    expect(api.deviceRequests, isEmpty);
    expect(provider.state, NetworkDeviceLoadState.error);
    expect(provider.error, LoadErrorType.sessionExpired);
    provider.dispose();
  });

  test('refresh 在会话未就绪时先补认证，不会静默回到 idle', () async {
    final api = _ControllableNetworkApi();
    final wfwAuth = _FakeWfwAuth(
      AuthState.unknown,
      ensureError: TimeoutException('连接超时'),
    );
    final provider = NetworkDeviceProvider(
      api,
      wfwAuth,
      _FakeScuAuth(AuthState.ready),
    );

    await provider.refresh();

    // 直接走 _load 会在 _canLoad 为 false 时清空状态并立即返回，
    // 页面永远停在 loading；必须改为先认证并落到可重试的错误态。
    expect(wfwAuth.ensureCalls, 1);
    expect(api.deviceRequests, isEmpty);
    expect(provider.state, NetworkDeviceLoadState.error);
    expect(
      provider.error,
      campusNetworkErrorType(LoadErrorType.networkError),
      reason: '夜间口径会把网络错误改写为「需校园网」，不能断言原始枚举',
    );
    provider.dispose();
  });

  test('logout clears devices and ignores an in-flight result', () async {
    final api = _ControllableNetworkApi();
    final scuAuth = _FakeScuAuth(AuthState.ready);
    final provider = NetworkDeviceProvider(
      api,
      _FakeWfwAuth(AuthState.ready),
      scuAuth,
    );

    final request = provider.ensureDevices();
    scuAuth.setState(AuthState.unknown);
    api.completeDevices(0, [
      {'device_id': 'old-device', 'ip': '10.0.0.2'},
    ]);
    await request;

    expect(provider.state, NetworkDeviceLoadState.idle);
    expect(provider.devices, isEmpty);
    provider.dispose();
  });
}

class _FakeWfwAuth extends ChangeNotifier implements WfwAuth {
  _FakeWfwAuth(this._state, {this.ensureError});

  AuthState _state;

  /// 非空时 [ensureAuthenticated] 抛出该异常。
  Object? ensureError;
  int ensureCalls = 0;

  @override
  AuthState get state => _state;

  @override
  bool get isReady => _state == AuthState.ready;

  @override
  Future<void> ensureAuthenticated() async {
    ensureCalls++;
    final error = ensureError;
    if (error != null) throw error;
    setState(AuthState.ready);
  }

  void setState(AuthState state) {
    _state = state;
    notifyListeners();
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeScuAuth extends ChangeNotifier implements ScuAuth {
  _FakeScuAuth(this._state);

  AuthState _state;

  @override
  AuthState get state => _state;

  @override
  bool get isReady => _state == AuthState.ready;

  void setState(AuthState state) {
    _state = state;
    notifyListeners();
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

NetworkDeviceProvider _readyProvider(_ControllableNetworkApi api) {
  return NetworkDeviceProvider(
    api,
    _FakeWfwAuth(AuthState.ready),
    _FakeScuAuth(AuthState.ready),
  );
}

class _ControllableNetworkApi implements WfwApiService {
  final deviceRequests = <Completer<List<Map<String, dynamic>>>>[];
  final offlineRequests = <Completer<void>>[];

  @override
  Future<List<Map<String, dynamic>>> fetchNetworkDevices() {
    final request = Completer<List<Map<String, dynamic>>>();
    deviceRequests.add(request);
    return request.future;
  }

  @override
  Future<void> forceNetworkDeviceOffline({
    required String deviceId,
    required String ip,
  }) {
    final request = Completer<void>();
    offlineRequests.add(request);
    return request.future;
  }

  void completeDevices(int index, List<Map<String, dynamic>> devices) =>
      deviceRequests[index].complete(devices);

  void failDevices(int index, Object error) =>
      deviceRequests[index].completeError(error);

  void completeOffline(int index) => offlineRequests[index].complete();

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
