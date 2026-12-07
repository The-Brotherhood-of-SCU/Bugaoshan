import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:bugaoshan/models/course.dart';
import 'package:bugaoshan/scu_backend/zhjw/models/classroom_model.dart';
import 'package:bugaoshan/services/classroom/classroom_cache_repository.dart';
import 'package:bugaoshan/services/classroom/classroom_catalog_service.dart';
import 'package:bugaoshan/services/classroom/classroom_fetch_scheduler.dart';
import 'package:bugaoshan/services/classroom/classroom_warmup_controller.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late List<ClassroomCampus> campuses;
  late List<ClassroomBuilding> buildings;
  late DateTime now;
  late ValueNotifier<List<Course>> courses;
  late ValueNotifier<ScheduleConfig?> scheduleConfig;
  late _FakeAuth auth;
  late bool loggedIn;
  late ClassroomFetchScheduler lastScheduler;

  setUpAll(() {
    final raw = jsonDecode(
      File('test/data/classroom_index_sample.json').readAsStringSync(),
    ) as Map<String, dynamic>;
    campuses = <ClassroomCampus>[
      for (final item in raw['campuses'] as List)
        ClassroomCampus.fromJson(item as Map<String, dynamic>),
    ];
    buildings = <ClassroomBuilding>[
      for (final item in raw['buildings'] as List)
        ClassroomBuilding.fromJson(item as Map<String, dynamic>),
    ];
  });

  setUp(() {
    now = DateTime(2026, 12, 7, 8);
    loggedIn = true;
    auth = _FakeAuth();
    courses = ValueNotifier<List<Course>>(<Course>[]);
    scheduleConfig = ValueNotifier<ScheduleConfig?>(
      ScheduleConfig(semesterStartDate: DateTime(2026, 8, 31)),
    );
  });

  tearDown(() {
    courses.dispose();
    scheduleConfig.dispose();
    auth.dispose();
  });

  ClassroomWarmupController controllerFor(ClassroomCacheSource source) {
    final catalog = ClassroomCatalogService(
      () async => (campuses: campuses, buildings: buildings),
    );
    final scheduler = ClassroomFetchScheduler(
      source,
      maxConcurrent: 3,
      minDispatchGap: Duration.zero,
      retryBaseDelay: Duration.zero,
    );
    lastScheduler = scheduler;
    return ClassroomWarmupController(
      catalog: catalog,
      courses: courses,
      scheduleConfig: scheduleConfig,
      auth: auth,
      isLoggedIn: () => loggedIn,
      scheduler: scheduler,
      clock: () => now,
      notifyInterval: Duration.zero,
      dayCheckInterval: const Duration(hours: 1),
    );
  }

  Course course({required String name, required String location}) => Course(
    name: name,
    teacher: '老师',
    location: location,
    campus: '江安',
    startWeek: 1,
    endWeek: 16,
    dayOfWeek: now.weekday,
    startSection: 1,
    endSection: 2,
    colorValue: 0xff000000,
  );

  test('页面首次触发一次；同日重复调用 no-op', () async {
    final source = _ImmediateSource();
    final controller = controllerFor(source);
    addTearDown(controller.dispose);
    courses.value = <Course>[course(name: '高数', location: '一教A座 A412')];

    controller.startForToday();
    await _waitFor(
      () => controller.progress.value.status == ClassroomWarmupStatus.done,
    );
    expect(controller.hasStartedToday, isTrue);
    expect(controller.progress.value.total, 110);
    final firstCount = source.keys.length;
    expect(firstCount, 110);

    controller.startForToday();
    await _waitFor(
      () => controller.progress.value.status == ClassroomWarmupStatus.done,
    );
    expect(source.keys.length, firstCount);
  });

  test('登出取消并清空进度', () async {
    final source = _BlockingSource();
    final controller = controllerFor(source);
    addTearDown(controller.dispose);
    courses.value = <Course>[course(name: '高数', location: '一教A座 A412')];

    controller.startForToday();
    await _waitFor(() => source.keys.isNotEmpty);
    loggedIn = false;
    auth.notifyListeners();
    expect(controller.progress.value.status, ClassroomWarmupStatus.idle);
    expect(controller.hasStartedToday, isFalse);
    expect(lastScheduler.queuedCount, 0);
    source.completeAll();
  });

  test('连续失败触发熔断并停止派发', () async {
    final source = _FailingSource();
    final controller = controllerFor(source);
    addTearDown(controller.dispose);
    courses.value = <Course>[course(name: '高数', location: '一教A座 A412')];

    controller.startForToday();
    await _waitFor(
      () => controller.progress.value.status == ClassroomWarmupStatus.paused,
    );
    expect(controller.progress.value.status, ClassroomWarmupStatus.paused);
    expect(lastScheduler.queuedCount, 0);
    expect(controller.progress.value.failed, greaterThanOrEqualTo(3));
  });

  test('跨天后可以再次触发', () async {
    final source = _ImmediateSource();
    final controller = controllerFor(source);
    addTearDown(controller.dispose);
    courses.value = <Course>[course(name: '高数', location: '一教A座 A412')];

    controller.startForToday();
    await _waitFor(
      () => controller.progress.value.status == ClassroomWarmupStatus.done,
    );
    final firstCount = source.keys.length;

    now = DateTime(2026, 12, 8, 8);
    controller.startForToday();
    await _waitFor(() => source.keys.length > firstCount);
    expect(controller.hasStartedToday, isTrue);
  });

  test('课表变化后重建计划并补新楼栋', () async {
    final source = _ImmediateSource();
    final controller = controllerFor(source);
    addTearDown(controller.dispose);
    courses.value = <Course>[course(name: '高数', location: '一教A座 A412')];
    controller.startForToday();
    await _waitFor(
      () => controller.progress.value.status == ClassroomWarmupStatus.done,
    );

    courses.value = <Course>[course(name: '英语', location: '综合楼C座 C504')];
    await _waitFor(() => source.keys.any((key) => key.buildingNumber == '306'));
    expect(source.keys.any((key) => key.buildingNumber == '306'), isTrue);
  });
}

Future<void> _waitFor(bool Function() condition) async {
  for (var i = 0; i < 200 && !condition(); i++) {
    await Future<void>.delayed(Duration.zero);
  }
}

class _FakeAuth extends ChangeNotifier {}

class _ImmediateSource implements ClassroomCacheSource {
  final List<ClassroomCacheKey> keys = <ClassroomCacheKey>[];

  @override
  ClassroomCacheEntry? readMemory(ClassroomCacheKey key) => null;

  @override
  Future<ClassroomCacheEntry> fetchAndStore(
    ClassroomCacheKey key, {
    bool forceRefresh = false,
    bool Function()? shouldStore,
  }) async {
    keys.add(key);
    return _entry(key);
  }
}

class _FailingSource implements ClassroomCacheSource {
  @override
  ClassroomCacheEntry? readMemory(ClassroomCacheKey key) => null;

  @override
  Future<ClassroomCacheEntry> fetchAndStore(
    ClassroomCacheKey key, {
    bool forceRefresh = false,
    bool Function()? shouldStore,
  }) async {
    throw StateError('boom');
  }
}

class _BlockingSource implements ClassroomCacheSource {
  final List<ClassroomCacheKey> keys = <ClassroomCacheKey>[];
  final List<Completer<ClassroomCacheEntry>> _pending =
      <Completer<ClassroomCacheEntry>>[];

  @override
  ClassroomCacheEntry? readMemory(ClassroomCacheKey key) => null;

  @override
  Future<ClassroomCacheEntry> fetchAndStore(
    ClassroomCacheKey key, {
    bool forceRefresh = false,
    bool Function()? shouldStore,
  }) {
    keys.add(key);
    final completer = Completer<ClassroomCacheEntry>();
    _pending.add(completer);
    return completer.future;
  }

  void completeAll() {
    for (final completer in _pending) {
      if (!completer.isCompleted) {
        completer.complete(
          _entry(
            const ClassroomCacheKey(
              campusNumber: '03',
              buildingNumber: '301',
              searchDate: '2026-12-07',
            ),
          ),
        );
      }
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
