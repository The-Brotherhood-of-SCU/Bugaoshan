import 'dart:async';
import 'dart:math' as math;

import 'package:bugaoshan/scu_backend/core/scu_exceptions.dart';
import 'package:bugaoshan/services/classroom/classroom_cache_repository.dart';
import 'package:bugaoshan/utils/app_log.dart';

/// 抓取优先级：数值越小越先派发。
enum ClassroomFetchPriority {
  search,
  currentBuilding,
  warmupHigh,
  warmupNormal,
  warmupLow,
  staleRefresh,
}

/// 调度事件（搜索/预热按 key 过滤）。
sealed class ClassroomFetchEvent {
  const ClassroomFetchEvent(this.key);

  final ClassroomCacheKey key;
}

final class ClassroomFetchStarted extends ClassroomFetchEvent {
  const ClassroomFetchStarted(super.key);
}

final class ClassroomFetchCompleted extends ClassroomFetchEvent {
  const ClassroomFetchCompleted(super.key, this.entry);

  final ClassroomCacheEntry entry;
}

final class ClassroomFetchFailed extends ClassroomFetchEvent {
  const ClassroomFetchFailed(super.key, this.error, {required this.retryable});

  final Object error;
  final bool retryable;
}

/// 严格优先级、有界并发、同 key 单飞、代际丢弃的抓取调度器。
///
/// 只依赖 [ClassroomCacheSource]，便于单测；UI/搜索/预热不直接碰队列实现。
class ClassroomFetchScheduler {
  ClassroomFetchScheduler(
    this._repository, {
    this.maxConcurrent = 3,
    this.minDispatchGap = const Duration(milliseconds: 150),
    this.maxAttempts = 3,
    this.retryBaseDelay = const Duration(milliseconds: 800),
    DateTime Function()? clock,
    math.Random? random,
  }) : _clock = clock ?? DateTime.now,
       _random = random ?? math.Random();

  static const String _tag = 'ClassroomFetchScheduler';

  final ClassroomCacheSource _repository;
  final int maxConcurrent;
  final Duration minDispatchGap;
  final int maxAttempts;
  final Duration retryBaseDelay;
  final DateTime Function() _clock;
  final math.Random _random;

  final StreamController<ClassroomFetchEvent> _events =
      StreamController<ClassroomFetchEvent>.broadcast();
  final List<_FetchTask> _queue = <_FetchTask>[];
  final Map<ClassroomCacheKey, _FetchTask> _pending =
      <ClassroomCacheKey, _FetchTask>{};
  final Map<ClassroomCacheKey, _FetchTask> _inFlight =
      <ClassroomCacheKey, _FetchTask>{};

  var _sequence = 0;
  var _generation = 0;
  var _active = 0;
  Timer? _gapTimer;
  DateTime? _lastDispatchAt;
  bool _disposed = false;

  Stream<ClassroomFetchEvent> get events => _events.stream;
  int get generation => _generation;
  int get activeCount => _active;
  int get queuedCount => _queue.length;

  Future<ClassroomCacheEntry?> request(
    ClassroomCacheKey key, {
    required ClassroomFetchPriority priority,
    bool forceRefresh = false,
  }) {
    if (_disposed) return Future<ClassroomCacheEntry?>.value();
    if (!forceRefresh) {
      final memory = _repository.readMemory(key);
      if (memory != null && memory.isFresh(_clock())) {
        return Future<ClassroomCacheEntry?>.value(memory);
      }
    }
    final inFlight = _inFlight[key];
    if (inFlight != null) return inFlight.completer.future;
    final pending = _pending[key];
    if (pending != null) {
      pending.upgrade(priority: priority, forceRefresh: forceRefresh);
      return pending.completer.future;
    }
    final task = _FetchTask(
      key: key,
      priority: priority,
      forceRefresh: forceRefresh,
      generation: _generation,
      sequence: _sequence++,
    );
    _pending[key] = task;
    _queue.add(task);
    _pump();
    return task.completer.future;
  }

  void cancelQueued({
    bool Function(ClassroomCacheKey key, ClassroomFetchPriority priority)?
    where,
  }) {
    if (_queue.isEmpty) return;
    final removed = <_FetchTask>[];
    _queue.removeWhere((task) {
      if (where == null || where(task.key, task.priority)) {
        removed.add(task);
        return true;
      }
      return false;
    });
    for (final task in removed) {
      _pending.remove(task.key);
      if (!task.completer.isCompleted) task.completer.complete(null);
    }
  }

  void bumpGeneration() {
    _generation++;
    final queued = List<_FetchTask>.of(_queue);
    _queue.clear();
    _pending.clear();
    for (final task in queued) {
      if (!task.completer.isCompleted) task.completer.complete(null);
    }
    _gapTimer?.cancel();
    _gapTimer = null;
  }

  void dispose() {
    _disposed = true;
    bumpGeneration();
    _events.close();
  }

  void _pump() {
    if (_disposed || _gapTimer != null) return;
    while (_active < maxConcurrent && _queue.isNotEmpty) {
      if (!_respectGap()) return;
      _queue.sort(_compareTasks);
      final task = _queue.removeAt(0);
      _pending.remove(task.key);
      if (task.generation != _generation) {
        if (!task.completer.isCompleted) task.completer.complete(null);
        continue;
      }
      _active++;
      _inFlight[task.key] = task;
      _lastDispatchAt = _clock();
      _events.add(ClassroomFetchStarted(task.key));
      unawaited(_run(task));
    }
  }

  bool _respectGap() {
    final last = _lastDispatchAt;
    if (last == null || minDispatchGap <= Duration.zero) return true;
    final elapsed = _clock().difference(last);
    if (elapsed >= minDispatchGap) return true;
    _gapTimer = Timer(minDispatchGap - elapsed, () {
      _gapTimer = null;
      _pump();
    });
    return false;
  }

  static int _compareTasks(_FetchTask a, _FetchTask b) {
    final byPriority = a.priority.index.compareTo(b.priority.index);
    if (byPriority != 0) return byPriority;
    return a.sequence.compareTo(b.sequence);
  }

  Future<void> _run(_FetchTask task) async {
    ClassroomCacheEntry? entry;
    try {
      var attempt = 0;
      while (attempt < maxAttempts) {
        try {
          entry = await _repository.fetchAndStore(
            task.key,
            forceRefresh: task.forceRefresh || attempt > 0,
            shouldStore: () => task.generation == _generation && !_disposed,
          );
          break;
        } catch (error, stackTrace) {
          final retryable = _isRetryable(error);
          final canRetry = retryable && attempt < maxAttempts - 1;
          if (!canRetry) {
            final keyText = task.key.toString();
            AppLog.e(
              _tag,
              '抓取教室失败：$keyText',
              error: error,
              stackTrace: stackTrace,
            );
            if (task.generation == _generation) {
              _events.add(
                ClassroomFetchFailed(task.key, error, retryable: retryable),
              );
            }
            break;
          }
          attempt++;
          final keyText = task.key.toString();
          AppLog.w(
            _tag,
            '抓取教室失败，第 $attempt 次重试：$keyText',
            error: error,
            stackTrace: stackTrace,
          );
          await Future<void>.delayed(_retryDelay(attempt));
          if (task.generation != _generation) break;
        }
      }
    } finally {
      _active--;
      _inFlight.remove(task.key);
      final current = task.generation == _generation;
      if (current && entry != null) {
        _events.add(ClassroomFetchCompleted(task.key, entry));
      }
      if (!task.completer.isCompleted) {
        task.completer.complete(current ? entry : null);
      }
      _pump();
    }
  }

  Duration _retryDelay(int attempt) {
    final base = retryBaseDelay.inMilliseconds * attempt;
    if (base <= 0) return Duration.zero;
    // ±20% 抖动，避免批量任务在同一个退避点形成尖峰。
    final jitter = (base * 0.2 * (_random.nextDouble() * 2 - 1)).round();
    return Duration(milliseconds: math.max(0, base + jitter));
  }

  static bool _isRetryable(Object error) {
    if (error is UnauthenticatedException) return false;
    if (error is FormatException) return false;
    if (error is RateLimitedException) return false;
    if (error is ServiceException) {
      final message = error.message;
      if (message.contains('响应解析失败') ||
          message.contains('无法解析') ||
          message.contains('不存在') ||
          message.contains('请勿频繁')) {
        return false;
      }
    }
    return true;
  }
}

class _FetchTask {
  _FetchTask({
    required this.key,
    required this.priority,
    required this.forceRefresh,
    required this.generation,
    required this.sequence,
  });

  final ClassroomCacheKey key;
  ClassroomFetchPriority priority;
  bool forceRefresh;
  final int generation;
  final int sequence;
  final Completer<ClassroomCacheEntry?> completer =
      Completer<ClassroomCacheEntry?>();

  void upgrade({
    required ClassroomFetchPriority priority,
    required bool forceRefresh,
  }) {
    if (priority.index < this.priority.index) {
      this.priority = priority;
    }
    if (forceRefresh) this.forceRefresh = true;
  }
}
