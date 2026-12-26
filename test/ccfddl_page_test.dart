import 'dart:async';

import 'package:bugaoshan/injection/injector.dart';
import 'package:bugaoshan/l10n/app_localizations.dart';
import 'package:bugaoshan/pages/campus/ccfddl/ccfddl_page.dart';
import 'package:bugaoshan/pages/campus/ccfddl/ccfddl_widgets.dart';
import 'package:bugaoshan/providers/app_config_provider.dart';
import 'package:bugaoshan/providers/ccfddl_provider.dart';
import 'package:bugaoshan/services/github_resource_service.dart';
import 'package:bugaoshan/third_party/ccfddl/ccfddl_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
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

void main() {
  late CcfddlProvider provider;
  late CcfddlService service;
  late DateTime now;
  Completer<void>? gate;

  setUp(() async {
    await getIt.reset();
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final config = AppConfigProvider(prefs);
    await config.init();
    config.useGithubProxy.value = false;
    now = DateTime.utc(2027, 11, 8, 23, 59, 57);
    gate = null;
    final client = MockClient((request) async {
      if (gate != null) await gate!.future;
      return http.Response(
        request.url.path.endsWith('allconf.json') ? _catalog : '[]',
        200,
      );
    });
    service = CcfddlService(
      prefs,
      GithubResourceService(config, client: client),
      fallbackClient: client,
      cacheDirectoryProvider: () async => null,
    );
    provider = CcfddlProvider(service);
    getIt.registerSingleton<AppConfigProvider>(config);
    getIt.registerSingleton<CcfddlService>(service);
    getIt.registerSingleton<CcfddlProvider>(provider);
  });

  tearDown(() async {
    provider.dispose();
    service.dispose();
    await getIt.reset();
  });

  Future<void> showPage(WidgetTester tester, {bool deferLoad = false}) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    if (deferLoad) {
      gate = Completer<void>();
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
  });

  testWidgets('详情默认选择卡片上的届次，并保留手动切换的年份', (tester) async {
    await showPage(tester);
    expect(find.text('2028'), findsOneWidget);
    await tester.tap(find.text('CVPR'));
    await tester.pumpAndSettle();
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
    gate!.complete();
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
}
