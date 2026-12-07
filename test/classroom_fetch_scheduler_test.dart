import 'dart:async';

import 'package:bugaoshan/scu_backend/core/scu_exceptions.dart';
import 'package:bugaoshan/scu_backend/zhjw/models/classroom_model.dart';
import 'package:bugaoshan/services/classroom/classroom_cache_repository.dart';
import 'package:bugaoshan/services/classroom/classroom_fetch_scheduler.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late _FakeSource source;
  late ClassroomFetchScheduler scheduler;

  setUp(() {
    source = _FakeSource();
    scheduler = ClassroomFetchScheduler(
      source,
      maxConcurrent: 3,
      minDispatchGap: Duration.zero,
      retryBaseDelay: Duration.zero,
    );
  });

  tearDown(() {
    scheduler.dispose();
  });

  test('并发不超过上限，完成后继续派发', () async {
    final keys = [for (var i = 0; i < 6; i++) _key('30$i')];
    final futures = [
      for (final key in keys)
        scheduler.request(key, priority: ClassroomFetchPriority.warmupNormal),
    ];
    await _settle();
    expect(source.requested, hasLength(3));
    expect(source.maxActive, lessThanOrEqualTo(3));

    source.complete(keys[0]);
    await _settle();
    expect(source.requested, hasLength(4));
    expect(scheduler.queuedCount, 2);

    for (final key in keys) {
      source.complete(key);
    }
    final entries = await Future.wait(futures);
    expect(entries.whereType<ClassroomCacheEntry>(), hasLength(6));
  });

  test('搜索任务抢占已排队的预热任务', () async {
    scheduler.dispose();
    scheduler = ClassroomFetchScheduler(
      source,
      maxConcurrent: 1,
      minDispatchGap: Duration.zero,
      retryBaseDelay: Duration.zero,
    );
    final running = _key('301');
    final warmup = _key('302');
    final search = _key('303');
    final first = scheduler.request(
      running,
      priority: ClassroomFetchPriority.warmupLow,
    );
    final second = scheduler.request(
      warmup,
      priority: ClassroomFetchPriority.warmupHigh,
    );
    final third = scheduler.request(
      search,
      priority: ClassroomFetchPriority.search,
    );
    await _settle();
    expect(source.requested, [running]);

    source.complete(running);
    await _settle();
    expect(source.requested, [running, search]);
    source.complete(search);
    await _settle();
    expect(source.requested, [running, search, warmup]);
    source.complete(warmup);
    await Future.wait([first, second, third]);
  });

  test('同 key 已在队列时升级优先级', () async {
    scheduler.dispose();
    scheduler = ClassroomFetchScheduler(
      source,
      maxConcurrent: 1,
      minDispatchGap: Duration.zero,
      retryBaseDelay: Duration.zero,
    );
    final running = _key('301');
    final upgraded = _key('302');
    final other = _key('303');
    final first = scheduler.request(
      running,
      priority: ClassroomFetchPriority.warmupLow,
    );
    final second = scheduler.request(
      upgraded,
      priority: ClassroomFetchPriority.warmupLow,
    );
    final third = scheduler.request(
      other,
      priority: ClassroomFetchPriority.warmupHigh,
    );
    // 同 key 再以更高优先级入队：应排到 other 前面。
    final upgradedAgain = scheduler.request(
      upgraded,
      priority: ClassroomFetchPriority.search,
    );
    await _settle();
    expect(source.requested, [running]);

    source.complete(running);
    await _settle();
    expect(source.requested, [running, upgraded]);
    source.complete(upgraded);
    await _settle();
    expect(source.requested, [running, upgraded, other]);
    source.complete(other);
    await Future.wait([first, second, third, upgradedAgain]);
  });

  test('同 key 单飞，不重复请求', () async {
    final key = _key('301');
    final a = scheduler.request(key, priority: ClassroomFetchPriority.search);
    final b = scheduler.request(
      key,
      priority: ClassroomFetchPriority.warmupHigh,
    );
    await _settle();
    expect(source.requested, [key]);

    source.complete(key);
    final results = await Future.wait([a, b]);
    expect(results[0], same(results[1]));
    expect(source.requested, [key]);
  });

  test('代际提升后旧结果被丢弃且不写缓存', () async {
    final key = _key('301');
    final events = <ClassroomFetchEvent>[];
    scheduler.events.listen(events.add);
    final future = scheduler.request(
      key,
      priority: ClassroomFetchPriority.search,
    );
    await _settle();
    scheduler.bumpGeneration();
    source.complete(key);
    expect(await future, isNull);
    await _settle();
    expect(events.whereType<ClassroomFetchCompleted>(), isEmpty);
  });

  test('瞬态失败按退避重试，最多 maxAttempts 次', () async {
    source.failuresRemaining = 2;
    final key = _key('301');
    final future = scheduler.request(
      key,
      priority: ClassroomFetchPriority.search,
    );
    await _waitFor(() => source.requested.length >= 3);
    expect(source.requested, hasLength(3));
    source.complete(key);
    expect(await future, isNotNull);
  });

  test('认证失败不重试并发出 retryable=false 事件', () async {
    source.failuresRemaining = 1;
    source.failure = const UnauthenticatedException('expired');
    final events = <ClassroomFetchEvent>[];
    scheduler.events.listen(events.add);
    final future = scheduler.request(
      _key('301'),
      priority: ClassroomFetchPriority.search,
    );
    expect(await future, isNull);
    await _settle();
    expect(source.requested, hasLength(1));
    final failed = events.whereType<ClassroomFetchFailed>().single;
    expect(failed.retryable, isFalse);
  });

  test('cancelQueued 只清队列并让请求返回 null', () async {
    scheduler.dispose();
    scheduler = ClassroomFetchScheduler(
      source,
      maxConcurrent: 1,
      minDispatchGap: Duration.zero,
      retryBaseDelay: Duration.zero,
    );
    final running = _key('301');
    final queued = _key('302');
    final first = scheduler.request(
      running,
      priority: ClassroomFetchPriority.search,
    );
    final second = scheduler.request(
      queued,
      priority: ClassroomFetchPriority.warmupHigh,
    );
    await _settle();
    scheduler.cancelQueued();
    expect(await second, isNull);
    expect(source.requested, [running]);
    source.complete(running);
    expect(await first, isNotNull);
  });
}

Future<void> _settle() async {
  await Future<void>.delayed(Duration.zero);
  await Future<void>.delayed(Duration.zero);
}

Future<void> _waitFor(bool Function() condition) async {
  for (var i = 0; i < 20 && !condition(); i++) {
    await Future<void>.delayed(Duration.zero);
  }
}

ClassroomCacheKey _key(String buildingNumber) => ClassroomCacheKey(
  campusNumber: '03',
  buildingNumber: buildingNumber,
  searchDate: '2026-12-07',
);

class _FakeSource implements ClassroomCacheSource {
  final List<ClassroomCacheKey> requested = [];
  final Map<ClassroomCacheKey, Completer<ClassroomCacheEntry>> _pending =
      <ClassroomCacheKey, Completer<ClassroomCacheEntry>>{};
  int active = 0;
  int maxActive = 0;
  int failuresRemaining = 0;
  Object? failure;

  @override
  ClassroomCacheEntry? readMemory(ClassroomCacheKey key) => null;

  @override
  Future<ClassroomCacheEntry> fetchAndStore(
    ClassroomCacheKey key, {
    bool forceRefresh = false,
    bool Function()? shouldStore,
  }) async {
    requested.add(key);
    active++;
    if (active > maxActive) maxActive = active;
    try {
      if (failuresRemaining > 0) {
        failuresRemaining--;
        throw failure ?? StateError('boom');
      }
      final completer = _pending.putIfAbsent(
        key,
        () => Completer<ClassroomCacheEntry>(),
      );
      return await completer.future;
    } finally {
      active--;
    }
  }

  void complete(ClassroomCacheKey key) {
    final completer = _pending.putIfAbsent(
      key,
      () => Completer<ClassroomCacheEntry>(),
    );
    if (!completer.isCompleted) {
      completer.complete(_entry(key));
    }
  }
}

ClassroomCacheEntry _entry(ClassroomCacheKey key) => ClassroomCacheEntry(
  key: key,
  result: ClassroomQueryResult(
    classrooms: const [],
    classroomTime: const [],
    date: key.searchDate,
    jxzc: 15,
  ),
  fetchedAt: DateTime(2026, 12, 7, 8),
  expiresAt: DateTime(2026, 12, 7, 8, 5),
  ownerKey: 'owner',
);
