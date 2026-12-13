import 'dart:async';

import 'package:bugaoshan/injection/injector.dart';
import 'package:bugaoshan/providers/network_device_provider.dart';
import 'package:bugaoshan/scu_backend/core/auth_state.dart';
import 'package:bugaoshan/scu_backend/core/cookie_client.dart';
import 'package:bugaoshan/scu_backend/core/scu_auth.dart';
import 'package:bugaoshan/scu_backend/core/scu_exceptions.dart';
import 'package:bugaoshan/scu_backend/wfw/wfw_api_service.dart';
import 'package:bugaoshan/scu_backend/wfw/wfw_auth.dart';
import 'package:bugaoshan/utils/app_logger.dart';
import 'package:bugaoshan/utils/storage_keys.dart';
import 'package:bugaoshan/widgets/common/retryable_error_widget.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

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

    final first = provider.ensureLoaded();
    final second = provider.ensureLoaded();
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

  test('加载通知中触发刷新也复用正在进行的查询', () async {
    final api = _ControllableNetworkApi();
    final provider = _readyProvider(api);
    addTearDown(provider.dispose);
    Future<void>? refresh;
    void onLoading() {
      if (provider.state != NetworkDeviceLoadState.loading) return;
      provider.removeListener(onLoading);
      refresh = provider.refresh();
    }

    provider.addListener(onLoading);
    final initial = provider.ensureLoaded();
    expect(refresh, same(initial));
    expect(api.deviceRequests, hasLength(1));
    api.completeDevices(0, const []);
    await initial;
    expect(provider.state, NetworkDeviceLoadState.loaded);
  });

  test('a completed request after clear cannot restore old devices', () async {
    final api = _ControllableNetworkApi();
    final provider = _readyProvider(api);

    final request = provider.ensureLoaded();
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

    final request = provider.ensureLoaded();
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

      final initial = provider.ensureLoaded();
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

  test('未登录时不发请求，登录后等待页面主动加载', () async {
    final api = _ControllableNetworkApi();
    final scu = _FakeScuAuth(AuthState.unknown);
    final wfw = _FakeWfwAuth(AuthState.unknown);
    final provider = NetworkDeviceProvider(api, wfw, scu);
    addTearDown(provider.dispose);

    await provider.ensureLoaded();
    expect(provider.error, LoadErrorType.sessionExpired);
    scu.setState(AuthState.ready);
    await Future<void>.delayed(Duration.zero);
    expect(wfw.ensureCalls, 0);
    expect(api.deviceRequests, isEmpty);

    final request = provider.ensureLoaded();
    await Future<void>.delayed(Duration.zero);
    expect(wfw.ensureCalls, 1);
    expect(api.deviceRequests, hasLength(1));
    api.completeDevices(0, const []);
    await request;
    expect(provider.state, NetworkDeviceLoadState.loaded);
    expect(provider.error, isNull);
  });

  test('ensureLoaded 复用已加载的空列表，refresh 重新查询', () async {
    final api = _ControllableNetworkApi();
    final provider = _readyProvider(api);
    addTearDown(provider.dispose);

    final initial = provider.ensureLoaded();
    api.completeDevices(0, const []);
    await initial;
    final cached = provider.ensureLoaded();
    expect(api.deviceRequests, hasLength(1));
    await cached;

    final refresh = provider.refresh();
    expect(api.deviceRequests, hasLength(2));
    api.completeDevices(1, [
      {'device_id': 'device-1'},
    ]);
    await refresh;
    expect(provider.devices.single['device_id'], 'device-1');
  });

  test('其他功能建立微服务会话时，未请求过的设备列表不自动加载', () async {
    final api = _ControllableNetworkApi();
    final scu = _FakeScuAuth(AuthState.ready);
    final wfw = _FakeWfwAuth(AuthState.unknown);
    final provider = NetworkDeviceProvider(api, wfw, scu);
    addTearDown(provider.dispose);

    wfw.setState(AuthState.ready);
    await Future<void>.delayed(Duration.zero);
    expect(api.deviceRequests, isEmpty);
    expect(provider.state, NetworkDeviceLoadState.idle);
  });

  for (final timeout in [true, false]) {
    test(timeout ? '根续期后微服务重连超时可重试' : '根续期后微服务重连成功只查一次设备', () async {
      SharedPreferences.setMockInitialValues({
        kScuLoginTimestamp: DateTime.now().millisecondsSinceEpoch ~/ 1000,
      });
      FlutterSecureStorage.setMockInitialValues({kScuAccessToken: 'test'});
      var failWarmUp = false;
      var queries = 0;
      final root = ScuAuth(
        await SharedPreferences.getInstance(),
        cookieClientFactory: () => CookieClient(
          inner: MockClient((request) async {
            final path = request.url.path;
            if (path.endsWith('/session/save')) {
              return http.Response('{"success":true}', 200);
            }
            if (path.endsWith('/get-info')) {
              if (failWarmUp) throw TimeoutException('WFW timeout');
              return http.Response('{"e":0}', 200);
            }
            expect(path, '/netclient/wap/default/get-index');
            queries++;
            return http.Response('{"e":0,"d":{"list":[]}}', 200);
          }),
        ),
      );
      addTearDown(root.dispose);
      await root.init();
      final wfw = WfwAuth(root);
      addTearDown(wfw.dispose);
      final provider = NetworkDeviceProvider(WfwApiService(wfw), wfw, root);
      addTearDown(provider.dispose);

      await provider.ensureLoaded();
      expect(provider.state, NetworkDeviceLoadState.loaded);
      expect(queries, 1);

      await root.debugExpireLocalTtl();
      failWarmUp = timeout;
      await provider.refresh();
      expect(root.isReady, isTrue);
      expect(root.isExpired, isFalse);
      if (timeout) {
        expect(provider.state, NetworkDeviceLoadState.error);
        expect(
          provider.error,
          campusNetworkErrorType(LoadErrorType.networkError),
        );
        expect(queries, 1);
        failWarmUp = false;
        await provider.refresh();
      }
      expect(provider.state, NetworkDeviceLoadState.loaded);
      expect(provider.error, isNull);
      expect(queries, 2, reason: '首次加载和续期后各查询一次');
    });
  }

  test('微服务未就绪时，进入页面和并发刷新共用一次认证和查询', () async {
    final api = _ControllableNetworkApi();
    final wfwAuth = _FakeWfwAuth(AuthState.unknown);
    final provider = NetworkDeviceProvider(
      api,
      wfwAuth,
      _FakeScuAuth(AuthState.ready),
    );

    final request = provider.ensureLoaded();
    final refresh = provider.refresh();
    await Future<void>.delayed(Duration.zero);

    expect(wfwAuth.ensureCalls, 1);
    expect(api.deviceRequests, hasLength(1));

    api.completeDevices(0, const []);
    await Future.wait([request, refresh]);
    expect(provider.state, NetworkDeviceLoadState.loaded);
    provider.dispose();
  });

  test('认证过程中登出，旧认证失败不会写回错误状态', () async {
    final api = _ControllableNetworkApi();
    final scu = _FakeScuAuth(AuthState.ready);
    final wfw = _FakeWfwAuth(
      AuthState.unknown,
      ensureError: TimeoutException('WFW timeout'),
    );
    final provider = NetworkDeviceProvider(api, wfw, scu);
    addTearDown(provider.dispose);

    final request = provider.ensureLoaded();
    expect(provider.state, NetworkDeviceLoadState.loading);
    scu.setState(AuthState.unknown);
    await request;

    expect(provider.state, NetworkDeviceLoadState.idle);
    expect(provider.error, isNull);
    expect(api.deviceRequests, isEmpty);
  });

  test('ensureLoaded 认证被拒时落 sessionExpired，不发业务请求', () async {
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

    await provider.ensureLoaded();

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

  test('登出后忽略旧请求，重新登录不会自动拉取设备', () async {
    final api = _ControllableNetworkApi();
    final scuAuth = _FakeScuAuth(AuthState.ready);
    final provider = NetworkDeviceProvider(
      api,
      _FakeWfwAuth(AuthState.ready),
      scuAuth,
    );

    final request = provider.ensureLoaded();
    scuAuth.setState(AuthState.unknown);
    expect(provider.state, NetworkDeviceLoadState.idle);
    expect(provider.devices, isEmpty);

    scuAuth.setState(AuthState.ready);
    expect(api.deviceRequests, hasLength(1));
    final next = provider.ensureLoaded();
    api.completeDevices(1, [
      {'device_id': 'new-device', 'ip': '10.0.0.3'},
    ]);
    await next;
    api.completeDevices(0, [
      {'device_id': 'old-device', 'ip': '10.0.0.2'},
    ]);
    await request;

    expect(provider.state, NetworkDeviceLoadState.loaded);
    expect(provider.devices.single['device_id'], 'new-device');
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
