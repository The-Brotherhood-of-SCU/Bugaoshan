import 'dart:convert';
import 'dart:io';

import 'package:bugaoshan/models/course.dart';
import 'package:bugaoshan/providers/classroom_provider.dart';
import 'package:bugaoshan/scu_backend/zhjw/models/classroom_model.dart';
import 'package:bugaoshan/services/classroom/classroom_cache_repository.dart';
import 'package:bugaoshan/services/classroom/classroom_catalog_service.dart';
import 'package:bugaoshan/services/classroom/classroom_fetch_scheduler.dart';
import 'package:bugaoshan/services/classroom/classroom_search_models.dart';
import 'package:bugaoshan/services/classroom/classroom_search_service.dart';
import 'package:bugaoshan/services/classroom/classroom_warmup_controller.dart';
import 'package:bugaoshan/services/database_service.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  sqfliteFfiInit();
  databaseFactory = databaseFactoryFfi;

  late Database db;
  late DatabaseService dbService;
  late List<ClassroomCampus> campuses;
  late List<ClassroomBuilding> buildings;
  late _Source source;
  late ClassroomCacheRepository cache;
  late ClassroomCatalogService catalog;
  late ClassroomFetchScheduler scheduler;
  late ClassroomSearchService search;
  late ClassroomWarmupController warmup;
  late ClassroomProvider provider;
  late ValueNotifier<List<Course>> courses;
  late ValueNotifier<ScheduleConfig?> config;
  late _FakeAuth auth;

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

  setUp(() async {
    db = await openDatabase(inMemoryDatabasePath, version: 1);
    dbService = DatabaseService.forTesting(db);
    await dbService.ensureClassroomCacheTableForTesting();
    cache = ClassroomCacheRepository(
      dbService,
      fetch: ({
        required campusNumber,
        required buildingNumber,
        required searchDate,
      }) async => _payload(searchDate),
      ownerKey: () => 'owner',
    );
    source = _Source(cache);
    catalog = ClassroomCatalogService(
      () async => (campuses: campuses, buildings: buildings),
    );
    scheduler = ClassroomFetchScheduler(
      source,
      maxConcurrent: 3,
      minDispatchGap: Duration.zero,
      retryBaseDelay: Duration.zero,
    );
    search = ClassroomSearchService(
      cache: cache,
      scheduler: scheduler,
      catalog: catalog,
      debounce: Duration.zero,
      clock: () => DateTime(2026, 12, 7, 8),
    );
    courses = ValueNotifier<List<Course>>(<Course>[]);
    config = ValueNotifier<ScheduleConfig?>(
      ScheduleConfig(semesterStartDate: DateTime(2026, 8, 31)),
    );
    auth = _FakeAuth();
    warmup = ClassroomWarmupController(
      catalog: catalog,
      courses: courses,
      scheduleConfig: config,
      auth: auth,
      isLoggedIn: () => true,
      scheduler: scheduler,
      notifyInterval: Duration.zero,
      dayCheckInterval: const Duration(hours: 1),
    );
    provider = ClassroomProvider(
      catalog: catalog,
      cache: cache,
      scheduler: scheduler,
      search: search,
      warmup: warmup,
    );
  });

  tearDown(() async {
    await Future<void>.delayed(const Duration(milliseconds: 50));
    provider.dispose();
    search.dispose();
    warmup.dispose();
    scheduler.dispose();
    catalog.dispose();
    cache.dispose();
    courses.dispose();
    config.dispose();
    auth.dispose();
    await db.close();
  });

  ClassroomBuilding building(String number) =>
      buildings.firstWhere((item) => item.teachingBuildingNumber == number);

  test('缓存命中时 queryAvailability 不发网络请求', () async {
    final key = ClassroomCacheKey(
      campusNumber: '03',
      buildingNumber: '301',
      searchDate: '2026-12-07',
    );
    await cache.fetchAndStore(key);
    final before = source.requests.length;

    await provider.queryAvailability(
      building: building('301'),
      searchDate: '2026-12-07',
    );
    expect(source.requests.length, before);
    expect(provider.queryState, ClassroomLoadState.loaded);
    expect(provider.queryResult?.classrooms.single.classroomName, 'A101');
    expect(provider.queryIsStale, isFalse);
  });

  test('无缓存时通过调度器请求并回填房间', () async {
    await provider.queryAvailability(
      building: building('301'),
      searchDate: '2026-12-07',
    );
    expect(source.requests, hasLength(1));
    expect(provider.queryResult, isNotNull);
    expect(provider.queryResult?.classrooms, hasLength(1));
  });

  test('同一楼栋同一天缓存命中只请求一次，换日期重新请求', () async {
    await provider.queryAvailability(
      building: building('301'),
      searchDate: '2026-12-07',
    );
    await provider.queryAvailability(
      building: building('301'),
      searchDate: '2026-12-07',
    );
    expect(source.requests, hasLength(1));

    await provider.queryAvailability(
      building: building('301'),
      searchDate: '2026-12-08',
    );
    expect(source.requests, hasLength(2));
  });

  test('切换楼栋分别发起请求', () async {
    await provider.queryAvailability(
      building: building('301'),
      searchDate: '2026-12-07',
    );
    await provider.queryAvailability(
      building: building('302'),
      searchDate: '2026-12-07',
    );
    expect(source.requests, hasLength(2));
  });

  test('搜索不改变当前楼栋查询', () async {
    await provider.queryAvailability(
      building: building('301'),
      searchDate: '2026-12-07',
    );
    final result = provider.queryResult;
    provider.updateSearch(
      rawQuery: '综C101',
      campusNumber: '03',
      searchDate: '2026-12-07',
    );
    await Future<void>.delayed(const Duration(milliseconds: 50));
    expect(provider.queryResult, same(result));
  });

  test('clear 清空目录、当前查询与搜索状态', () async {
    await provider.loadIndex();
    await provider.queryAvailability(
      building: building('301'),
      searchDate: '2026-12-07',
    );
    provider.updateSearch(
      rawQuery: 'A101',
      campusNumber: '03',
      searchDate: '2026-12-07',
    );
    provider.clear();
    await Future<void>.delayed(Duration.zero);
    expect(provider.indexState, ClassroomLoadState.idle);
    expect(provider.queryResult, isNull);
    expect(provider.searchState.value.status, ClassroomSearchStatus.idle);
  });
}

class _FakeAuth extends ChangeNotifier {}

class _Source implements ClassroomCacheSource {
  _Source(this.cache);

  final ClassroomCacheRepository cache;
  final List<ClassroomCacheKey> requests = <ClassroomCacheKey>[];

  @override
  ClassroomCacheEntry? readMemory(ClassroomCacheKey key) =>
      cache.readMemory(key);

  @override
  Future<ClassroomCacheEntry> fetchAndStore(
    ClassroomCacheKey key, {
    bool forceRefresh = false,
    bool Function()? shouldStore,
  }) {
    requests.add(key);
    return cache.fetchAndStore(
      key,
      forceRefresh: forceRefresh,
      shouldStore: shouldStore,
    );
  }
}

Map<String, dynamic> _payload(String searchDate) => <String, dynamic>{
  'classrooms': <Map<String, dynamic>>[
    <String, dynamic>{
      'id': <String, dynamic>{
        'campusNumber': '03',
        'classroomNumber': 'A101',
        'teachingBuildingNumber': '301',
      },
      'classroomName': 'A101',
      'classroomStatusCode': '01',
      'classroomTypeCode': '1',
      'placeNum': '80',
      'remark': '',
      'sfkjy': '0',
    },
  ],
  'classroomTime': <Map<String, dynamic>>[],
  'date': searchDate,
  'jxzc': 15,
};
