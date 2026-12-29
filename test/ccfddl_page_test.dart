import 'dart:async';

import 'package:bugaoshan/injection/injector.dart';
import 'package:bugaoshan/l10n/app_localizations.dart';
import 'package:bugaoshan/pages/campus/ccfddl/ccfddl_page.dart';
import 'package:bugaoshan/pages/campus/ccfddl/ccfddl_widgets.dart';
import 'package:bugaoshan/providers/app_config_provider.dart';
import 'package:bugaoshan/providers/ccfddl_provider.dart';
import 'package:bugaoshan/services/github_resource_service.dart';
import 'package:bugaoshan/third_party/ccfddl/ccfddl.dart';
import 'package:bugaoshan/third_party/ccfddl/ccfddl_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

// CVPR 2028 尚可投稿，2029 只有占位。另一系列只剩上一届的录用通知。
const _catalog = '''
[
  {
    "conference_key": "AI/cvpr", "title": "CVPR", "sub": "AI",
    "rank": {"ccf": "A", "core": "A*"},
    "confs": [
      {"year": 2028, "timezone": "UTC", "timeline": [
        {"abstract_deadline": "2027-11-08 23:59:59", "deadline": "2027-11-15 23:59:59"}
      ]},
      {"year": 2029, "timezone": "UTC", "timeline": [{"deadline": "TBD"}]}
    ]
  },
  {
    "conference_key": "SE/review", "title": "REVIEW", "sub": "SE",
    "confs": [
      {"year": 2028, "timezone": "UTC", "timeline": [
        {"deadline": "2027-09-01 23:59:59", "decision_deadline": "2028-01-13 23:59:59"}
      ]},
      {"year": 2029, "timezone": "UTC", "timeline": [{"deadline": "TBD"}]}
    ]
  }
]
''';

// 页面测试只控制数据到达时机，真实的文件、网络和 Isolate 解析由服务测试覆盖。
class _PageService extends CcfddlService {
  _PageService(SharedPreferences prefs, AppConfigProvider config)
    : super(prefs, GithubResourceService(config));

  Completer<void>? gate;
  String catalog = _catalog;

  @override
  DateTime get lastUpdated => DateTime.now();

  @override
  Future<List<CcfddlConference>?> loadCachedConferences() async => null;

  @override
  Future<List<CcfddlConference>> fetchRemoteConferences({DateTime? now}) async {
    if (gate != null) await gate!.future;
    return CcfddlService.parseConferencesJson(catalog);
  }
}

void main() {
  late CcfddlProvider provider;
  late _PageService service;
  late DateTime now;

  setUp(() async {
    await getIt.reset();
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final config = AppConfigProvider(prefs);
    await config.init();
    config.useGithubProxy.value = false;
    now = DateTime.utc(2027, 11, 8, 23, 59, 57);
    service = _PageService(prefs, config);
    provider = CcfddlProvider(service);
    getIt.registerSingleton<AppConfigProvider>(config);
    getIt.registerSingleton<CcfddlService>(service);
    getIt.registerSingleton<CcfddlProvider>(provider);
  });

  tearDown(() async {
    provider.dispose();
    await getIt.reset();
  });

  Future<void> showPage(WidgetTester tester, {bool deferLoad = false}) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    if (deferLoad) {
      service.gate = Completer<void>();
    } else {
      await provider.ensureLoaded();
    }
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('zh'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: CcfddlPage(now: () => now),
      ),
    );
    await tester.pump();
  }

  testWidgets('CcfddlPage 正常渲染三个页签与会议卡片', (tester) async {
    await showPage(tester);
    expect(find.text('CCFDDL 学术会议'), findsOneWidget);
    expect(find.text('即将截稿'), findsOneWidget);
    expect(find.text('全部会议'), findsOneWidget);
    expect(find.text('已收藏'), findsOneWidget);
    expect(find.text('CVPR'), findsOneWidget);
    expect(find.text('CCF A'), findsOneWidget);
    expect(find.textContaining('更新于'), findsWidgets);
  });

  testWidgets('搜索栏上下等距且与卡片对齐，清空关键词保留筛选条件', (tester) async {
    await showPage(tester);
    final field = find.byType(TextField);
    final bar = tester.getRect(field);
    final card = tester.getRect(find.byType(CcfddlConferenceCard));
    final tabs = tester.getRect(find.byType(TabBar));
    expect(bar.top - tabs.bottom, 12);
    expect(card.top - bar.bottom, 12);
    expect(bar.left, card.left);
    expect(bar.right, card.right);

    provider.setFilter(const CcfddlFilter(ccfRanks: {'A'}));
    await tester.enterText(field, 'CVPR');
    await tester.pumpAndSettle();
    expect(tester.getRect(field), bar);
    expect(
      find.descendant(of: field, matching: find.text('1')),
      findsOneWidget,
    );
    await tester.tap(find.byIcon(Icons.close_rounded));
    await tester.pumpAndSettle();
    expect(provider.searchQuery, isEmpty);
    expect(provider.filter.ccfRanks, {'A'});
  });

  testWidgets('点击已收藏后再进入，页签和内容都恢复到已收藏', (tester) async {
    await provider.toggleFavorite('SE/review');
    await showPage(tester);
    await tester.tap(find.text('已收藏'));
    await tester.pumpAndSettle();
    await tester.pumpWidget(const SizedBox.shrink());
    await showPage(tester);

    expect(tester.widget<TabBar>(find.byType(TabBar)).controller!.index, 2);
    expect(find.text('REVIEW'), findsOneWidget);
    expect(find.text('CVPR'), findsNothing);
  });

  testWidgets('冷启动恢复收藏页，滑动切换后记住全部会议', (tester) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt(CcfddlService.lastTabKey, 2);
    await showPage(tester, deferLoad: true);
    expect(tester.widget<TabBar>(find.byType(TabBar)).controller!.index, 2);
    service.gate!.complete();
    await tester.pumpAndSettle();
    expect(find.textContaining('暂无收藏会议'), findsOneWidget);

    await tester.fling(find.byType(PageView), const Offset(260, 0), 800);
    await tester.pumpAndSettle();
    expect(tester.widget<TabBar>(find.byType(TabBar)).controller!.index, 1);
    expect(prefs.getInt(CcfddlService.lastTabKey), 1);
    await tester.pumpWidget(const SizedBox.shrink());
    await showPage(tester);
    expect(find.text('CVPR'), findsOneWidget);
    expect(find.text('REVIEW'), findsOneWidget);
  });

  testWidgets('保存的页签越界时回到即将截稿', (tester) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt(CcfddlService.lastTabKey, 3);
    await showPage(tester);
    expect(tester.widget<TabBar>(find.byType(TabBar)).controller!.index, 0);
    expect(find.text('摘要截稿'), findsOneWidget);
  });

  testWidgets('时区切换不挤动工具栏，列表和详情同步显示', (tester) async {
    await showPage(tester);
    final chip = find.byType(CcfddlTimezoneChip);
    final bounds = tester.getRect(chip);
    expect(find.text('UTC+8'), findsOneWidget);
    expect(find.byIcon(Icons.schedule_rounded), findsOneWidget);

    await tester.tap(chip);
    await tester.pumpAndSettle();
    expect(tester.getRect(chip), bounds);
    expect(find.text('原时区'), findsOneWidget);
    expect(find.byIcon(Icons.language_rounded), findsOneWidget);
    expect(find.text('2027-11-08 23:59:59 (UTC)'), findsOneWidget);

    await tester.tap(find.text('CVPR'));
    await tester.pumpAndSettle();
    expect(find.text('原时区'), findsOneWidget);
    await tester.tap(chip);
    await tester.pumpAndSettle();
    expect(find.text('UTC+8'), findsOneWidget);
    expect(provider.displayUtc8, isTrue);
  });

  for (final tab in ['全部会议', '已收藏']) {
    testWidgets('$tab 在无法解析时区时保留原始投稿时间，不误报已截止', (tester) async {
      service.catalog = '''
        [{
          "conference_key": "AI/example", "title": "Example",
          "confs": [{
            "year": 2028, "timezone": "Mars/Olympus",
            "timeline": [{"deadline": "2028-05-15 23:59:59"}]
          }]
        }]
      ''';
      await provider.toggleFavorite('AI/example');
      await showPage(tester);
      // 无法确定时间先后的节点不参与即将截稿排序。
      expect(find.byType(CcfddlConferenceCard), findsNothing);
      await tester.tap(find.text(tab));
      await tester.pumpAndSettle();
      expect(find.text('2028-05-15 23:59:59 (Mars/Olympus)'), findsOneWidget);
      expect(find.text('已截止'), findsNothing);
      expect(find.text('TBD'), findsNothing);
    });
  }

  testWidgets('详情默认选择卡片上的届次，并保留手动切换的年份', (tester) async {
    await showPage(tester);
    expect(find.text('2028'), findsOneWidget);
    await tester.tap(find.text('CVPR'));
    await tester.pumpAndSettle();
    // 详情与列表共用页面时钟。
    expect(find.text('00:00:02'), findsOneWidget);
    now = now.add(const Duration(seconds: 1));
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('00:00:01'), findsOneWidget);

    String? selectedYear() {
      final selected = tester
          .widgetList<ChoiceChip>(find.byType(ChoiceChip))
          .singleWhere((chip) => chip.selected);
      return (selected.label as Text).data;
    }

    expect(selectedYear(), '2028');
    await tester.tap(find.text('2029'));
    await tester.pumpAndSettle();
    await provider.toggleFavorite('AI/cvpr');
    await tester.pump();
    expect(selectedYear(), '2029');
  });

  testWidgets('详情优先展示未来节点并默认收起已截止节点', (tester) async {
    service.catalog = '''
    [
      {
        "conference_key": "AI/multi", "title": "MULTI", "sub": "AI",
        "confs": [
          {"year": 2028, "timezone": "UTC", "timeline": [
            {"deadline": "2027-01-01 00:00:00"},
            {"deadline": "2027-12-01 00:00:00"}
          ]}
        ]
      }
    ]
    ''';
    await showPage(tester);
    await tester.tap(find.text('MULTI'));
    await tester.pumpAndSettle();

    expect(find.text('2027-12-01 08:00:00 (UTC+8)'), findsOneWidget);
    expect(find.text('2027-01-01 08:00:00 (UTC+8)'), findsNothing);
    expect(find.text('查看已截止节点（1）'), findsOneWidget);

    await tester.tap(find.text('查看已截止节点（1）'));
    await tester.pumpAndSettle();
    expect(find.text('收起已截止节点'), findsOneWidget);
    expect(find.text('2027-01-01 08:00:00 (UTC+8)'), findsOneWidget);
  });

  testWidgets('普通跳秒复用卡片，摘要到期立即切换全文，全文到期后移除', (tester) async {
    await showPage(tester);
    final card = find.byType(CcfddlConferenceCard);
    final original = tester.widget<CcfddlConferenceCard>(card);
    expect(find.text('摘要截稿'), findsOneWidget);
    now = now.add(const Duration(seconds: 1));
    await tester.pump(const Duration(seconds: 1));
    expect(tester.widget<CcfddlConferenceCard>(card), same(original));
    expect(find.text('00:00:01'), findsOneWidget);

    now = now.add(const Duration(seconds: 1));
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('全文截稿'), findsOneWidget);
    expect(find.text('摘要截稿'), findsNothing);

    now = DateTime.utc(2027, 11, 15, 23, 59, 59);
    await tester.pump(const Duration(seconds: 1));
    expect(card, findsNothing);
  });

  testWidgets('后台跨过多个截止点，恢复前台立即更新列表', (tester) async {
    await showPage(tester);
    expect(find.text('CVPR'), findsOneWidget);
    final changeState = tester.binding.handleAppLifecycleStateChanged;
    changeState(AppLifecycleState.inactive);
    changeState(AppLifecycleState.hidden);
    changeState(AppLifecycleState.paused);
    now = DateTime.utc(2027, 12);
    changeState(AppLifecycleState.hidden);
    changeState(AppLifecycleState.inactive);
    changeState(AppLifecycleState.resumed);
    await tester.pump();
    expect(find.text('CVPR'), findsNothing);
  });

  testWidgets('网络请求期间选择收藏，加载后页签和内容保持一致', (tester) async {
    await showPage(tester, deferLoad: true);
    expect(provider.isLoading, isTrue);
    await tester.tap(find.text('已收藏'));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    service.gate!.complete();
    await tester.pumpAndSettle();
    expect(tester.widget<TabBar>(find.byType(TabBar)).controller!.index, 2);
    expect(find.textContaining('暂无收藏会议'), findsOneWidget);
  });

  testWidgets('小屏键盘弹出时空结果可以滚动并重置搜索', (tester) async {
    await showPage(tester);
    tester.view.physicalSize = const Size(360, 640);
    tester.view.viewInsets = const FakeViewPadding(bottom: 300);
    addTearDown(tester.view.resetViewInsets);
    await tester.enterText(find.byType(TextField), 'nothingMatched');
    await tester.pump();
    expect(tester.takeException(), isNull);
    await tester.ensureVisible(find.text('重置'));
    await tester.tap(find.text('重置'));
    await tester.pump();
    expect(provider.searchQuery, isEmpty);
    expect(find.text('重置'), findsNothing);
  });

  testWidgets('收藏导出仅有上一届录用通知时也可导出，且不受搜索过滤', (tester) async {
    await provider.toggleFavorite('SE/review');
    provider.setSearchQuery('CVPR');
    await showPage(tester);
    await tester.tap(find.byIcon(Icons.event_available_rounded));
    await tester.pumpAndSettle();
    expect(find.byType(BottomSheet), findsOneWidget);
  });

  testWidgets('筛选独立编辑各组，取消不改原值，应用后可重置', (tester) async {
    await showPage(tester);
    Future<void> openSheet() async {
      await tester.tap(find.byIcon(Icons.tune_rounded));
      await tester.pumpAndSettle();
    }

    Future<void> select(String label) async {
      final chip = find.widgetWithText(FilterChip, label);
      await tester.scrollUntilVisible(
        chip,
        180,
        scrollable: find.descendant(
          of: find.byType(BottomSheet),
          matching: find.byType(Scrollable),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(chip);
      await tester.pumpAndSettle();
    }

    await openSheet();
    await select('CCF A');
    await select('AI · 人工智能');
    await select('CORE A*');
    await select('TH-CPL N');
    await tester.tap(find.text('应用筛选'));
    await tester.pumpAndSettle();
    expect(provider.filter.ccfRanks, {'A'});
    expect(provider.filter.categories, {'AI'});
    expect(provider.filter.coreRanks, {'A*'});
    expect(provider.filter.thcplRanks, {'N'});
    expect(find.text('CVPR'), findsOneWidget);

    await openSheet();
    await tester.tap(find.text('重置'));
    await tester.tap(find.text('取消'));
    await tester.pumpAndSettle();
    expect(provider.filter.activeDimensionCount, 4);

    await openSheet();
    await tester.tap(find.text('重置'));
    await tester.tap(find.text('应用筛选'));
    await tester.pumpAndSettle();
    expect(provider.filter.isActive, isFalse);
  });
}
