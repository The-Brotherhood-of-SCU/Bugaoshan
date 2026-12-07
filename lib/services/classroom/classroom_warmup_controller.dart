// ignore_for_file: prefer_initializing_formals

import 'dart:async';

import 'package:bugaoshan/models/course.dart';
import 'package:bugaoshan/services/classroom/classroom_building_resolver.dart';
import 'package:bugaoshan/services/classroom/classroom_cache_repository.dart';
import 'package:bugaoshan/services/classroom/classroom_catalog_service.dart';
import 'package:bugaoshan/services/classroom/classroom_fetch_scheduler.dart';
import 'package:bugaoshan/services/classroom/classroom_warmup_planner.dart';
import 'package:bugaoshan/utils/app_log.dart';
import 'package:flutter/foundation.dart';

/// 预热状态。
enum ClassroomWarmupStatus { idle, planning, running, paused, done, cancelled }

/// 可观测的预热进度。
class ClassroomWarmupProgress {
  const ClassroomWarmupProgress({
    required this.status,
    required this.phase,
    required this.searchDate,
    required this.total,
    required this.completed,
    required this.failed,
    required this.unresolved,
  });

  static const ClassroomWarmupProgress idle = ClassroomWarmupProgress(
    status: ClassroomWarmupStatus.idle,
    phase: null,
    searchDate: '',
    total: 0,
    completed: 0,
    failed: 0,
    unresolved: 0,
  );

  final ClassroomWarmupStatus status;
  final ClassroomWarmupPhase? phase;
  final String searchDate;
  final int total;
  final int completed;
  final int failed;
  final int unresolved;
}

/// 每天首次进入教室页时触发、按课表三阶段预热当天楼栋。
///
/// 不持久化「今天已预热」标记：重启后重新规划，但新鲜缓存会被调度器直接跳过。
class ClassroomWarmupController {
  ClassroomWarmupController({
    required ClassroomCatalogService catalog,
    required ValueListenable<List<Course>> courses,
    required ValueListenable<ScheduleConfig?> scheduleConfig,
    required Listenable auth,
    required bool Function() isLoggedIn,
    required ClassroomFetchScheduler scheduler,
    ClassroomBuildingResolver resolver = const ClassroomBuildingResolver(),
    ClassroomWarmupPlanner planner = const ClassroomWarmupPlanner(),
    DateTime Function()? clock,
    Duration notifyInterval = const Duration(milliseconds: 200),
    Duration dayCheckInterval = const Duration(minutes: 1),
  }) : _catalog = catalog,
       _courses = courses,
       _scheduleConfig = scheduleConfig,
       _auth = auth,
       _isLoggedIn = isLoggedIn,
       _scheduler = scheduler,
       _resolver = resolver,
       _planner = planner,
       _clock = clock ?? DateTime.now,
       _notifyInterval = notifyInterval {
    _catalog.addListener(_onCatalogChanged);
    _courses.addListener(_onCoursesChanged);
    _scheduleConfig.addListener(_onCoursesChanged);
    _auth.addListener(_onAuthChanged);
    _dayTimer = Timer.periodic(dayCheckInterval, (_) => _checkDayRollover());
  }

  static const String _tag = 'ClassroomWarmupController';
  static const int _maxConsecutiveFailures = 3;
  static const Duration _resumeDelay = Duration(seconds: 60);

  final ClassroomCatalogService _catalog;
  final ValueListenable<List<Course>> _courses;
  final ValueListenable<ScheduleConfig?> _scheduleConfig;
  final Listenable _auth;
  final bool Function() _isLoggedIn;
  final ClassroomFetchScheduler _scheduler;
  final ClassroomBuildingResolver _resolver;
  final ClassroomWarmupPlanner _planner;
  final DateTime Function() _clock;
  final Duration _notifyInterval;

  final ValueNotifier<ClassroomWarmupProgress> _progress =
      ValueNotifier<ClassroomWarmupProgress>(ClassroomWarmupProgress.idle);
  final Map<ClassroomCacheKey, ClassroomWarmupTarget> _pending =
      <ClassroomCacheKey, ClassroomWarmupTarget>{};

  Timer? _dayTimer;
  Timer? _notifyTimer;
  Timer? _resumeTimer;
  ClassroomWarmupProgress? _pendingSnapshot;
  ClassroomWarmupPlan? _plan;
  String? _lastStartedDate;
  var _runId = 0;
  var _completed = 0;
  var _failed = 0;
  var _consecutiveFailures = 0;
  bool _paused = false;
  bool _starting = false;
  bool _rebuilding = false;
  bool _disposed = false;

  ValueListenable<ClassroomWarmupProgress> get progress => _progress;

  ClassroomWarmupStatus get _status => _progress.value.status;

  bool get hasStartedToday =>
      _lastStartedDate != null && _lastStartedDate == _today();

  /// 页面首次显示/登录恢复时调用；幂等。
  void startForToday() {
    if (_disposed || _starting) return;
    if (hasStartedToday && _status != ClassroomWarmupStatus.cancelled) {
      return;
    }
    if (!_isLoggedIn()) return;
    unawaited(_start());
  }

  Future<void> _start() async {
    _starting = true;
    try {
      await _catalog.ensure();
      if (_disposed ||
          !_isLoggedIn() ||
          _catalog.state != ClassroomCatalogState.loaded) {
        return;
      }
      _lastStartedDate = _today();
      await _rebuild();
    } catch (error, stackTrace) {
      AppLog.e(_tag, '预热启动失败', error: error, stackTrace: stackTrace);
    } finally {
      _starting = false;
    }
  }

  Future<void> _rebuild() async {
    if (_disposed || _rebuilding) return;
    _rebuilding = true;
    try {
      final runId = ++_runId;
      _resumeTimer?.cancel();
      _resumeTimer = null;
      _paused = false;
      _consecutiveFailures = 0;
      _scheduler.cancelQueued(where: _isWarmupPriority);
      final plan = _planner.build(
        courses: _courses.value,
        catalog: _catalog.catalog.value,
        date: _clock(),
        currentWeek: _currentWeek(),
        resolver: _resolver,
      );
      _plan = plan;
      _pending
        ..clear()
        ..addEntries(
          plan.targets.map((target) => MapEntry(_keyOf(target), target)),
        );
      _completed = 0;
      _failed = 0;
      if (plan.targets.isEmpty) {
        _emit(status: ClassroomWarmupStatus.done, phase: null, force: true);
        return;
      }
      _emit(
        status: ClassroomWarmupStatus.running,
        phase: plan.targets.first.phase,
        force: true,
      );
      for (final target in plan.targets) {
        unawaited(_runTarget(target, runId));
      }
    } finally {
      _rebuilding = false;
    }
  }

  Future<void> _runTarget(ClassroomWarmupTarget target, int runId) async {
    final key = _keyOf(target);
    final entry = await _scheduler.request(
      key,
      priority: _priorityOf(target.phase),
    );
    if (_disposed || runId != _runId || _paused) return;
    _pending.remove(key);
    if (entry != null) {
      _completed++;
      _consecutiveFailures = 0;
    } else {
      _failed++;
      _consecutiveFailures++;
      if (_consecutiveFailures >= _maxConsecutiveFailures) {
        _pause();
        return;
      }
    }
    if (_pending.isEmpty) {
      _emit(status: ClassroomWarmupStatus.done, phase: null, force: true);
      _logSummary();
    } else {
      _emit(
        status: ClassroomWarmupStatus.running,
        phase: _currentPhase(),
        force: false,
      );
    }
  }

  void cancel() {
    if (_disposed) return;
    _runId++;
    _scheduler.cancelQueued(where: _isWarmupPriority);
    _pending.clear();
    _plan = null;
    _lastStartedDate = null;
    _completed = 0;
    _failed = 0;
    _notifyTimer?.cancel();
    _notifyTimer = null;
    _resumeTimer?.cancel();
    _resumeTimer = null;
    _paused = false;
    _consecutiveFailures = 0;
    _pendingSnapshot = null;
    _progress.value = ClassroomWarmupProgress.idle;
  }

  void _pause() {
    _paused = true;
    _scheduler.cancelQueued(where: _isWarmupPriority);
    _emit(
      status: ClassroomWarmupStatus.paused,
      phase: _currentPhase(),
      force: true,
    );
    AppLog.w(_tag, '连续 $_maxConsecutiveFailures 栋失败，暂停预热 $_resumeDelay 后重试');
    _resumeTimer?.cancel();
    _resumeTimer = Timer(_resumeDelay, _resume);
  }

  void _resume() {
    if (_disposed || !_paused) return;
    _paused = false;
    _consecutiveFailures = 0;
    _emit(
      status: ClassroomWarmupStatus.running,
      phase: _currentPhase(),
      force: true,
    );
    for (final target in List<ClassroomWarmupTarget>.of(_pending.values)) {
      unawaited(_runTarget(target, _runId));
    }
  }

  void dispose() {
    if (_disposed) return;
    _disposed = true;
    _dayTimer?.cancel();
    _notifyTimer?.cancel();
    _resumeTimer?.cancel();
    _catalog.removeListener(_onCatalogChanged);
    _courses.removeListener(_onCoursesChanged);
    _scheduleConfig.removeListener(_onCoursesChanged);
    _auth.removeListener(_onAuthChanged);
    _scheduler.cancelQueued(where: _isWarmupPriority);
    _progress.dispose();
  }

  int _currentWeek() {
    final config = _scheduleConfig.value;
    if (config == null) return 0;
    final week = config.getCurrentWeek();
    return week > 0 ? week : 0;
  }

  ClassroomCacheKey _keyOf(ClassroomWarmupTarget target) => ClassroomCacheKey(
    campusNumber: target.building.campusNumber,
    buildingNumber: target.building.teachingBuildingNumber,
    searchDate: _plan?.searchDate ?? _today(),
  );

  static ClassroomFetchPriority _priorityOf(ClassroomWarmupPhase phase) {
    switch (phase) {
      case ClassroomWarmupPhase.courseBuildings:
        return ClassroomFetchPriority.warmupHigh;
      case ClassroomWarmupPhase.courseCampuses:
        return ClassroomFetchPriority.warmupNormal;
      case ClassroomWarmupPhase.remaining:
        return ClassroomFetchPriority.warmupLow;
    }
  }

  static bool _isWarmupPriority(
    ClassroomCacheKey key,
    ClassroomFetchPriority priority,
  ) =>
      priority == ClassroomFetchPriority.warmupHigh ||
      priority == ClassroomFetchPriority.warmupNormal ||
      priority == ClassroomFetchPriority.warmupLow;

  ClassroomWarmupPhase? _currentPhase() {
    final plan = _plan;
    if (plan == null) return null;
    for (final target in plan.targets) {
      if (_pending.containsKey(_keyOf(target))) return target.phase;
    }
    return null;
  }

  void _emit({
    required ClassroomWarmupStatus status,
    required ClassroomWarmupPhase? phase,
    required bool force,
  }) {
    final plan = _plan;
    final snapshot = ClassroomWarmupProgress(
      status: status,
      phase: phase,
      searchDate: plan?.searchDate ?? _today(),
      total: plan?.targets.length ?? 0,
      completed: _completed,
      failed: _failed,
      unresolved: plan?.unresolved ?? 0,
    );
    if (force || _notifyInterval <= Duration.zero) {
      _notifyTimer?.cancel();
      _notifyTimer = null;
      _pendingSnapshot = null;
      _progress.value = snapshot;
      return;
    }
    _pendingSnapshot = snapshot;
    _notifyTimer ??= Timer(_notifyInterval, () {
      _notifyTimer = null;
      final pending = _pendingSnapshot;
      _pendingSnapshot = null;
      if (pending != null && !_disposed) _progress.value = pending;
    });
  }

  void _onCatalogChanged() {
    // 目录刷新不自动重跑；页面再次进入时由幂等入口补齐。
  }

  void _onCoursesChanged() {
    if (_disposed || _starting || _rebuilding) return;
    if (!hasStartedToday) return;
    if (_status != ClassroomWarmupStatus.running &&
        _status != ClassroomWarmupStatus.done) {
      return;
    }
    if (!_isLoggedIn()) return;
    unawaited(_rebuild());
  }

  void _onAuthChanged() {
    if (_disposed) return;
    if (!_isLoggedIn() && _lastStartedDate != null) {
      cancel();
    }
  }

  void _checkDayRollover() {
    if (_disposed) return;
    if (_lastStartedDate != null && _lastStartedDate != _today()) {
      cancel();
    }
  }

  String _today() => ClassroomCacheKey.formatDate(_clock());

  void _logSummary() {
    final plan = _plan;
    final total = plan?.targets.length ?? 0;
    final unresolved = plan?.unresolved ?? 0;
    AppLog.i(
      _tag,
      '当天教室预热完成：total=$total completed=$_completed '
      'failed=$_failed unresolved=$unresolved',
    );
  }
}
