import 'dart:async';
import 'dart:convert';
import 'dart:io' show TlsException;

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:crypto/crypto.dart';
import 'package:bugaoshan/injection/injector.dart';
import 'package:bugaoshan/utils/secure_storage.dart';
import 'package:bugaoshan/scu_backend/core/auth_state.dart';
import 'package:bugaoshan/scu_backend/core/scu_exceptions.dart';
import 'package:bugaoshan/services/ocr_service.dart';
import 'package:bugaoshan/scu_backend/core/cookie_client.dart';
import 'package:bugaoshan/utils/app_logger.dart';
import 'package:bugaoshan/utils/constants.dart';
import 'package:bugaoshan/utils/json_utils.dart';
import 'package:bugaoshan/scu_backend/core/sm2_crypto.dart';
import 'package:bugaoshan/utils/storage_keys.dart';

/// 教务系统 base URL（该服务器不支持 HTTPS）
const kZhjwBase = 'http://zhjw.scu.edu.cn';
const _sessionDurationSeconds = 3600;

/// 从 rest_token 失败响应体中提取具体错误信息；无法解析或没有错误字段时返回 null。
/// 兼容业务格式（success/message/msg）与 OAuth 格式（error/error_description）。
///
/// [visibleForTesting]：纯解析函数，供单元测试覆盖各类响应格式。
@visibleForTesting
String? extractTokenErrorMessage(String body) {
  try {
    final decoded = jsonDecode(body);
    if (decoded is Map<String, dynamic>) {
      for (final key in const [
        'message',
        'msg',
        'error_description',
        'description',
        'error',
      ]) {
        final value = decoded[key];
        if (value is String && value.isNotEmpty) return value;
      }
    }
  } catch (_) {
    // 非 JSON 响应（网关错误页等），回退到 HTTP 状态码
  }
  return null;
}

/// SCU 统一身份认证（第3层）
///
/// 合并原 ScuAuthService + ScuAuthSession，职责：
/// - 登录（密码 + SM2 加密 + 验证码）
/// - token 持久化（FlutterSecureStorage）
/// - 统一认证 session 绑定（CookieClient）
/// - 过期检测（1小时 TTL）+ 自动续期（bindSession → autoLogin）
/// - 并发安全的刷新互斥（_synchronizedRefresh）
///
/// 续期失败时抛 [UnauthenticatedException]，由上层 API Service 捕获重试。
class ScuAuth extends ChangeNotifier {
  static const String _tag = 'ScuAuth';

  static const _base = 'https://id.scu.edu.cn';
  static const _clientId = '1371cbeda563697537f28d99b4744a973uDKtgYqL5B';
  static const _enterpriseId = 'scdx';

  static final _headers = {
    'Accept': 'application/json, text/plain, */*',
    'Content-Type': 'application/json;charset=UTF-8',
    'Origin': _base,
    'Referer': '$_base/frontend/login',
    'User-Agent': kDefaultUserAgent,
  };

  final SharedPreferences _prefs;
  final AppLogger _log;
  final CookieClient Function() _cookieClientFactory;

  String? _accessToken;
  String? _principal;
  int? _loginTimestamp;
  CookieClient? _cachedClient;
  Future<CookieClient>? _bindSessionFuture;

  AuthState _state = AuthState.unknown;

  /// 刷新互斥锁，防止多个并发请求同时触发刷新。
  Completer<bool>? _refreshCompleter;

  /// 登出代次：logout() 时自增，使仍在飞行中的刷新放弃写回结果，
  /// 避免「登出后 autoLogin 把新 token 写回、静默撤销登出」。
  int _authEpoch = 0;

  /// 当 session 过期且自动刷新失败时调用。
  /// 用于在 UI 层显示提示（如 snackbar），由 SessionExpiredListener 注册。
  VoidCallback? onSessionExpired;

  ScuAuth(
    this._prefs, {
    AppLogger? logger,
    CookieClient Function()? cookieClientFactory,
  }) : _log = logger ?? getIt<AppLogger>(),
       _cookieClientFactory = cookieClientFactory ?? (() => CookieClient());

  // ─── 状态 ───────────────────────────────────────────────────────

  AuthState get state => _state;
  bool get isReady => _state == AuthState.ready;

  bool get isExpired {
    if (_loginTimestamp == null) return true;
    final now = DateTime.now().millisecondsSinceEpoch ~/ 1000;
    return now - _loginTimestamp! > _sessionDurationSeconds;
  }

  String? get accessToken => _accessToken;
  String? get principal => _principal;

  @protected
  set state(AuthState value) {
    if (_state != value) {
      final prev = _state;
      _state = value;
      _log.i(_tag, 'state ${prev.name} -> ${value.name}');
      notifyListeners();
    }
  }

  // ─── 初始化 ─────────────────────────────────────────────────────

  /// 从安全存储恢复 token（应用启动时调用）。
  Future<void> init() async {
    try {
      _accessToken = await SecureStorageProvider.instance
          .read(key: kScuAccessToken)
          .catchError((Object error, StackTrace stackTrace) {
            _log.e(_tag, '读取保存的会话失败', error: error, stackTrace: stackTrace);
            return null;
          });
      _principal = await _restorePrincipal(_accessToken);
      _loginTimestamp = _prefs.getInt(kScuLoginTimestamp);

      // 乐观恢复：有 token 即视为已登录，是否仍被服务端接受由首次业务请求裁决。
      // 本地 TTL（[isExpired]）只用于判断「是否值得提前重建 session」，不再作为登录判据
      // ——按 TTL 把用户判为未登录，会让冷启动无谓地走一次密码 + 验证码登录。
      if (_accessToken != null) {
        _log.i(_tag, 'init: token restored (unverified), ts=$_loginTimestamp');
        state = AuthState.ready;
      } else {
        _log.d(_tag, 'init: no saved token');
      }
    } catch (e, logStackTrace) {
      _log.e(_tag, 'init 失败', error: e, stackTrace: logStackTrace);
    }
  }

  // ─── 登录 ─────────────────────────────────────────────────────

  /// 获取验证码
  Future<CaptchaResult> fetchCaptcha() async {
    return _log.guard(_tag, '获取验证码', () async {
      final ts = DateTime.now().millisecondsSinceEpoch;
      final uri = Uri.parse(
        '$_base/api/public/bff/v1.2/one_time_login/captcha'
        '?_enterprise_id=$_enterpriseId&timestamp=$ts',
      );
      final resp = await http.get(uri, headers: _headers).timeout(kHttpTimeout);

      Map<String, dynamic> json;
      try {
        json = parseJson(
          resp.body,
          'captcha',
          (msg) => ScuLoginException(msg),
          logger: _log,
        );
      } on ScuLoginException catch (logError, logStackTrace) {
        _log.e(
          _tag,
          'fetchCaptcha 失败',
          error: logError,
          stackTrace: logStackTrace,
        );
        // 网关 5xx/维护页等非 JSON 响应，抛简洁错误并附状态码
        _log.w(_tag, 'fetchCaptcha: HTTP ${resp.statusCode}, 非 JSON 响应');
        throw ScuLoginException('验证码接口请求失败(HTTP ${resp.statusCode})');
      }
      final data = json['data'];
      if (data == null) {
        _log.w(_tag, 'fetchCaptcha: missing data field');
        throw ScuLoginException('验证码接口返回异常，缺少 data 字段');
      }
      final dataMap = data as Map<String, dynamic>;

      final captchaImg =
          (dataMap['captcha'] ??
                  dataMap['image'] ??
                  dataMap['img'] ??
                  dataMap['captchaImage'])
              ?.toString();
      final code = dataMap['code']?.toString();

      if (captchaImg == null || code == null) {
        _log.w(_tag, 'fetchCaptcha: missing captcha/code fields');
        throw ScuLoginException('验证码字段解析失败');
      }
      _log.d(_tag, 'fetchCaptcha: ok (${captchaImg.length}B)');
      return CaptchaResult(code: code, captchaBase64: captchaImg);
    });
  }

  /// 登录（密码 + SM2 加密 + 验证码）
  Future<void> login({
    required String username,
    required String password,
    required String captchaCode,
    required String captchaText,
  }) async {
    return _log.guard(_tag, '校园账号登录', () async {
      _log.i(_tag, 'login: start');
      // 1. 获取 SM2 公钥（服务端偶发 500，加重试）
      Map<String, dynamic>? sm2Data;
      for (int attempt = 0; attempt < 3; attempt++) {
        try {
          final sm2Resp = await http
              .post(
                Uri.parse('$_base/api/public/bff/v1.2/sm2_key'),
                headers: _headers,
                body: '{}',
              )
              .timeout(kHttpTimeout);
          final sm2Json = parseJson(
            sm2Resp.body,
            'sm2_key',
            (msg) => ScuLoginException(msg),
            logger: _log,
          );
          sm2Data = sm2Json['data'] as Map<String, dynamic>?;
          if (sm2Data != null &&
              sm2Data['publicKey'] != null &&
              sm2Data['code'] != null) {
            break;
          }
        } catch (e, logStackTrace) {
          _log.e(_tag, 'login 失败', error: e, stackTrace: logStackTrace);
          // 偶发 500 返回的是非 JSON 错误页，解析/超时异常视为一次失败继续重试
        }
        if (attempt < 2) {
          await Future.delayed(const Duration(milliseconds: 500));
        }
      }
      if (sm2Data == null) {
        _log.w(_tag, 'login: sm2_key failed after 3 attempts');
        throw ScuLoginException('SM2 公钥接口返回异常');
      }
      final publicKey = sm2Data['publicKey']?.toString();
      final sm2Code = sm2Data['code']?.toString();
      if (publicKey == null || sm2Code == null) {
        _log.w(_tag, 'login: sm2_key missing publicKey/code fields');
        throw ScuLoginException('SM2 公钥字段缺失');
      }
      _log.d(_tag, 'login: sm2 key acquired');

      // 2. SM2 C1C2C3 加密密码
      final encryptedPassword = SM2Crypto.encryptWithBase64Key(
        password,
        publicKey,
      );

      // 3. 请求 token
      final payload = jsonEncode({
        'client_id': _clientId,
        'grant_type': 'password',
        'scope': 'read',
        'username': username,
        'password': encryptedPassword,
        '_enterprise_id': _enterpriseId,
        'sm2_code': sm2Code,
        'cap_code': captchaCode,
        'cap_text': captchaText,
      });

      final tokenResp = await http
          .post(
            Uri.parse('$_base/api/public/bff/v1.2/rest_token'),
            headers: _headers,
            body: payload,
          )
          .timeout(kHttpTimeout);

      if (tokenResp.statusCode < 200 || tokenResp.statusCode >= 300) {
        // 密码错误等服务端以非 2xx（如 400）返回，且 body 里带有具体原因；
        // 先尝试提取，避免只显示笼统的 HTTP 状态码。
        final detail = extractTokenErrorMessage(tokenResp.body);
        if (detail != null) {
          _log.w(
            _tag,
            'login: rest_token HTTP ${tokenResp.statusCode}: $detail',
          );
          throw ScuLoginException(detail);
        }
        _log.w(_tag, 'login: rest_token HTTP ${tokenResp.statusCode}');
        throw ScuLoginException('登录请求失败(HTTP ${tokenResp.statusCode})');
      }

      final result = parseJson(
        tokenResp.body,
        'rest_token',
        (msg) => ScuLoginException(msg),
        logger: _log,
      );
      if (result['success'] != true) {
        final msg =
            result['message']?.toString() ??
            result['msg']?.toString() ??
            '登录失败';
        _log.w(_tag, 'login: rejected: $msg');
        throw ScuLoginException(msg);
      }

      final tokenData = result['data'] as Map<String, dynamic>?;
      final token = tokenData?['access_token']?.toString();
      if (token == null) {
        _log.w(_tag, 'login: missing access_token in response');
        throw ScuLoginException('Token 字段缺失');
      }

      // 登录成功
      _accessToken = token;
      _principal = username;
      _cachedClient = null;
      _bindSessionFuture = null;
      _loginTimestamp = DateTime.now().millisecondsSinceEpoch ~/ 1000;
      final secure = SecureStorageProvider.instance;
      await secure.write(key: kScuAccessToken, value: _accessToken!);
      await secure.write(
        key: kScuPrincipalBinding,
        value: jsonEncode({
          'principal': _principal,
          'tokenFingerprint': _tokenFingerprint(_accessToken!),
        }),
      );
      await _prefs.setInt(kScuLoginTimestamp, _loginTimestamp!);
      _log.i(_tag, 'login: ok, token len=${token.length}');
      state = AuthState.ready;
    });
  }

  // ─── Session 绑定 ─────────────────────────────────────────────

  /// 将 token 绑定到统一认证服务端 session，返回携带 id.scu.edu.cn cookie 的 Client。
  /// 子系统 SSO 由各自的 Auth 模块负责，避免互不依赖的模块相互阻塞。
  Future<CookieClient> bindSession() async {
    if (_accessToken == null) {
      throw const UnauthenticatedException('未登录');
    }

    if (_cachedClient != null) {
      _log.d(_tag, 'bindSession: cache hit');
      return _cachedClient!;
    }

    // 并发保护：多个调用者同时 bindSession 时，只执行一次 SSO 握手
    if (_bindSessionFuture != null) return _bindSessionFuture!;

    _log.i(_tag, 'bindSession: starting SSO handshake');
    _bindSessionFuture = _log.guard(_tag, '绑定统一认证会话', _doBindSession);
    try {
      return await _bindSessionFuture!;
    } finally {
      _bindSessionFuture = null;
    }
  }

  Future<CookieClient> _doBindSession() async {
    final client = _cookieClientFactory();

    // ── Step 1: 保存 token 到服务端 session（必须成功）
    final sessionResp = await client.post(
      Uri.parse('$_base/api/bff/v1.2/commons/session/save'),
      headers: {..._headers, 'Authorization': 'Bearer $_accessToken'},
      body: '{}',
    );
    if (sessionResp.statusCode == 401 || sessionResp.statusCode == 403) {
      _log.w(_tag, 'bindSession: token rejected (${sessionResp.statusCode})');
      throw const UnauthenticatedException('统一认证 token 已失效');
    }
    if (sessionResp.statusCode < 200 || sessionResp.statusCode >= 300) {
      _log.w(_tag, 'bindSession: session/save HTTP ${sessionResp.statusCode}');
      throw ServiceException(
        'session/save 请求失败',
        statusCode: sessionResp.statusCode,
      );
    }
    final sessionResult = parseJson(
      sessionResp.body,
      'session/save',
      (msg) => ServiceException(msg),
      logger: _log,
    );
    if (sessionResult['error']?.toString().toLowerCase() == 'invalid_token') {
      _log.w(_tag, 'bindSession: invalid_token response');
      throw const UnauthenticatedException('统一认证 token 已失效');
    }
    if (sessionResult['success'] != true) {
      _log.w(_tag, 'bindSession: session/save rejected');
      throw ServiceException(
        'session/save 失败: ${sessionResp.body}',
        statusCode: sessionResp.statusCode,
      );
    }

    client.reusable = true;
    _cachedClient = client;
    _log.i(_tag, 'bindSession: ok');
    return client;
  }

  /// 清除缓存的 Client，下次 [bindSession] 会重新执行 SSO 握手。
  void invalidateCachedClient() {
    if (_cachedClient != null) {
      _log.d(_tag, 'invalidateCachedClient');
    }
    _cachedClient = null;
  }

  // ─── 获取已认证 Client（核心方法）────────────────────────────

  /// 获取已认证的 CookieClient。
  ///
  /// 内部流程：
  /// 1. 检查 TTL（1小时），未过期直接返回
  /// 2. 过期 → 调用 [_synchronizedRefresh]（并发安全，N 并发 = 1 次刷新）
  /// 3. 刷新成功 → 返回 client
  /// 4. 刷新失败 → 调用 [onSessionExpired] → 抛 [UnauthenticatedException]
  Future<CookieClient> getClient() async {
    // 从未登录：既没有 token 可续期，也不存在「会话过期」这回事。
    // 必须挡在 [isExpired] 之前——无 token 时 isExpired 恒为 true，若任其
    // 进入续期分支，_doRefresh 会因缺 token 直接失败并回调 onSessionExpired，
    // 把「未登录」误报成「登录会话已过期」，在未登录页面上反复弹出提示。
    if (_accessToken == null) {
      throw const UnauthenticatedException('未登录');
    }

    if (isExpired) {
      _log.w(_tag, 'getClient: token expired, refreshing');
      final refreshed = await _synchronizedRefresh();
      if (!refreshed) {
        _log.e(_tag, 'getClient: refresh failed, session expired');
        onSessionExpired?.call();
        throw const UnauthenticatedException();
      }

      return await bindSession();
    }

    try {
      return await bindSession();
    } on UnauthenticatedException catch (logError, logStackTrace) {
      _log.e(_tag, 'getClient 失败', error: logError, stackTrace: logStackTrace);
      _log.w(_tag, 'getClient: server rejected token, refreshing');
      final refreshed = await _synchronizedRefresh();
      if (!refreshed) {
        _log.e(_tag, 'getClient: refresh failed, session expired');
        onSessionExpired?.call();
        throw const UnauthenticatedException();
      }
      return await bindSession();
    } on ServiceException catch (logError, logStackTrace) {
      _log.e(_tag, 'getClient 失败', error: logError, stackTrace: logStackTrace);
      // bindSession 非鉴权失败（如 session/save 服务端瞬时错误），触发一次刷新尝试自愈。
      // 刷新若同样因网络失败，会原样抛出 ServiceException —— 不转换为「未登录」，
      // 否则一次网络抖动就会显示成「会话已过期，请重新登录」。
      _log.w(_tag, 'getClient: bindSession service error, refreshing');
      final refreshed = await _synchronizedRefresh();
      if (!refreshed) {
        _log.e(_tag, 'getClient: refresh failed, session expired');
        onSessionExpired?.call();
        throw const UnauthenticatedException();
      }
      return await bindSession();
    }
  }

  /// 获取 access token（给 WfwAuth 等需要 Bearer token 的场景）。
  ///
  /// 逻辑同 [getClient]，但只返回 token 字符串。
  Future<String> getAccessToken() async {
    // 同 [getClient]：未登录不是「过期」，不能触发过期提示。
    if (_accessToken == null) {
      throw const UnauthenticatedException('未登录');
    }

    if (isExpired) {
      _log.w(_tag, 'getAccessToken: token expired, refreshing');
      final refreshed = await _synchronizedRefresh();
      if (!refreshed) {
        _log.e(_tag, 'getAccessToken: refresh failed, session expired');
        onSessionExpired?.call();
        throw const UnauthenticatedException();
      }
    }

    return _accessToken!;
  }

  // ─── 续期 ─────────────────────────────────────────────────────

  /// 并发安全的续期。多个调用者共享同一刷新结果。
  Future<bool> _synchronizedRefresh() async {
    if (_refreshCompleter != null) {
      _log.d(_tag, 'refresh: awaiting existing refresh');
      return _refreshCompleter!.future;
    }
    _log.i(_tag, 'refresh: starting (single-flight)');
    final completer = Completer<bool>();
    _refreshCompleter = completer;
    // 并发等待者可能晚于本次刷新加入；先标记 future 已被监听，
    // 避免刷新失败（异常路径）时产生未捕获的异步错误。
    completer.future.ignore();
    final epoch = _authEpoch;
    try {
      final result = await _doRefresh();
      _log.i(_tag, 'refresh: ${result ? "ok" : "failed"}');
      if (!completer.isCompleted) completer.complete(result);
      return result;
    } catch (e, logStackTrace) {
      _log.e(
        _tag,
        '_synchronizedRefresh 失败',
        error: e,
        stackTrace: logStackTrace,
      );
      // 已登出时不覆盖状态，避免登出被飞行中的刷新撤销；
      // 网络类失败也不覆盖——它不是鉴权失败，保持 ready 让页面按「网络错误 + 重试」处理，
      // 而不是把一次超时显示成「请重新登录」。
      // IOClient 会直接抛出 TLS 握手异常，不一定包装为 ClientException。
      final isNetworkFailure =
          e is ServiceException ||
          e is TimeoutException ||
          e is TlsException ||
          e is http.ClientException;
      if (_authEpoch == epoch && !isNetworkFailure) {
        state = AuthState.error;
      }

      if (!completer.isCompleted) completer.completeError(e);
      rethrow;
    } finally {
      if (identical(_refreshCompleter, completer)) _refreshCompleter = null;
    }
  }

  /// 实际续期逻辑：
  /// 1. 清除缓存 client → 尝试 bindSession（服务端 token 可能仍有效）
  /// 2. token 被服务端拒绝（401 / `invalid_token`）→ autoLogin（凭据 + OCR 验证码）
  /// 3. 网络 / 5xx / 网关错误 → 原样抛出，不降级为登录
  /// 4. 全部失败 → 返回 false
  Future<bool> _doRefresh() async {
    if (_accessToken == null) {
      _log.w(_tag, '_doRefresh: no token, giving up');
      state = AuthState.expired;
      return false;
    }

    final epoch = _authEpoch;

    // 1. 清除缓存，强制重新 SSO 握手
    invalidateCachedClient();

    // 2. 尝试用现有 token 重新绑定
    try {
      final client = await bindSession();
      // 刷新期间如果用户已登出，放弃把结果写回
      if (_authEpoch != epoch) {
        client.close();
        _log.w(_tag, '_doRefresh: logged out during refresh');
        return false;
      }
      client.close();
      _loginTimestamp = DateTime.now().millisecondsSinceEpoch ~/ 1000;
      await _prefs.setInt(kScuLoginTimestamp, _loginTimestamp!);
      state = AuthState.ready;
      return true;
    } on UnauthenticatedException catch (logError, logStackTrace) {
      _log.w(_tag, '_doRefresh: token rejected, trying autoLogin');
      _log.d(_tag, '  reason: $logError\n$logStackTrace');
    } on ServiceException catch (logError, logStackTrace) {
      // 网络超时 / 5xx，登录同样会失败：不能把网络问题升级为一次密码 + OCR 登录，
      // 也不能宣称「会话已过期」。交给上层如实报网络错误。
      _log.e(_tag, '_doRefresh 失败', error: logError, stackTrace: logStackTrace);
      rethrow;
    }

    // 3. 服务端明确拒绝：静默补登（是否允许登录由 autoLogin 内部的开关门槛决定）
    try {
      final success = await autoLogin();
      if (success) {
        if (_authEpoch != epoch) {
          _log.w(_tag, '_doRefresh: logged out during autoLogin');
          return false;
        }
        state = AuthState.ready;
        return true;
      }
    } catch (e, logStackTrace) {
      _log.e(_tag, '_doRefresh 失败', error: e, stackTrace: logStackTrace);
    }

    state = AuthState.expired;
    return false;
  }

  /// 强制刷新（供外部调用，如 AuthManager.refreshAll 替代逻辑）。
  Future<bool> refresh() => _synchronizedRefresh();

  // ─── 登出 ─────────────────────────────────────────────────────

  Future<void> logout() async {
    return _log.guard(_tag, '退出登录', () async {
      _log.i(_tag, 'logout: clearing session');
      // 使飞行中的刷新失效，并唤醒等待者，避免登出被撤销、并发调用者永久挂起
      _authEpoch++;
      final pending = _refreshCompleter;
      _refreshCompleter = null;
      if (pending != null && !pending.isCompleted) {
        pending.complete(false);
      }

      _cachedClient?.closeForce();
      _accessToken = null;
      _principal = null;
      _cachedClient = null;
      _bindSessionFuture = null;
      _loginTimestamp = null;
      await SecureStorageProvider.instance.delete(key: kScuAccessToken);
      await SecureStorageProvider.instance.delete(key: kScuPrincipalBinding);
      await _prefs.remove(kScuLoginTimestamp);
      state = AuthState.unknown;
    });
  }

  Future<String?> _restorePrincipal(String? token) async {
    if (token == null) return null;
    final secure = SecureStorageProvider.instance;
    final raw = await secure.read(key: kScuPrincipalBinding);
    if (raw == null) return null;

    try {
      final binding = jsonDecode(raw) as Map<String, dynamic>;
      final principal = binding['principal']?.toString();
      final fingerprint = binding['tokenFingerprint']?.toString();
      if (principal == null ||
          principal.isEmpty ||
          fingerprint != _tokenFingerprint(token)) {
        await secure.delete(key: kScuPrincipalBinding);
        return null;
      }
      return principal;
    } catch (logError, logStackTrace) {
      _log.e(
        _tag,
        '_restorePrincipal 失败',
        error: logError,
        stackTrace: logStackTrace,
      );
      await secure.delete(key: kScuPrincipalBinding);
      return null;
    }
  }

  String _tokenFingerprint(String token) {
    return sha256.convert(utf8.encode(token)).toString();
  }

  // ─── 凭据管理（自动登录用）──────────────────────────────────

  Future<void> saveCredentials(String username, String password) async {
    return _log.guard(_tag, '保存登录凭据', () async {
      final storage = SecureStorageProvider.instance;
      await storage.write(key: kScuRememberPassword, value: 'true');
      await storage.write(key: kScuSavedUsername, value: username);
      await storage.write(key: kScuSavedPassword, value: password);
    });
  }

  Future<Map<String, String>?> getSavedCredentials() async {
    return _log.guard(_tag, '读取登录凭据', () async {
      final storage = SecureStorageProvider.instance;
      final remember = await storage.read(key: kScuRememberPassword);
      if (remember != 'true') return null;
      final username = await storage.read(key: kScuSavedUsername);
      final password = await storage.read(key: kScuSavedPassword);
      if (username != null && password != null) {
        return {'username': username, 'password': password};
      }
      return null;
    });
  }

  Future<void> clearCredentials() async {
    return _log.guard(_tag, '清除登录凭据', () async {
      final storage = SecureStorageProvider.instance;
      await storage.delete(key: kScuRememberPassword);
      await storage.delete(key: kScuSavedUsername);
      await storage.delete(key: kScuSavedPassword);
    });
  }

  /// 「自动登录」开关是否开启。
  ///
  /// 登录门槛的唯一实现：业务路径的静默补登（[_doRefresh]）与启动路径
  /// （[ScuAuthProvider.autoLogin]）都必须经过这里，避免两处判定漂移后
  /// 出现「设置里关掉了，后台仍在登录」。
  Future<bool> isAutoLoginEnabled() async {
    try {
      final value = await SecureStorageProvider.instance.read(
        key: kScuAutoLogin,
      );
      return value == 'true';
    } catch (e, logStackTrace) {
      _log.e(_tag, '读取自动登录开关失败', error: e, stackTrace: logStackTrace);
      // 安全存储读取失败（如 keystore 损坏）回退为未开启
      return false;
    }
  }

  /// 自动登录（从安全存储恢复凭据 + OCR 验证码）。
  ///
  /// 门槛：自动登录开关开启 + 已保存凭据。缺一即返回 false，由调用方决定是否提示登录。
  Future<bool> autoLogin() async {
    if (!await isAutoLoginEnabled()) {
      _log.d(_tag, 'autoLogin: disabled by setting');
      return false;
    }
    final credentials = await getSavedCredentials();
    if (credentials == null) {
      _log.d(_tag, 'autoLogin: no saved credentials');
      return false;
    }
    _log.i(_tag, 'autoLogin: starting');

    try {
      final captcha = await fetchCaptcha();

      String captchaText;
      try {
        final comma = captcha.captchaBase64.indexOf(',');
        final raw = comma >= 0
            ? captcha.captchaBase64.substring(comma + 1)
            : captcha.captchaBase64;
        final imageBytes = base64.decode(raw);
        captchaText = await OcrService.performOcr(imageBytes);
      } catch (e, logStackTrace) {
        _log.e(_tag, 'autoLogin 失败', error: e, stackTrace: logStackTrace);

        return false;
      }

      await login(
        username: credentials['username']!,
        password: credentials['password']!,
        captchaCode: captcha.code,
        captchaText: captchaText,
      );
      _log.i(_tag, 'autoLogin: ok');
      return true;
    } catch (e, logStackTrace) {
      _log.e(_tag, 'autoLogin 失败', error: e, stackTrace: logStackTrace);

      return false;
    }
  }

  // ─── 调试用：手动把登录态推到「过期」 ──────────────────────────────
  //
  // 入口位于开发者页面，供真机观察提示与补登行为，不参与任何业务逻辑。

  /// 伪装「本地仍以为已登录、服务端却不认这张凭证」。
  ///
  /// 把内存 token 换成无效值并丢弃缓存的 client；本地时间戳保持不变，
  /// 因此 [state] 仍是 ready、[isExpired] 仍为 false —— 与「隔夜后 token
  /// 已失效、但 App 刚冷启动」的状态一致。下一次 [getClient] 会在
  /// session/save 处被拒绝，从而走上静默补登。
  ///
  /// 返回 false 表示当前根本没有 token（未登录），无需伪造。
  bool debugFakeExpiredToken() {
    if (_accessToken == null) {
      _log.w(_tag, 'debug: no token to fake (already logged out)');
      return false;
    }
    _accessToken = 'debug-invalid-token';
    invalidateCachedClient();
    notifyListeners();
    _log.w(_tag, 'debug: access token faked invalid');
    return true;
  }

  /// 伪装「本地 TTL 已到期」，token 本身保持有效。
  ///
  /// 时间戳前移 [age]（默认 2 小时，大于 1 小时的会话时长）。下一次
  /// [getClient] 会先重建 session；服务端仍接受旧 token 时不产生登录 ——
  /// 用于对照「TTL 到期 ≠ 必须登录」。
  Future<void> debugExpireLocalTtl({
    Duration age = const Duration(hours: 2),
  }) async {
    final now = DateTime.now().millisecondsSinceEpoch ~/ 1000;
    _loginTimestamp = now - age.inSeconds - _sessionDurationSeconds;
    await _prefs.setInt(kScuLoginTimestamp, _loginTimestamp!);
    notifyListeners();
    _log.w(_tag, 'debug: local TTL forced expired (age=${age.inMinutes}m)');
  }
}

/// 验证码结果
class CaptchaResult {
  final String code;
  final String captchaBase64;
  const CaptchaResult({required this.code, required this.captchaBase64});
}
