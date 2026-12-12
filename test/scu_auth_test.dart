import 'dart:async';
import 'dart:io' show HandshakeException;

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:bugaoshan/injection/injector.dart';
import 'package:bugaoshan/scu_backend/core/auth_state.dart';
import 'package:bugaoshan/scu_backend/core/cookie_client.dart';
import 'package:bugaoshan/scu_backend/core/scu_auth.dart';
import 'package:bugaoshan/scu_backend/core/scu_exceptions.dart';
import 'package:bugaoshan/utils/app_logger.dart';
import 'package:bugaoshan/utils/storage_keys.dart';

void main() {
  late SharedPreferences prefs;
  late AppLogger logger;

  setUp(() async {
    await getIt.reset();
    logger = AppLogger();
    getIt.registerSingleton<AppLogger>(logger);
    FlutterSecureStorage.setMockInitialValues({kScuAccessToken: 'stale-token'});
    SharedPreferences.setMockInitialValues({
      kScuLoginTimestamp: DateTime.now().millisecondsSinceEpoch ~/ 1000,
    });
    prefs = await SharedPreferences.getInstance();
  });

  tearDown(() async {
    await getIt.reset();
  });

  for (final statusCode in [401, 403]) {
    test(
      'session/save $statusCode within local TTL uses one refresh for concurrent callers',
      () async {
        var sessionSaveCalls = 0;
        final inner = MockClient((request) async {
          sessionSaveCalls++;
          if (sessionSaveCalls <= 2) {
            return http.Response(
              '{"error":"unauthorized"}',
              statusCode,
              request: request,
            );
          }
          return http.Response('{"success":true}', 200, request: request);
        });
        final auth = _TestScuAuth(
          prefs,
          logger: logger,
          cookieClientFactory: () => CookieClient(inner: inner),
        );
        await auth.init();

        final first = auth.getClient();
        final second = auth.getClient();
        await auth.autoLoginStarted.future;
        expect(auth.autoLoginCalls, 1);
        auth.allowAutoLoginToFinish.complete();

        final clients = await Future.wait([first, second]);
        expect(identical(clients[0], clients[1]), isTrue);
        expect(auth.autoLoginCalls, 1);
        expect(sessionSaveCalls, 3);
      },
    );
  }

  test('invalid_token payload triggers refresh even with HTTP 200', () async {
    var sessionSaveCalls = 0;
    final inner = MockClient((request) async {
      sessionSaveCalls++;
      if (sessionSaveCalls <= 2) {
        return http.Response(
          '{"error":"invalid_token"}',
          200,
          request: request,
        );
      }
      return http.Response('{"success":true}', 200, request: request);
    });
    final auth = _TestScuAuth(
      prefs,
      logger: logger,
      cookieClientFactory: () => CookieClient(inner: inner),
    );
    await auth.init();

    final clientFuture = auth.getClient();
    await auth.autoLoginStarted.future;
    auth.allowAutoLoginToFinish.complete();
    await clientFuture;

    expect(auth.autoLoginCalls, 1);
    expect(sessionSaveCalls, 3);
  });

  group('续期失败分类', () {
    test('从未登录：getClient/getAccessToken 走未登录分支，不报「会话过期」', () async {
      // 无 token 时 isExpired 恒为 true。若不做前置守卫，getClient 会进入
      // 续期分支 → _doRefresh 因缺 token 失败 → 回调 onSessionExpired，
      // 让未登录页面上出现「登录会话已过期」的提示。
      FlutterSecureStorage.setMockInitialValues({});
      final paths = <String>[];
      final auth = ScuAuth(
        prefs,
        logger: logger,
        cookieClientFactory: () => CookieClient(
          inner: MockClient((request) async {
            paths.add(request.url.path);
            return http.Response('{}', 200, request: request);
          }),
        ),
      );
      var expiredNotified = 0;
      auth.onSessionExpired = () => expiredNotified++;
      await auth.init();

      expect(auth.isReady, isFalse);
      await expectLater(
        auth.getClient(),
        throwsA(isA<UnauthenticatedException>()),
      );
      await expectLater(
        auth.getAccessToken(),
        throwsA(isA<UnauthenticatedException>()),
      );

      expect(expiredNotified, 0);
      expect(auth.state, isNot(AuthState.expired));
      expect(paths, isEmpty);
    });

    test('init 在本地 TTL 过期时仍乐观置为 ready', () async {
      SharedPreferences.setMockInitialValues({
        kScuLoginTimestamp:
            DateTime.now().millisecondsSinceEpoch ~/ 1000 - 7200,
      });
      prefs = await SharedPreferences.getInstance();
      final auth = ScuAuth(
        prefs,
        logger: logger,
        cookieClientFactory: () => CookieClient(
          inner: MockClient((r) async => http.Response('{}', 200)),
        ),
      );

      await auth.init();

      expect(auth.isExpired, isTrue);
      expect(auth.isReady, isTrue);
    });

    test('session/save 500 抛网络错误，不触发登录、不声明过期', () async {
      final paths = <String>[];
      final inner = MockClient((request) async {
        paths.add(request.url.path);
        return http.Response('gateway error', 500, request: request);
      });
      final auth = _ScriptedScuAuth(
        prefs,
        logger: logger,
        cookieClientFactory: () => CookieClient(inner: inner),
      );
      var expiredNotified = 0;
      auth.onSessionExpired = () => expiredNotified++;
      await auth.init();

      await expectLater(auth.getClient(), throwsA(isA<ServiceException>()));

      expect(auth.autoLoginCalls, 0);
      expect(expiredNotified, 0);
      expect(auth.state, isNot(AuthState.expired));
      expect(
        paths.any((p) => p.contains('rest_token') || p.contains('captcha')),
        isFalse,
      );
    });

    for (final failure in [
      TimeoutException('request timed out'),
      http.ClientException('connection failed'),
      const HandshakeException('TLS handshake failed'),
    ]) {
      test('TTL 到期后 ${failure.runtimeType} 保留登录态并允许重试', () async {
        await prefs.setInt(
          kScuLoginTimestamp,
          DateTime.now().millisecondsSinceEpoch ~/ 1000 - 7200,
        );
        var online = false;
        http.Client newClient() => MockClient((request) async {
          if (!online) throw failure;
          return http.Response('{"success":true}', 200, request: request);
        });
        final auth = _ScriptedScuAuth(
          prefs,
          logger: logger,
          cookieClientFactory: () =>
              CookieClient(inner: newClient(), innerFactory: newClient),
        );
        addTearDown(auth.dispose);
        var expiredNotified = 0;
        auth.onSessionExpired = () => expiredNotified++;
        await auth.init();
        expect(auth.isExpired, isTrue);
        expect(auth.state, AuthState.ready);

        await expectLater(auth.getClient(), throwsA(same(failure)));

        expect(auth.state, AuthState.ready);
        expect(auth.accessToken, 'stale-token');
        expect(auth.autoLoginCalls, 0);
        expect(expiredNotified, 0);

        online = true;
        await auth.getClient();
        expect(auth.isExpired, isFalse);
        expect(auth.autoLoginCalls, 0);
      });
    }

    test('session/save 401 且自动登录可用时静默补登，不提示', () async {
      var sessionSaveCalls = 0;
      final inner = MockClient((request) async {
        if (request.url.path.endsWith('/session/save')) {
          sessionSaveCalls++;
          // 首次校验与刷新各被拒一次，补登后放行
          if (sessionSaveCalls <= 2) {
            return http.Response(
              '{"error":"invalid_token"}',
              401,
              request: request,
            );
          }
        }
        return http.Response('{"success":true}', 200, request: request);
      });
      final auth = _ScriptedScuAuth(
        prefs,
        logger: logger,
        cookieClientFactory: () => CookieClient(inner: inner),
      );
      var expiredNotified = 0;
      auth.onSessionExpired = () => expiredNotified++;
      await auth.init();

      final client = await auth.getClient();

      expect(client, isNotNull);
      expect(auth.autoLoginCalls, 1);
      expect(expiredNotified, 0);
      expect(auth.state, AuthState.ready);
    });

    test('自动登录开关关闭时，凭证被拒只提示一次，不发起任何登录请求', () async {
      final paths = <String>[];
      final inner = MockClient((request) async {
        paths.add(request.url.path);
        return http.Response(
          '{"error":"invalid_token"}',
          401,
          request: request,
        );
      });
      final auth = ScuAuth(
        prefs,
        logger: logger,
        cookieClientFactory: () => CookieClient(inner: inner),
      );
      var expiredNotified = 0;
      auth.onSessionExpired = () => expiredNotified++;
      await auth.init();

      await expectLater(
        auth.getClient(),
        throwsA(isA<UnauthenticatedException>()),
      );

      expect(expiredNotified, 1);
      expect(auth.state, AuthState.expired);
      expect(paths.any((p) => p.contains('rest_token')), isFalse);
      expect(paths.any((p) => p.contains('captcha')), isFalse);
    });

    test('autoLogin 在开关未开启时不读取凭据、不请求验证码', () async {
      final auth = _CaptchaCountingScuAuth(
        prefs,
        logger: logger,
        cookieClientFactory: () => CookieClient(
          inner: MockClient((r) async => http.Response('{}', 200)),
        ),
      );

      final ok = await auth.autoLogin();

      expect(ok, isFalse);
      expect(auth.captchaCalls, 0);
      expect(auth.credentialReads, 0);
    });

    test('init 是纯本地恢复：本地 TTL 过期也不发请求、不登录', () async {
      SharedPreferences.setMockInitialValues({
        kScuLoginTimestamp:
            DateTime.now().millisecondsSinceEpoch ~/ 1000 - 7200,
      });
      prefs = await SharedPreferences.getInstance();
      final paths = <String>[];
      final auth = _ScriptedScuAuth(
        prefs,
        logger: logger,
        cookieClientFactory: () => CookieClient(
          inner: MockClient((request) async {
            paths.add(request.url.path);
            return http.Response('{}', 200, request: request);
          }),
        ),
      );

      await auth.init();

      // 乐观 ready：TTL 只影响首次 getClient 是否提前重建 session，
      // 不构成「未登录」，因此启动阶段不产生任何请求。
      expect(auth.isReady, isTrue);
      expect(auth.isExpired, isTrue);
      expect(paths, isEmpty);
      expect(auth.autoLoginCalls, 0);
    });

    test('退出登录后冷启动不发起任何登录', () async {
      final first = _ScriptedScuAuth(
        prefs,
        logger: logger,
        cookieClientFactory: () => CookieClient(
          inner: MockClient((r) async => http.Response('{}', 200)),
        ),
      );
      await first.init();
      await first.logout();

      final paths = <String>[];
      final second = _ScriptedScuAuth(
        prefs,
        logger: logger,
        cookieClientFactory: () => CookieClient(
          inner: MockClient((request) async {
            paths.add(request.url.path);
            return http.Response('{}', 200, request: request);
          }),
        ),
      );
      await second.init();

      // 退出登录是用户的明确选择：冷启动既不能自动补登，
      // 也不能悄悄请求验证码。需要登录态时由功能入口按需认证并引导。
      expect(second.isReady, isFalse);
      expect(second.state, AuthState.unknown);
      expect(paths, isEmpty);
      expect(second.autoLoginCalls, 0);
    });

    test('开发者页伪造失效凭证后，下一次 getClient 走静默补登', () async {
      var sessionSaveCalls = 0;
      final inner = MockClient((request) async {
        if (request.url.path.endsWith('/session/save')) {
          sessionSaveCalls++;
          // 伪造凭证的首次校验与刷新各被拒一次，补登后放行
          if (sessionSaveCalls <= 2) {
            return http.Response(
              '{"error":"invalid_token"}',
              401,
              request: request,
            );
          }
        }
        return http.Response('{"success":true}', 200, request: request);
      });
      final auth = _ScriptedScuAuth(
        prefs,
        logger: logger,
        cookieClientFactory: () => CookieClient(inner: inner),
      );
      await auth.init();
      expect(auth.isReady, isTrue);

      expect(auth.debugFakeExpiredToken(), isTrue);
      // 本地仍乐观认为已登录，只有服务端拒绝才会暴露过期
      expect(auth.state, AuthState.ready);
      expect(auth.isExpired, isFalse);

      final client = await auth.getClient();

      expect(client, isNotNull);
      expect(auth.autoLoginCalls, 1);
      expect(auth.state, AuthState.ready);
    });

    test('未登录时伪造凭证返回 false，不产生任何请求', () async {
      FlutterSecureStorage.setMockInitialValues({});
      final paths = <String>[];
      final auth = _ScriptedScuAuth(
        prefs,
        logger: logger,
        cookieClientFactory: () => CookieClient(
          inner: MockClient((request) async {
            paths.add(request.url.path);
            return http.Response('{}', 200, request: request);
          }),
        ),
      );
      await auth.init();

      expect(auth.debugFakeExpiredToken(), isFalse);
      expect(paths, isEmpty);
      expect(auth.state, isNot(AuthState.ready));
    });
  });

  group('extractTokenErrorMessage', () {
    test('extracts message from business format', () {
      expect(
        extractTokenErrorMessage('{"success":false,"message":"密码错误"}'),
        '密码错误',
      );
    });

    test('extracts msg field', () {
      expect(extractTokenErrorMessage('{"msg":"账号或密码错误"}'), '账号或密码错误');
    });

    test('prefers message over OAuth error code', () {
      expect(
        extractTokenErrorMessage('{"message":"密码错误","error":"invalid_grant"}'),
        '密码错误',
      );
    });

    test('extracts OAuth error_description', () {
      expect(
        extractTokenErrorMessage(
          '{"error":"invalid_grant","error_description":"用户名或密码错误"}',
        ),
        '用户名或密码错误',
      );
    });

    test('falls back to OAuth error code', () {
      expect(
        extractTokenErrorMessage('{"error":"invalid_grant"}'),
        'invalid_grant',
      );
    });

    test('returns null for non-JSON body', () {
      expect(extractTokenErrorMessage('<html>gateway error</html>'), isNull);
    });

    test('returns null for empty or missing error fields', () {
      expect(extractTokenErrorMessage('{}'), isNull);
      expect(extractTokenErrorMessage('{"success":false}'), isNull);
      expect(extractTokenErrorMessage('{"message":""}'), isNull);
    });

    test('returns null for non-map JSON', () {
      expect(extractTokenErrorMessage('[1,2,3]'), isNull);
    });
  });
}

class _ScriptedScuAuth extends ScuAuth {
  int autoLoginCalls = 0;
  bool autoLoginResult = true;

  _ScriptedScuAuth(
    super.prefs, {
    required super.logger,
    required super.cookieClientFactory,
  });

  @override
  Future<bool> autoLogin() async {
    autoLoginCalls++;
    return autoLoginResult;
  }
}

/// 只用于验证 [ScuAuth.autoLogin] 的门槛：门槛未过时不得读取凭据、不得请求验证码。
class _CaptchaCountingScuAuth extends ScuAuth {
  int captchaCalls = 0;
  int credentialReads = 0;

  _CaptchaCountingScuAuth(
    super.prefs, {
    required super.logger,
    required super.cookieClientFactory,
  });

  @override
  Future<Map<String, String>?> getSavedCredentials() async {
    credentialReads++;
    return {'username': 'u', 'password': 'p'};
  }

  @override
  Future<CaptchaResult> fetchCaptcha() async {
    captchaCalls++;
    throw StateError('自动登录门槛未生效');
  }
}

class _TestScuAuth extends ScuAuth {
  final autoLoginStarted = Completer<void>();
  final allowAutoLoginToFinish = Completer<void>();
  int autoLoginCalls = 0;

  _TestScuAuth(
    super.prefs, {
    required super.logger,
    required super.cookieClientFactory,
  });

  @override
  Future<bool> autoLogin() async {
    autoLoginCalls++;
    if (!autoLoginStarted.isCompleted) autoLoginStarted.complete();
    await allowAutoLoginToFinish.future;
    return true;
  }
}
