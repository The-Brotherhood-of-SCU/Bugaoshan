import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:bugaoshan/injection/injector.dart';
import 'package:bugaoshan/l10n/app_localizations.dart';
import 'package:bugaoshan/pages/campus/classroom/classroom_detail_page.dart';
import 'package:bugaoshan/pages/campus/classroom/classroom_page.dart';
import 'package:bugaoshan/scu_backend/zhjw/models/exam_info.dart';
import 'package:bugaoshan/scu_backend/zhjw/models/class_schedule_inquiry_model.dart';
import 'package:bugaoshan/scu_backend/zhjw/models/classroom_model.dart';
import 'package:bugaoshan/providers/app_config_provider.dart';
import 'package:bugaoshan/providers/class_schedule_inquiry_provider.dart';
import 'package:bugaoshan/providers/classroom_provider.dart';
import 'package:bugaoshan/providers/exam_plan_provider.dart';
import 'package:bugaoshan/providers/scu_auth_provider.dart';
import 'package:bugaoshan/scu_backend/zhjw/zhjw_api_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  test('ClassroomProvider caches availability by building and date', () async {
    final api = _FakeZhjwApiService();
    final provider = ClassroomProvider(api);
    final building = ClassroomBuilding(
      campusNumber: 'A',
      teachingBuildingNumber: '1',
      teachingBuildingName: '一教',
    );

    await provider.queryAvailability(
      building: building,
      searchDate: '2026-01-01',
    );
    await provider.queryAvailability(
      building: building,
      searchDate: '2026-01-01',
    );
    await provider.queryAvailability(
      building: building,
      searchDate: '2026-01-02',
    );

    expect(api.availabilityCalls, 2);
    expect(provider.queryState, ClassroomLoadState.loaded);
  });

  test(
    'ClassroomProvider search reuses cached building data and filters locally',
    () async {
      final api = _SearchFakeApi(
        buildingResults: {
          '301': _searchResult('2026-01-01', [
            _room('301', 'A101'),
            _room('301', 'A102'),
          ]),
        },
      );
      final provider = ClassroomProvider(api);
      await provider.ensureIndex();
      await provider.queryAvailability(
        building: _buildings.first,
        searchDate: '2026-01-01',
      );

      await provider.searchClassrooms('一教A101', _campus, '2026-01-01');

      // 搜索命中缓存、本地过滤房号，且不覆盖房间视图的查询结果。
      expect(api.queries, hasLength(1));
      expect(provider.searchState, ClassroomLoadState.loaded);
      expect(
        provider.searchGroups.single.rooms.map((room) => room.classroomName),
        ['A101'],
      );
      expect(provider.queryState, ClassroomLoadState.loaded);
      expect(provider.queryResult!.classrooms, hasLength(2));
    },
  );

  test('ClassroomProvider discovers a pure room token per building', () async {
    final api = _SearchFakeApi(
      discoveryResults: {
        '5-101': _searchResult('2026-01-01', [
          _room('301', '5-101'),
          _room('302', '5-101'),
        ]),
      },
      buildingResults: {
        '301': _searchResult('2026-01-01', [
          _room('301', '5-101'),
          _room('301', '5101'),
        ]),
        '302': _searchResult('2026-01-01', [_room('302', '5-101')]),
      },
    );
    final provider = ClassroomProvider(api);
    await provider.ensureIndex();

    await provider.searchClassrooms('5-101', _campus, '2026-01-01');

    // 纯房号先按 classroomName 发现楼栋，再逐栋按 jxlh 拉取完整数据；
    // 连字符在服务端 token 与本地过滤中都要保留。
    expect(api.queries.first, ('', '5-101'));
    expect(
      api.queries.skip(1).map((query) => query.$1),
      unorderedEquals(['301', '302']),
    );
    expect(provider.searchState, ClassroomLoadState.loaded);
    expect(
      provider.searchGroups
          .expand((group) => group.rooms)
          .map(
            (room) => '${room.teachingBuildingNumber}:${room.classroomName}',
          ),
      unorderedEquals(['301:5-101', '302:5-101']),
    );
  });

  test(
    'ClassroomProvider building-only keyword only queries matched buildings',
    () async {
      final api = _SearchFakeApi(
        buildingResults: {
          '301': _searchResult('2026-01-01', [_room('301', 'A101')]),
          '302': _searchResult('2026-01-01', [_room('302', 'B101')]),
        },
      );
      final provider = ClassroomProvider(api);
      await provider.ensureIndex();

      await provider.searchClassrooms('一教', _campus, '2026-01-01');

      expect(
        api.queries.map((query) => query.$1),
        unorderedEquals(['301', '302']),
      );
      expect(api.queries.any((query) => query.$1.isEmpty), isFalse);
      expect(provider.searchGroups, hasLength(2));
    },
  );

  test(
    'ClassroomProvider isolates and retries a failed building group',
    () async {
      final api = _SearchFakeApi(
        buildingResults: {
          '301': _searchResult('2026-01-01', [_room('301', 'A101')]),
          '302': _searchResult('2026-01-01', [_room('302', 'A101')]),
        },
        failingBuildings: {'302'},
      );
      final provider = ClassroomProvider(api);
      await provider.ensureIndex();

      await provider.searchClassrooms('一教101', _campus, '2026-01-01');

      expect(_group(provider, '301').state, ClassroomLoadState.loaded);
      final failed = _group(provider, '302');
      expect(failed.state, ClassroomLoadState.error);

      api.failingBuildings.clear();
      await provider.retrySearchGroup(failed.building);

      expect(_group(provider, '302').state, ClassroomLoadState.loaded);
    },
  );

  testWidgets('教室查询页：搜索关键词后分组展示并进入详情', (tester) async {
    final api = _SearchFakeApi(
      buildingResults: {
        '301': _searchResult('2026-01-01', [
          _room('301', 'A101'),
          _room('301', 'A102'),
        ]),
      },
    );
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final appConfig = AppConfigProvider(prefs);
    await appConfig.init();
    await getIt.reset();
    getIt.registerSingleton<AppConfigProvider>(appConfig);
    getIt.registerSingleton<ClassroomProvider>(ClassroomProvider(api));
    getIt.registerSingleton<ScuAuthProvider>(_FakeScuAuthProvider());
    addTearDown(getIt.reset);

    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: const ClassroomPage(),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byIcon(Icons.location_city_outlined).first);
    await tester.pumpAndSettle();
    await tester.tap(find.byIcon(Icons.search));
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextField), '一教A101');
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pumpAndSettle();

    expect(find.text('一教A座 (1)'), findsOneWidget);

    await tester.tap(find.text('A101'));
    await tester.pumpAndSettle();
    expect(find.byType(ClassroomDetailPage), findsOneWidget);
  });

  test(
    'ClassroomProvider dispatches a new query when switching buildings',
    () async {
      final api = _ControllableClassroomApi();
      final provider = ClassroomProvider(api);
      final buildingA = _building('A');
      final buildingB = _building('B');

      final firstQuery = provider.queryAvailability(
        building: buildingA,
        searchDate: '2026-01-01',
      );
      final secondQuery = provider.queryAvailability(
        building: buildingB,
        searchDate: '2026-01-01',
      );

      expect(api.requests, hasLength(2));
      expect(provider.queryState, ClassroomLoadState.loading);

      api.requests[1].complete(_classroomResult('B'));
      await secondQuery;
      expect(provider.queryResult!.classrooms.single.classroomName, 'B');
      expect(provider.queryState, ClassroomLoadState.loaded);

      api.requests[0].complete(_classroomResult('A'));
      await firstQuery;
      expect(provider.queryResult!.classrooms.single.classroomName, 'B');
      expect(provider.queryState, ClassroomLoadState.loaded);
    },
  );

  test('ClassroomProvider coalesces same-key availability requests', () async {
    final api = _ControllableClassroomApi();
    final provider = ClassroomProvider(api);
    final building = _building('A');

    final firstQuery = provider.queryAvailability(
      building: building,
      searchDate: '2026-01-01',
    );
    final secondQuery = provider.queryAvailability(
      building: building,
      searchDate: '2026-01-01',
    );

    expect(api.requests, hasLength(1));
    api.requests.single.complete(_classroomResult('A'));
    await Future.wait([firstQuery, secondQuery]);

    expect(provider.queryState, ClassroomLoadState.loaded);
    expect(provider.queryResult!.classrooms.single.classroomName, 'A');
  });

  test('ClassroomProvider refreshes a cached query once', () async {
    final api = _ControllableClassroomApi();
    final provider = ClassroomProvider(api);
    final building = _building('A');

    final initialQuery = provider.queryAvailability(
      building: building,
      searchDate: '2026-01-01',
    );
    api.requests.single.complete(_classroomResult('old'));
    await initialQuery;

    final refresh = provider.queryAvailability(
      building: building,
      searchDate: '2026-01-01',
      forceRefresh: true,
    );
    final duplicateRefresh = provider.queryAvailability(
      building: building,
      searchDate: '2026-01-01',
      forceRefresh: true,
    );

    expect(api.requests, hasLength(2));
    api.requests.last.complete(_classroomResult('new'));
    await Future.wait([refresh, duplicateRefresh]);

    expect(provider.queryResult!.classrooms.single.classroomName, 'new');
  });

  test('ClassScheduleInquiryProvider ignores stale search result', () async {
    final api = _ControllableClassListApi();
    final provider = ClassScheduleInquiryProvider(api);

    final oldSearch = provider.search();
    await Future<void>.delayed(Duration.zero);
    await provider.setSelectedGrade('2025');
    final latestSearch = provider.search();
    await Future<void>.delayed(Duration.zero);

    api.requests[1].complete((classes: [_classInfo('new')], totalCount: 1));
    await latestSearch;
    api.requests[0].complete((classes: [_classInfo('old')], totalCount: 1));
    await oldSearch;

    expect(provider.classes.single.className, 'new');
    expect(provider.classesState, ClassScheduleInquiryLoadState.loaded);
  });

  test(
    'ExamPlanProvider coalesces load and refresh replaces cached value',
    () async {
      final api = _FakeZhjwApiService();
      final provider = ExamPlanProvider(api);

      await Future.wait([provider.ensureLoaded(), provider.ensureLoaded()]);
      expect(api.examCalls, 1);

      await provider.refresh();
      expect(api.examCalls, 2);
      expect(provider.state, ExamPlanLoadState.loaded);
    },
  );
}

ClassInfo _classInfo(String name) => ClassInfo(
  planCode: 'plan',
  classCode: name,
  planName: '培养方案',
  className: name,
  departmentName: '学院',
  subjectName: '专业',
);

ClassroomBuilding _building(String number) => ClassroomBuilding(
  campusNumber: 'campus',
  teachingBuildingNumber: number,
  teachingBuildingName: '$number 教',
);

ClassroomQueryResult _classroomResult(String name) => ClassroomQueryResult(
  classrooms: [
    ClassroomInfo(
      classroomName: name,
      classroomStatusCode: '',
      classroomTypeCode: '',
      campusNumber: 'campus',
      classroomNumber: name,
      teachingBuildingNumber: name,
      placeNum: 0,
      remark: '',
      sfkjy: '',
    ),
  ],
  classroomTime: const [],
  date: '2026-01-01',
  jxzc: 1,
);

class _FakeZhjwApiService implements ZhjwApiService {
  int availabilityCalls = 0;
  int examCalls = 0;
  final queries = <(String, String)>[];

  @override
  Future<({List<ClassroomCampus> campuses, List<ClassroomBuilding> buildings})>
  fetchClassroomIndex() async => (
    campuses: [ClassroomCampus(campusName: '江安', campusNumber: '03')],
    buildings: [
      for (final (n, s) in [('301', '一教A座'), ('302', '一教B座')])
        ClassroomBuilding(
          campusNumber: '03',
          teachingBuildingNumber: n,
          teachingBuildingName: s,
        ),
    ],
  );

  @override
  Future<ClassroomQueryResult> fetchClassroomAvailability({
    required String campusNumber,
    required String buildingNumber,
    String classroomType = '',
    String classroomName = '',
    String seatFrom = '',
    String seatTo = '',
    String searchDate = '',
  }) async {
    availabilityCalls++;
    queries.add((buildingNumber, classroomName));
    return ClassroomQueryResult(
      classrooms: const [],
      classroomTime: const [],
      date: searchDate,
      jxzc: 1,
    );
  }

  @override
  Future<List<ExamInfo>> fetchExamPlan() async {
    examCalls++;
    return const [];
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _ControllableClassListApi implements ZhjwApiService {
  final requests = <Completer<({List<ClassInfo> classes, int totalCount})>>[];

  @override
  Future<({List<ClassInfo> classes, int totalCount})> fetchClassList({
    int pageNum = 1,
    int pageSize = 30,
    String executiveEducationPlanNum = '',
    String yearNum = '',
    String departmentNum = '',
    String subjectNum = '',
    String classNum = '',
  }) {
    final completer = Completer<({List<ClassInfo> classes, int totalCount})>();
    requests.add(completer);
    return completer.future;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _ControllableClassroomApi implements ZhjwApiService {
  final requests = <Completer<ClassroomQueryResult>>[];

  @override
  Future<ClassroomQueryResult> fetchClassroomAvailability({
    required String campusNumber,
    required String buildingNumber,
    String classroomType = '',
    String classroomName = '',
    String seatFrom = '',
    String seatTo = '',
    String searchDate = '',
  }) {
    final completer = Completer<ClassroomQueryResult>();
    requests.add(completer);
    return completer.future;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

final ClassroomCampus _campus = ClassroomCampus(
  campusName: '江安',
  campusNumber: '03',
);

final List<ClassroomBuilding> _buildings = [
  ClassroomBuilding(
    campusNumber: '03',
    teachingBuildingNumber: '301',
    teachingBuildingName: '一教A座',
  ),
  ClassroomBuilding(
    campusNumber: '03',
    teachingBuildingNumber: '302',
    teachingBuildingName: '一教B座',
  ),
];

ClassroomInfo _room(String buildingNumber, String name) => ClassroomInfo(
  classroomName: name,
  classroomStatusCode: '',
  classroomTypeCode: '',
  campusNumber: '03',
  classroomNumber: name,
  teachingBuildingNumber: buildingNumber,
  placeNum: 60,
  remark: '',
  sfkjy: '',
);

ClassroomQueryResult _searchResult(String date, List<ClassroomInfo> rooms) =>
    ClassroomQueryResult(
      classrooms: rooms,
      classroomTime: const [],
      date: date,
      jxzc: 1,
    );

ClassroomQueryResult _emptyResult(String date) => _searchResult(date, const []);

ClassroomSearchGroup _group(ClassroomProvider provider, String number) =>
    provider.searchGroups.firstWhere(
      (group) => group.building.teachingBuildingNumber == number,
    );

class _SearchFakeApi implements ZhjwApiService {
  _SearchFakeApi({
    this.buildingResults = const {},
    this.discoveryResults = const {},
    Set<String>? failingBuildings,
  }) : failingBuildings = failingBuildings ?? <String>{};

  final Map<String, ClassroomQueryResult> buildingResults;
  final Map<String, ClassroomQueryResult> discoveryResults;
  final Set<String> failingBuildings;
  final queries = <(String, String)>[];

  @override
  Future<({List<ClassroomCampus> campuses, List<ClassroomBuilding> buildings})>
  fetchClassroomIndex() async => (campuses: [_campus], buildings: _buildings);

  @override
  Future<ClassroomQueryResult> fetchClassroomAvailability({
    required String campusNumber,
    required String buildingNumber,
    String classroomType = '',
    String classroomName = '',
    String seatFrom = '',
    String seatTo = '',
    String searchDate = '',
  }) async {
    queries.add((buildingNumber, classroomName));
    if (buildingNumber.isEmpty) {
      return discoveryResults[classroomName] ?? _emptyResult(searchDate);
    }
    if (failingBuildings.contains(buildingNumber)) {
      throw Exception('building $buildingNumber failed');
    }
    return buildingResults[buildingNumber] ?? _emptyResult(searchDate);
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeScuAuthProvider extends ChangeNotifier implements ScuAuthProvider {
  @override
  bool get isLoggedIn => true;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
