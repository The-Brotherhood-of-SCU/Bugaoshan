import 'package:bugaoshan/injection/injector.dart';
import 'package:bugaoshan/l10n/app_localizations.dart';
import 'package:bugaoshan/pages/campus/classroom/classroom_detail_page.dart';
import 'package:bugaoshan/pages/campus/classroom/classroom_page.dart';
import 'package:bugaoshan/providers/classroom_provider.dart';
import 'package:bugaoshan/providers/scu_auth_provider.dart';
import 'package:bugaoshan/scu_backend/zhjw/models/classroom_model.dart';
import 'package:bugaoshan/services/classroom/classroom_search_models.dart';
import 'package:bugaoshan/services/classroom/classroom_warmup_controller.dart';
import 'package:bugaoshan/services/classroom/classroom_warmup_planner.dart';
import 'package:bugaoshan/utils/load_error_type.dart';
import 'package:bugaoshan/widgets/common/styled_card.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

// ── 测试假对象 ─────────────────────────────────────────────────────
//
// 页面只通过 getIt 读 ClassroomProvider / ScuAuthProvider，因此这里用最小
// 假实现注册（不构造真实的目录/缓存/调度服务）；未被子类实现的方法由
// noSuchMethod 兜底，被页面调用到的入口全部显式记录，便于断言。

class FakeClassroomProvider extends ChangeNotifier
    implements ClassroomProvider {
  final ValueNotifier<ClassroomSearchState> _searchState =
      ValueNotifier<ClassroomSearchState>(ClassroomSearchState.idle);
  final ValueNotifier<ClassroomWarmupProgress> _warmupProgress =
      ValueNotifier<ClassroomWarmupProgress>(ClassroomWarmupProgress.idle);

  final List<ClassroomCampus> campusList = <ClassroomCampus>[
    ClassroomCampus(campusName: '江安校区', campusNumber: '1'),
  ];
  final List<ClassroomBuilding> buildingList = <ClassroomBuilding>[
    ClassroomBuilding(
      campusNumber: '1',
      teachingBuildingNumber: '301',
      teachingBuildingName: '一教A座',
    ),
    ClassroomBuilding(
      campusNumber: '1',
      teachingBuildingNumber: '302',
      teachingBuildingName: '一教B座',
    ),
  ];

  final List<String> updateSearchCalls = <String>[];
  int ensureIndexCalls = 0;
  int warmupCalls = 0;
  int clearSearchCalls = 0;
  int refreshSearchCalls = 0;
  String? retriedBuilding;

  void emitSearch(ClassroomSearchState state) => _searchState.value = state;

  void emitWarmup(ClassroomWarmupProgress progress) =>
      _warmupProgress.value = progress;

  @override
  ValueListenable<ClassroomSearchState> get searchState => _searchState;

  @override
  ValueListenable<ClassroomWarmupProgress> get warmupProgress =>
      _warmupProgress;

  @override
  ClassroomLoadState get indexState => ClassroomLoadState.loaded;

  @override
  LoadErrorType? get indexError => null;

  @override
  List<ClassroomCampus> get campuses => campusList;

  @override
  List<ClassroomBuilding> get buildings => buildingList;

  @override
  List<ClassroomBuilding> buildingsForCampus(String campusNumber) =>
      buildingList
          .where((building) => building.campusNumber == campusNumber)
          .toList();

  @override
  Future<void> ensureIndex() async {
    ensureIndexCalls++;
  }

  @override
  void ensureWarmupForToday() {
    warmupCalls++;
  }

  @override
  void updateSearch({
    required String rawQuery,
    required String campusNumber,
    required String searchDate,
  }) {
    updateSearchCalls.add(rawQuery);
  }

  @override
  void clearSearch() {
    clearSearchCalls++;
  }

  @override
  void retrySearchGroup(String buildingNumber) {
    retriedBuilding = buildingNumber;
  }

  @override
  void refreshSearch() {
    refreshSearchCalls++;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class FakeScuAuthProvider extends ChangeNotifier implements ScuAuthProvider {
  @override
  bool get isLoggedIn => true;

  @override
  bool get isAutoLoggingIn => false;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

ClassroomInfo _room(String name, String buildingNumber) => ClassroomInfo(
  classroomName: name,
  classroomStatusCode: '0',
  classroomTypeCode: '0',
  campusNumber: '1',
  classroomNumber: name,
  teachingBuildingNumber: buildingNumber,
  placeNum: 120,
  remark: '',
  sfkjy: '',
);

ClassroomQueryResult _result(List<ClassroomInfo> rooms) => ClassroomQueryResult(
  classrooms: rooms,
  classroomTime: const <ClassroomTimeSlot>[],
  date: '2026-12-07',
  jxzc: 12,
);

ClassroomSearchGroup _groupFor(
  ClassroomBuilding building,
  List<ClassroomInfo> rooms, {
  ClassroomSearchGroupStatus status = ClassroomSearchGroupStatus.ready,
  bool isStale = false,
  LoadErrorType? error,
}) => ClassroomSearchGroup(
  building: building,
  result: status == ClassroomSearchGroupStatus.error ? null : _result(rooms),
  rooms: rooms,
  status: status,
  isStale: isStale,
  error: error,
);

ClassroomSearchState _state({
  required ClassroomSearchStatus status,
  List<ClassroomSearchGroup> groups = const <ClassroomSearchGroup>[],
  List<ClassroomBuilding> candidates = const <ClassroomBuilding>[],
  bool isRefreshing = false,
  LoadErrorType? error,
}) => ClassroomSearchState(
  query: null,
  scope: const ClassroomSearchScope(
    campusNumber: '1',
    searchDate: '2026-12-07',
  ),
  status: status,
  groups: groups,
  candidates: candidates,
  pendingGroups: 0,
  isRefreshing: isRefreshing,
  error: error,
);

void main() {
  setUp(() async {
    await getIt.reset();
    SharedPreferences.setMockInitialValues(<String, Object>{});
  });

  tearDown(() async {
    await getIt.reset();
  });

  Future<FakeClassroomProvider> pumpPage(WidgetTester tester) async {
    final provider = FakeClassroomProvider();
    getIt.registerSingleton<ClassroomProvider>(provider);
    getIt.registerSingleton<ScuAuthProvider>(FakeScuAuthProvider());
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: const ClassroomPage(),
      ),
    );
    // post-frame 回调（ensureIndex / ensureWarmupForToday）
    await tester.pump();
    return provider;
  }

  Future<void> enterBuildingView(WidgetTester tester) async {
    await tester.tap(find.byIcon(Icons.location_city_outlined).first);
    await tester.pumpAndSettle();
  }

  Future<void> openSearch(WidgetTester tester) async {
    await tester.tap(find.byIcon(Icons.search).last);
    await tester.pumpAndSettle();
  }

  Future<void> searchFor(WidgetTester tester, String text) async {
    if (find.byType(TextField).evaluate().isEmpty) {
      await openSearch(tester);
    }
    await tester.enterText(find.byType(TextField), text);
    await tester.pump();
  }

  /// 页面带着 1 分钟周期 Timer 与 auth listener，测试结束前必须卸载，
  /// 否则会遗留 pending timer / 在 getIt.reset 后回调已注销的实例。
  Future<void> unmountPage(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
  }

  AppLocalizations l10nOf(WidgetTester tester) =>
      AppLocalizations.of(tester.element(find.byType(ClassroomPage)))!;

  testWidgets('输入关键词后按楼栋分组展示多栋命中结果', (tester) async {
    final provider = await pumpPage(tester);
    await enterBuildingView(tester);
    expect(find.byIcon(Icons.search), findsOneWidget);

    await searchFor(tester, '一教101');
    expect(provider.updateSearchCalls, contains('一教101'));

    provider.emitSearch(
      _state(
        status: ClassroomSearchStatus.ready,
        groups: <ClassroomSearchGroup>[
          _groupFor(provider.buildingList[0], <ClassroomInfo>[
            _room('A101', '301'),
          ]),
          _groupFor(provider.buildingList[1], <ClassroomInfo>[
            _room('B101', '302'),
          ]),
        ],
      ),
    );
    await tester.pump();

    // 多栋命中：A/B 两座都展示，不折叠。
    expect(find.text('一教A座'), findsOneWidget);
    expect(find.text('一教B座'), findsOneWidget);
    expect(find.text('A101'), findsOneWidget);
    expect(find.text('B101'), findsOneWidget);

    await unmountPage(tester);
  });

  testWidgets('关键词有效字符不足 2 个时提示且不展示旧结果', (tester) async {
    await pumpPage(tester);
    await enterBuildingView(tester);
    final l10n = l10nOf(tester);

    await searchFor(tester, '一');

    expect(find.text(l10n.classroomSearchTooShort), findsOneWidget);

    await unmountPage(tester);
  });

  testWidgets('无匹配结果时展示未找到匹配教室', (tester) async {
    final provider = await pumpPage(tester);
    await enterBuildingView(tester);
    final l10n = l10nOf(tester);

    await searchFor(tester, '二教999');
    provider.emitSearch(_state(status: ClassroomSearchStatus.empty));
    await tester.pump();

    expect(find.text(l10n.classroomSearchEmpty), findsOneWidget);

    await unmountPage(tester);
  });

  testWidgets('部分失败时失败组可单独重试', (tester) async {
    final provider = await pumpPage(tester);
    await enterBuildingView(tester);
    final l10n = l10nOf(tester);

    await searchFor(tester, '一教101');
    provider.emitSearch(
      _state(
        status: ClassroomSearchStatus.partialFailure,
        groups: <ClassroomSearchGroup>[
          _groupFor(provider.buildingList[0], <ClassroomInfo>[
            _room('A101', '301'),
          ]),
          _groupFor(
            provider.buildingList[1],
            const <ClassroomInfo>[],
            status: ClassroomSearchGroupStatus.error,
            error: LoadErrorType.loadFailed,
          ),
        ],
      ),
    );
    await tester.pump();

    expect(find.text('A101'), findsOneWidget);
    expect(find.text(l10n.classroomSearchGroupFailed), findsOneWidget);

    await tester.tap(find.text(l10n.classroomSearchGroupFailed));
    await tester.pump();

    expect(provider.retriedBuilding, '302');

    await unmountPage(tester);
  });

  testWidgets('点房间进入详情页并带上该组结果参数', (tester) async {
    final provider = await pumpPage(tester);
    await enterBuildingView(tester);

    await searchFor(tester, 'A101');
    provider.emitSearch(
      _state(
        status: ClassroomSearchStatus.ready,
        groups: <ClassroomSearchGroup>[
          _groupFor(provider.buildingList[0], <ClassroomInfo>[
            _room('A101', '301'),
          ]),
        ],
      ),
    );
    await tester.pump();

    // 输入框里也有 'A101'，这里按房间卡片定位。
    await tester.tap(find.widgetWithText(StyledCard, 'A101').last);
    await tester.pumpAndSettle();

    final detail = tester.widget<ClassroomDetailPage>(
      find.byType(ClassroomDetailPage),
    );
    expect(detail.campus.campusNumber, '1');
    expect(detail.building.teachingBuildingNumber, '301');
    expect(detail.room.classroomName, 'A101');
    expect(detail.queryDate, '2026-12-07');
    expect(detail.teachingWeek, 12);

    await unmountPage(tester);
  });

  testWidgets('预热进度可见但不阻塞/不遮挡页面', (tester) async {
    final provider = await pumpPage(tester);
    await enterBuildingView(tester);
    final l10n = l10nOf(tester);

    provider.emitWarmup(
      const ClassroomWarmupProgress(
        status: ClassroomWarmupStatus.running,
        phase: ClassroomWarmupPhase.courseBuildings,
        searchDate: '2026-12-07',
        total: 10,
        completed: 3,
        failed: 0,
        unresolved: 0,
      ),
    );
    await tester.pump();

    expect(find.text(l10n.classroomWarmupProgress(3, 10)), findsOneWidget);
    expect(find.text(l10n.classroomWarmupPhaseCourseBuildings), findsOneWidget);
    // 不遮挡：没有弹窗/遮罩层，楼栋列表与搜索框仍然可见可用。
    expect(find.byType(AlertDialog), findsNothing);
    expect(find.byType(Dialog), findsNothing);
    expect(find.text('一教A座'), findsOneWidget);
    expect(find.byIcon(Icons.search), findsOneWidget);

    await searchFor(tester, 'A101');
    expect(provider.updateSearchCalls.last, 'A101');

    await unmountPage(tester);
  });

  testWidgets('过期缓存组显示缓存标记与顶部正在刷新提示', (tester) async {
    final provider = await pumpPage(tester);
    await enterBuildingView(tester);
    final l10n = l10nOf(tester);

    await searchFor(tester, '一教101');
    provider.emitSearch(
      _state(
        status: ClassroomSearchStatus.ready,
        isRefreshing: true,
        groups: <ClassroomSearchGroup>[
          _groupFor(
            provider.buildingList[0],
            <ClassroomInfo>[_room('A101', '301')],
            status: ClassroomSearchGroupStatus.stale,
            isStale: true,
          ),
        ],
      ),
    );
    await tester.pump();

    // 组内缓存标记 + 顶部轻提示同时存在，结果内容仍展示。
    expect(find.text(l10n.classroomSearchCached), findsOneWidget);
    expect(find.text(l10n.classroomSearchRefreshing), findsOneWidget);
    expect(find.text('A101'), findsOneWidget);

    await unmountPage(tester);
  });

  testWidgets('首次显示 post-frame 触发当天预热且同次进入只触发一次', (tester) async {
    final provider = await pumpPage(tester);

    expect(provider.warmupCalls, 1);
    expect(provider.ensureIndexCalls, 1);

    await tester.pump(const Duration(milliseconds: 100));
    expect(provider.warmupCalls, 1);

    await unmountPage(tester);
  });
}
