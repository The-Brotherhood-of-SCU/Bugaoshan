import 'package:flutter_test/flutter_test.dart';
import 'package:bugaoshan/scu_backend/core/auth_coordinator.dart';
import 'package:bugaoshan/scu_backend/core/subsystem_auth.dart';
import 'package:bugaoshan/utils/app_logger.dart';

class _FakeModule implements SubsystemAuth {
  @override
  final String moduleId;

  @override
  final List<SubsystemAuth> dependencies;

  /// 第 n 次 ensureAuthenticated 调用（1-based）应当失败。
  Set<int> failures;

  int ensureCount = 0;
  int invalidateCount = 0;

  _FakeModule(
    this.moduleId, {
    this.dependencies = const [],
    this.failures = const {},
  });

  @override
  Future<void> ensureAuthenticated() async {
    ensureCount++;
    if (failures.contains(ensureCount)) {
      throw Exception('$moduleId ensure failed (call $ensureCount)');
    }
  }

  @override
  void invalidate() {
    invalidateCount++;
  }
}

AuthCoordinator _coordinator(List<SubsystemAuth> modules) {
  return AuthCoordinator(modules, logger: AppLogger());
}

void main() {
  group('AuthCoordinator.warmUpAll', () {
    test('全部模块一轮成功', () async {
      final a = _FakeModule('a');
      final b = _FakeModule('b');
      await _coordinator([a, b]).warmUpAll();
      expect(a.ensureCount, 1);
      expect(b.ensureCount, 1);
    });

    test('依赖失败的模块跳过下游，且不做定时补热', () async {
      final wfw = _FakeModule('wfw', failures: {1});
      final payapp = _FakeModule('payapp', dependencies: [wfw]);
      await _coordinator([wfw, payapp]).warmUpAll();

      // 失败只记日志，重试交给使用点的 ensureAuthenticated()
      expect(wfw.ensureCount, 1);
      expect(payapp.ensureCount, 0);
    });

    test('并发调用只跑一轮', () async {
      final a = _FakeModule('a');
      final coordinator = _coordinator([a]);
      await Future.wait([coordinator.warmUpAll(), coordinator.warmUpAll()]);
      expect(a.ensureCount, 1);
    });

    test('invalidateAll 覆盖全部注册模块，并允许发起新一轮', () async {
      final a = _FakeModule('a');
      final coordinator = _coordinator([a]);
      await coordinator.warmUpAll();
      coordinator.invalidateAll();
      await Future<void>.delayed(Duration.zero);
      await coordinator.warmUpAll();

      expect(a.invalidateCount, 1);
      expect(a.ensureCount, 2);
    });
  });
}
