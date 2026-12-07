import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:bugaoshan/scu_backend/zhjw/models/classroom_model.dart';
import 'package:bugaoshan/services/classroom/classroom_cache_repository.dart';
import 'package:bugaoshan/services/classroom/classroom_catalog_service.dart';
import 'package:bugaoshan/services/classroom/classroom_fetch_scheduler.dart';
import 'package:bugaoshan/services/classroom/classroom_search_models.dart';
import 'package:bugaoshan/services/classroom/classroom_search_service.dart';
import 'package:fake_async/fake_async.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const campusNumber = '03'; // 江安
  const searchDate = '2026-12-07';

  late List<ClassroomCampus> campuses;
  late List<ClassroomBuilding> buildings;
  late List<ClassroomBuilding> campusBuildings;
  late _FakeCache cache;
  late _FakeSource source;
  late ClassroomFetchScheduler scheduler;
  late ClassroomCatalogService catalog;
  late ClassroomSearchService service;
  var now = DateTime(2026, 12, 7, 8);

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
    now = DateTime(2026, 12, 7, 8);
    campusBuildings = <ClassroomBuilding>[
      for (final building in buildings)
        if (building.campusNumber == campusNumber) building,
    ];
    cache = _FakeCache();
    source = _FakeSource();
    scheduler = ClassroomFetchScheduler(
      source,
      maxConcurrent: 3,
      minDispatchGap: Duration.zero,
      retryBaseDelay: Duration.zero,
    );
    catalog = ClassroomCatalogService(
      () async => (campuses: campuses, buildings: buildings),
    );
    await catalog.ensure();
    service = ClassroomSearchService(
      cache: cache,
      scheduler: scheduler,
      catalog: catalog,
      debounce: Duration.zero,
      clock: () => now,
    );
  });

  tearDown(() {
    service.dispose();
    scheduler.dispose();
    catalog.dispose();
  });

  ClassroomCacheKey keyFor(
    String buildingNumber, {
    String campus = campusNumber,
    String date = searchDate,
  }) => ClassroomCacheKey(
    campusNumber: campus,
    buildingNumber: buildingNumber,
    searchDate: date,
  );

  void putCache(ClassroomCacheKey key, {required List<String> rooms}) =>
      cache.put(_entry(key, rooms: rooms));

  bool triggered(ClassroomSearchStatus status) =>
      service.state.value.status == status;

  test('纯房号按楼栋分组，全部命中缓存时零请求', () async {
    final visibleBuildings = campusBuildings
        .where((building) => !building.teachingBuildingName.contains('虚拟'))
        .toList();
    for (final building in visibleBuildings) {
      putCache(
        keyFor(building.teachingBuildingNumber),
        rooms: <String>['A101', 'B201'],
      );
    }

    service.search('A101', campusNumber: campusNumber, searchDate: searchDate);
    await _waitFor(() => triggered(ClassroomSearchStatus.ready));

    expect(
      service.state.value.groups,
      hasLength(visibleBuildings.length),
      reason: '纯房号覆盖当前校区全部可查询楼栋（跳过虚拟楼）',
    );
    expect(
      service.state.value.groups
          .map((group) => group.building.teachingBuildingNumber)
          .toSet(),
      visibleBuildings
          .map((building) => building.teachingBuildingNumber)
          .toSet(),
    );
    expect(
      service.state.value.groups.every(
        (group) =>
            group.status == ClassroomSearchGroupStatus.ready &&
            group.rooms.length == 1 &&
            group.rooms.single.classroomName == 'A101',
      ),
      isTrue,
    );
    expect(source.requests, isEmpty, reason: '全部缓存命中不应发请求');
  });

  test('一教A101 只查目标楼栋 301，缓存命中零请求', () async {
    putCache(keyFor('301'), rooms: <String>['A101']);

    service.search(
      '一教A101',
      campusNumber: campusNumber,
      searchDate: searchDate,
    );
    await _waitFor(() => triggered(ClassroomSearchStatus.ready));

    expect(service.state.value.groups, hasLength(1));
    expect(
      service.state.value.groups.single.building.teachingBuildingNumber,
      '301',
    );
    expect(service.state.value.groups.single.rooms, hasLength(1));
    expect(source.requests, isEmpty);
  });

  test('一教101 多栋命中时全部楼栋分组显示', () async {
    for (final number in <String>['301', '302', '303', '304']) {
      putCache(keyFor(number), rooms: <String>['101']);
    }

    service.search('一教101', campusNumber: campusNumber, searchDate: searchDate);
    await _waitFor(() => triggered(ClassroomSearchStatus.ready));

    expect(
      service.state.value.groups
          .map((group) => group.building.teachingBuildingNumber)
          .toSet(),
      <String>{'301', '302', '303', '304'},
    );
    expect(
      service.state.value.groups.every((group) => group.rooms.isNotEmpty),
      isTrue,
    );
    expect(source.requests, isEmpty);
  });

  test('零命中返回 unsupportedBuilding + 候选且不发请求', () async {
    service.search('二教101', campusNumber: campusNumber, searchDate: searchDate);
    await _waitFor(() => triggered(ClassroomSearchStatus.unsupportedBuilding));

    expect(service.state.value.candidates, isNotEmpty);
    expect(service.state.value.groups, isEmpty);
    expect(source.requests, isEmpty);
    expect(cache.readManyCalls, 0);
  });

  test('<2 字符进入 tooShort 且不发请求', () async {
    service.search('A', campusNumber: campusNumber, searchDate: searchDate);
    await _waitFor(() => triggered(ClassroomSearchStatus.tooShort));

    expect(source.requests, isEmpty);
    expect(cache.readManyCalls, 0);
  });

  test('缺失楼栋先 loading，请求完成后转 ready', () async {
    putCache(keyFor('301'), rooms: <String>['101']);
    source.entries[keyFor('302')] = _entry(
      keyFor('302'),
      rooms: <String>['101'],
    );
    source.entries[keyFor('303')] = _entry(
      keyFor('303'),
      rooms: <String>['101'],
    );
    source.entries[keyFor('304')] = _entry(
      keyFor('304'),
      rooms: <String>['101'],
    );
    final gate = Completer<void>();
    source.gate = gate;

    service.search('一教101', campusNumber: campusNumber, searchDate: searchDate);
    await _waitFor(
      () =>
          triggered(ClassroomSearchStatus.loading) &&
          service.state.value.pendingGroups == 3,
    );

    expect(service.state.value.groups, hasLength(4));
    expect(
      service.state.value.groups
          .where((group) => group.status == ClassroomSearchGroupStatus.loading)
          .length,
      3,
    );
    expect(source.requests.map((key) => key.buildingNumber).toSet(), <String>{
      '302',
      '303',
      '304',
    }, reason: '只应请求缺失的楼栋');

    gate.complete();
    source.gate = null;
    await _waitFor(() => triggered(ClassroomSearchStatus.ready));
    expect(
      service.state.value.groups.every(
        (group) => group.status == ClassroomSearchGroupStatus.ready,
      ),
      isTrue,
    );
  });

  test('部分失败保留成功组，失败组可单独重试', () async {
    putCache(keyFor('301'), rooms: <String>['101']);
    putCache(keyFor('302'), rooms: <String>['101']);
    putCache(keyFor('303'), rooms: <String>['101']);
    source.failKeys.add(keyFor('304'));

    service.search('一教101', campusNumber: campusNumber, searchDate: searchDate);
    await _waitFor(() => triggered(ClassroomSearchStatus.partialFailure));

    expect(service.state.value.groups, hasLength(4));
    final failed = service.state.value.groups
        .where((group) => group.status == ClassroomSearchGroupStatus.error)
        .toList();
    expect(failed, hasLength(1));
    expect(failed.single.building.teachingBuildingNumber, '304');
    expect(failed.single.error, isNotNull);
    expect(
      service.state.value.groups.where(
        (group) => group.status == ClassroomSearchGroupStatus.ready,
      ),
      hasLength(3),
    );

    source.failKeys.clear();
    source.entries[keyFor('304')] = _entry(
      keyFor('304'),
      rooms: <String>['101'],
    );
    service.retryGroup('304');
    await _waitFor(() => triggered(ClassroomSearchStatus.ready));

    expect(service.state.value.groups, hasLength(4));
    expect(
      service.state.value.groups.every(
        (group) =>
            group.status == ClassroomSearchGroupStatus.ready &&
            group.rooms.isNotEmpty,
      ),
      isTrue,
    );
  });

  test('过期缓存先展示 stale，再后台刷新为 ready', () async {
    final staleEntry = _entry(
      keyFor('301'),
      rooms: <String>['A101'],
      fetchedAt: now.subtract(const Duration(minutes: 10)),
      expiresAt: now.subtract(const Duration(minutes: 5)),
    );
    cache.put(staleEntry);
    // 真实仓库的 readMemory 对「过期但未超上限」的条目仍会返回，
    // 调度器不能因此跳过刷新。
    source.memory[keyFor('301')] = staleEntry;
    source.entries[keyFor('301')] = _entry(
      keyFor('301'),
      rooms: <String>['A101', 'B202'],
    );
    final gate = Completer<void>();
    source.gate = gate;

    service.search(
      '一教A101',
      campusNumber: campusNumber,
      searchDate: searchDate,
    );
    await _waitFor(
      () => service.state.value.groups.any(
        (group) => group.status == ClassroomSearchGroupStatus.stale,
      ),
    );

    final staleGroup = service.state.value.groups.single;
    expect(staleGroup.isStale, isTrue);
    expect(staleGroup.rooms, hasLength(1), reason: '先展示旧数据');
    expect(service.state.value.isRefreshing, isTrue);
    expect(source.requests, hasLength(1), reason: '过期必须真正发起刷新请求');

    gate.complete();
    source.gate = null;
    await _waitFor(
      () =>
          triggered(ClassroomSearchStatus.ready) &&
          !service.state.value.isRefreshing,
    );

    final refreshed = service.state.value.groups.single;
    expect(refreshed.status, ClassroomSearchGroupStatus.ready);
    expect(refreshed.isStale, isFalse);
    expect(refreshed.result?.classrooms, hasLength(2));
    expect(refreshed.rooms, hasLength(1), reason: '仍按房间关键词过滤');
  });

  test('旧查询的结果被丢弃（generation）', () async {
    putCache(keyFor('301'), rooms: <String>['A101']);
    putCache(keyFor('302'), rooms: <String>['B101']);
    final gate = Completer<void>();
    cache.readManyGate = gate;

    service.search(
      '一教A101',
      campusNumber: campusNumber,
      searchDate: searchDate,
    );
    await _waitFor(() => cache.readManyCalls == 1, reason: '首个查询应已读缓存');

    // 首个查询还卡在 readMany 时发起新查询。
    service.search(
      '一教B101',
      campusNumber: campusNumber,
      searchDate: searchDate,
    );
    gate.complete();
    cache.readManyGate = null;
    await _waitFor(() => triggered(ClassroomSearchStatus.ready));

    expect(service.state.value.query?.normalized, '一教B101');
    expect(service.state.value.groups, hasLength(1));
    expect(
      service.state.value.groups.single.building.teachingBuildingNumber,
      '302',
      reason: '旧查询的 301 结果不能覆盖新查询',
    );
    expect(
      service.state.value.groups.single.rooms.single.classroomName,
      'B101',
    );
  });

  test('同关键词重复搜索零请求；换日期/校区不串缓存', () async {
    putCache(keyFor('301'), rooms: <String>['A101']);

    service.search(
      '一教A101',
      campusNumber: campusNumber,
      searchDate: searchDate,
    );
    await _waitFor(() => triggered(ClassroomSearchStatus.ready));
    expect(source.requests, isEmpty);

    // 同校区同日期重复搜索：命中缓存，不重复请求（AC-7）。
    service.search(
      '一教A101',
      campusNumber: campusNumber,
      searchDate: searchDate,
    );
    await _waitFor(() => triggered(ClassroomSearchStatus.ready));
    expect(source.requests, isEmpty);

    // 换日期：缓存键含日期，必须重新请求新日期。
    source.entries[keyFor('301', date: '2026-12-08')] = _entry(
      keyFor('301', date: '2026-12-08'),
      rooms: <String>['A101', 'B202'],
    );
    service.search(
      '一教A101',
      campusNumber: campusNumber,
      searchDate: '2026-12-08',
    );
    await _waitFor(
      () =>
          triggered(ClassroomSearchStatus.ready) &&
          service.state.value.scope?.searchDate == '2026-12-08',
    );
    expect(source.requests.map((key) => key.searchDate).toSet(), <String>{
      '2026-12-08',
    });
    expect(
      service.state.value.groups.single.building.teachingBuildingNumber,
      '301',
    );
    expect(service.state.value.groups.single.result?.classrooms, hasLength(2));

    // 换校区：江安 301 的缓存不能被望江复用。
    source.entries[keyFor('101', campus: '01')] = _entry(
      keyFor('101', campus: '01'),
      rooms: <String>['A101'],
    );
    service.search('一教A101', campusNumber: '01', searchDate: searchDate);
    await _waitFor(
      () =>
          triggered(ClassroomSearchStatus.ready) &&
          service.state.value.scope?.campusNumber == '01',
    );
    expect(
      service.state.value.groups.single.building.teachingBuildingNumber,
      '101',
    );
    final campusRequests = source.requests.where(
      (key) => key.searchDate == searchDate,
    );
    expect(campusRequests.map((key) => key.campusNumber).toSet(), <String>{
      '01',
    }, reason: '望江不应命中或请求江安的 301');
    expect(campusRequests.map((key) => key.buildingNumber).toSet(), <String>{
      '101',
    });
  });

  test('目录未加载时保持 loading，且不会回放被取代的旧查询', () async {
    final gate = Completer<void>();
    final lazyCatalog = ClassroomCatalogService(() async {
      await gate.future;
      return (campuses: campuses, buildings: buildings);
    });
    final lazyService = ClassroomSearchService(
      cache: cache,
      scheduler: scheduler,
      catalog: lazyCatalog,
      debounce: Duration.zero,
      clock: () => now,
    );
    addTearDown(() {
      lazyService.dispose();
      lazyCatalog.dispose();
    });
    putCache(keyFor('301'), rooms: <String>['A101']);
    putCache(keyFor('302'), rooms: <String>['B101']);

    lazyService.search(
      '一教A101',
      campusNumber: campusNumber,
      searchDate: searchDate,
    );
    await _waitFor(
      () => lazyService.state.value.status == ClassroomSearchStatus.loading,
      reason: '目录未就绪时应等待而不是判为暂不支持',
    );
    expect(
      lazyService.state.value.status,
      isNot(ClassroomSearchStatus.unsupportedBuilding),
    );

    // 目录仍在加载时换关键词：目录就绪后只应跑最新查询。
    lazyService.search(
      '一教B101',
      campusNumber: campusNumber,
      searchDate: searchDate,
    );
    gate.complete();
    await lazyCatalog.ensure();
    await _waitFor(
      () => lazyService.state.value.status == ClassroomSearchStatus.ready,
      reason: '目录加载完成后应自动重跑最新查询',
    );
    expect(
      lazyService.state.value.query?.normalized,
      '一教B101',
      reason: '不能回放等待目录期间的旧关键词',
    );
    expect(
      lazyService.state.value.groups.single.building.teachingBuildingNumber,
      '302',
    );
  });

  test('400ms 防抖合并连打输入', () {
    cache.put(_entry(keyFor('301'), rooms: <String>['A101']));
    fakeAsync((async) {
      final localService = ClassroomSearchService(
        cache: cache,
        scheduler: scheduler,
        catalog: catalog,
        debounce: const Duration(milliseconds: 400),
        clock: () => now,
      );
      localService.search(
        '一教A',
        campusNumber: campusNumber,
        searchDate: searchDate,
      );
      async.elapse(const Duration(milliseconds: 100));
      localService.search(
        '一教A101',
        campusNumber: campusNumber,
        searchDate: searchDate,
      );
      async.elapse(const Duration(milliseconds: 399));
      expect(cache.readManyCalls, 0);
      async.elapse(const Duration(milliseconds: 1));
      async.flushMicrotasks();
      async.flushMicrotasks();
      expect(cache.readManyCalls, 1);
      expect(localService.state.value.query?.normalized, '一教A101');
      localService.dispose();
    });
  });
}

Future<void> _waitFor(bool Function() condition, {String? reason}) async {
  for (var i = 0; i < 1000; i++) {
    if (condition()) return;
    await Future<void>.delayed(Duration.zero);
  }
  fail('等待超时：${reason ?? 'condition'}');
}

class _FakeCache implements ClassroomSearchCache {
  final Map<ClassroomCacheKey, ClassroomCacheEntry> entries =
      <ClassroomCacheKey, ClassroomCacheEntry>{};
  var readManyCalls = 0;

  /// 用于构造「读缓存尚未返回」的时序，验证旧查询结果被丢弃。
  Completer<void>? readManyGate;

  void put(ClassroomCacheEntry entry) {
    entries[entry.key] = entry;
  }

  @override
  ClassroomCacheEntry? readMemory(ClassroomCacheKey key) => entries[key];

  @override
  Future<Map<ClassroomCacheKey, ClassroomCacheEntry>> readMany(
    Iterable<ClassroomCacheKey> keys,
  ) async {
    readManyCalls++;
    final gate = readManyGate;
    if (gate != null) await gate.future;
    return <ClassroomCacheKey, ClassroomCacheEntry>{
      for (final key in keys)
        if (entries[key] != null) key: entries[key]!,
    };
  }
}

class _FakeSource implements ClassroomCacheSource {
  final List<ClassroomCacheKey> requests = <ClassroomCacheKey>[];
  final Map<ClassroomCacheKey, ClassroomCacheEntry> entries =
      <ClassroomCacheKey, ClassroomCacheEntry>{};

  /// 模拟真实仓库的内存 LRU：过期但未超上限的条目仍会返回。
  final Map<ClassroomCacheKey, ClassroomCacheEntry> memory =
      <ClassroomCacheKey, ClassroomCacheEntry>{};
  final Set<ClassroomCacheKey> failKeys = <ClassroomCacheKey>{};

  /// 用于构造「请求尚未返回」的时序。
  Completer<void>? gate;

  @override
  ClassroomCacheEntry? readMemory(ClassroomCacheKey key) => memory[key];

  @override
  Future<ClassroomCacheEntry> fetchAndStore(
    ClassroomCacheKey key, {
    bool forceRefresh = false,
    bool Function()? shouldStore,
  }) async {
    requests.add(key);
    final gate = this.gate;
    if (gate != null) await gate.future;
    if (failKeys.contains(key)) throw StateError('fail: $key');
    final entry = entries[key];
    if (entry == null) throw StateError('missing: $key');
    return entry;
  }
}

ClassroomCacheEntry _entry(
  ClassroomCacheKey key, {
  required List<String> rooms,
  DateTime? fetchedAt,
  DateTime? expiresAt,
}) {
  final fetched = fetchedAt ?? DateTime(2026, 12, 7, 8);
  return ClassroomCacheEntry(
    key: key,
    result: ClassroomQueryResult(
      classrooms: <ClassroomInfo>[
        for (final room in rooms)
          ClassroomInfo(
            classroomName: room,
            classroomStatusCode: '01',
            classroomTypeCode: '1',
            campusNumber: key.campusNumber,
            classroomNumber: room,
            teachingBuildingNumber: key.buildingNumber,
            placeNum: 60,
            remark: '',
            sfkjy: '0',
          ),
      ],
      classroomTime: const <ClassroomTimeSlot>[],
      date: key.searchDate,
      jxzc: 15,
    ),
    fetchedAt: fetched,
    expiresAt: expiresAt ?? fetched.add(const Duration(minutes: 5)),
    ownerKey: 'owner',
  );
}
