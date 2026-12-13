import 'package:bugaoshan/injection/injector.dart';
import 'package:bugaoshan/scu_backend/core/subsystem_auth.dart';
import 'package:bugaoshan/utils/app_logger.dart';

/// 子系统认证的批量调度（显式触发，不参与启动链路）。
///
/// 每个模块只等待自己声明的依赖；依赖失败则跳过其下游。
/// 失败不做定时补热——使用点在进入功能时各自 `ensureAuthenticated()`，
/// 由真实需要驱动重试，避免启动与后台无谓的重复 SSO。
class AuthCoordinator {
  static const String _tag = 'AuthCoordinator';

  final List<SubsystemAuth> _modules;
  final AppLogger _log;

  Future<void>? _warmUpFuture;

  AuthCoordinator(Iterable<SubsystemAuth> modules, {AppLogger? logger})
    : _modules = List.unmodifiable(modules),
      _log = logger ?? getIt<AppLogger>();

  /// 对全部模块跑一轮认证（幂等，重复调用复用同一轮）。
  ///
  /// 仅保留给开发者页的手动重连；启动链路不再调用。
  Future<void> warmUpAll() {
    if (_warmUpFuture != null) return _warmUpFuture!;
    _log.i(_tag, 'warmUpAll: starting for ${_modules.length} modules');
    final future = _ensureRound(_modules).then((failed) {
      if (failed.isNotEmpty) {
        _log.w(
          _tag,
          'warmUpAll: ${failed.length} module(s) failed, '
          'left to on-demand retry: ${failed.map((m) => m.moduleId).join(', ')}',
        );
      }
    });
    _warmUpFuture = future;
    future.whenComplete(() {
      _log.i(_tag, 'warmUpAll: completed');
      // 仅清理仍指向本次的缓存：避免 invalidateAll 后新一轮 warmUpAll 的
      // future 被旧 whenComplete 回调误清。
      if (identical(_warmUpFuture, future)) _warmUpFuture = null;
    });
    return future;
  }

  /// 跑一轮 ensure（可传入上一轮失败的模块做定向补热），返回失败的模块。
  /// 依赖失败被跳过的模块同样计入失败，补热时会随依赖一起重试。
  Future<List<SubsystemAuth>> _ensureRound(
    Iterable<SubsystemAuth> targets,
  ) async {
    final futures = <SubsystemAuth, Future<bool>>{};

    Future<bool> ensure(SubsystemAuth auth, Set<SubsystemAuth> path) {
      final existing = futures[auth];
      if (existing != null) return existing;

      final moduleId = auth.moduleId;
      _log.d(_tag, 'ensure: start module=$moduleId');
      final future = () async {
        if (path.contains(auth)) {
          _log.w(_tag, 'ensure: dependency cycle at $moduleId');
          return false;
        }

        final nextPath = {...path, auth};
        final dependencyResults = await Future.wait(
          auth.dependencies.map((dep) => ensure(dep, nextPath)),
        );
        if (dependencyResults.any((ok) => !ok)) {
          _log.w(_tag, 'ensure: skip $moduleId, dependency failed');
          return false;
        }

        try {
          await auth.ensureAuthenticated();
          _log.i(_tag, 'ensure: ok module=$moduleId');
          return true;
        } catch (e, logStackTrace) {
          _log.e(_tag, 'ensure 失败', error: e, stackTrace: logStackTrace);

          return false;
        }
      }();

      futures[auth] = future;
      return future;
    }

    await Future.wait(targets.map((auth) => ensure(auth, const {})));

    final failed = <SubsystemAuth>[];
    for (final entry in futures.entries) {
      if (!await entry.value) failed.add(entry.key);
    }
    return failed;
  }

  void invalidateAll() {
    _warmUpFuture = null;
    _log.d(_tag, 'invalidateAll');
    for (final module in _modules) {
      module.invalidate();
    }
  }
}
