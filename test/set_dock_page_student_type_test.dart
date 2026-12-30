import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:bugaoshan/injection/injector.dart';
import 'package:bugaoshan/l10n/app_localizations.dart';
import 'package:bugaoshan/models/campus_item_config.dart';
import 'package:bugaoshan/models/student_type.dart';
import 'package:bugaoshan/pages/settings/set_dock_page.dart';
import 'package:bugaoshan/providers/app_config_provider.dart';
import 'package:bugaoshan/utils/constants.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  Future<AppConfigProvider> pumpDockPage(
    WidgetTester tester, {
    StudentType studentType = StudentType.undergraduate,
    List<String> dockIds = defaultVisibleDockIds,
  }) async {
    SharedPreferences.setMockInitialValues({
      'visibleDockIds': dockIds,
      'studentType': studentType.index,
    });
    final prefs = await SharedPreferences.getInstance();
    final appConfig = AppConfigProvider(prefs);
    await appConfig.init();
    await getIt.reset();
    getIt.registerSingleton<AppConfigProvider>(appConfig);
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: const SetDockPage(),
      ),
    );
    await tester.pumpAndSettle();
    return appConfig;
  }

  testWidgets('研究生模式：不展示本科项，可添加研究生项', (tester) async {
    final appConfig = await pumpDockPage(
      tester,
      studentType: StudentType.graduate,
      // dock 里预置了一个本科项（成绩统计）。
      dockIds: [...defaultVisibleDockIds, dockIdGrades],
    );
    final l10n = AppLocalizations.of(tester.element(find.byType(SetDockPage)))!;

    // 本科项不出现在可见/隐藏列表中。
    expect(find.text(l10n.gradesStats), findsNothing);
    // 研究生项在隐藏列表末尾，先滚动到可见。
    await tester.scrollUntilVisible(
      find.text(l10n.graduateScheduleImport),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    final graduateTile = find.widgetWithText(
      ListTile,
      l10n.graduateScheduleImport,
    );
    expect(graduateTile, findsOneWidget);
    final graduateSwitch = find.descendant(
      of: graduateTile,
      matching: find.byType(Switch),
    );
    expect(
      tester.widget<Switch>(graduateSwitch).value,
      isFalse,
      reason: '研究生项默认不在 dock 中',
    );

    await tester.tap(graduateSwitch);
    await tester.pumpAndSettle();

    final ids = appConfig.visibleDockIds.value;
    expect(ids, contains(dockIdGraduateScheduleImport));
    // 关键回归：本科项的配置不被丢弃，切回本科生模式即恢复。
    expect(ids, contains(dockIdGrades));
  });

  testWidgets('本科生模式：研究生项不出现在列表中', (tester) async {
    final appConfig = await pumpDockPage(tester);
    final l10n = AppLocalizations.of(tester.element(find.byType(SetDockPage)))!;

    expect(appConfig.studentType.value, StudentType.undergraduate);
    expect(
      find.text(l10n.graduateScheduleImport),
      findsNothing,
      reason: '本科生模式下研究生课表导入不应出现在 dock 自定义列表',
    );
  });

  testWidgets('自定义 Dock：向下和向上拖动排序均生效', (tester) async {
    final appConfig = await pumpDockPage(
      tester,
      dockIds: [dockIdCourse, dockIdCampus, dockIdProfile, dockIdNetworkDevice],
    );
    final reorderable = tester.widget<ReorderableListView>(
      find.byType(ReorderableListView),
    );
    final onReorderItem = reorderable.onReorderItem!;

    // 模拟 onReorderItem：将第 2 项（我的）向下移到第 3 项（校园网设备）之后。
    onReorderItem(2, 3);
    await tester.pumpAndSettle();
    expect(appConfig.visibleDockIds.value, [
      dockIdCourse,
      dockIdCampus,
      dockIdNetworkDevice,
      dockIdProfile,
    ]);

    // 再将第 3 项（我的）向上移回第 1 项（校园）之前。
    onReorderItem(3, 1);
    await tester.pumpAndSettle();
    expect(appConfig.visibleDockIds.value, [
      dockIdCourse,
      dockIdProfile,
      dockIdCampus,
      dockIdNetworkDevice,
    ]);
  });

  test('init 丢弃已移除的 passpoint dock id，保留其余合法 id', () async {
    SharedPreferences.setMockInitialValues({
      'visibleDockIds': [dockIdCourse, 'passpoint', dockIdProfile],
    });
    final prefs = await SharedPreferences.getInstance();
    final appConfig = AppConfigProvider(prefs);
    await appConfig.init();

    expect(appConfig.visibleDockIds.value, [
      dockIdCourse,
      dockIdProfile,
    ], reason: '无感认证已并入校园网，旧 dock id 应被过滤而非显示成「我的」');
    expect(appConfig.visibleDockIds.value, isNot(contains('passpoint')));
  });

  testWidgets('自定义 Dock：通过开关删除/添加图标并同步预览', (tester) async {
    final appConfig = await pumpDockPage(tester);
    final l10n = AppLocalizations.of(tester.element(find.byType(SetDockPage)))!;
    String label(String id) => campusItemConfigById(id).dockLabel(l10n);
    String fullLabel(String id) => campusItemConfigById(id).dockFullLabel(l10n);

    List<String?> previewLabels() {
      final previewColumn = find
          .ancestor(
            of: find.text(l10n.dockPreview),
            matching: find.byType(Column),
          )
          .first;
      return tester
          .widgetList<Text>(
            find.descendant(of: previewColumn, matching: find.byType(Text)),
          )
          .map((text) => text.data)
          .toList();
    }

    expect(previewLabels(), [
      l10n.dockPreview,
      label(dockIdCourse),
      label(dockIdCampus),
      label(dockIdProfile),
    ]);

    // 关闭「校园」图标：从可见列表和预览中移除，但保留在隐藏区可再加回。
    final campusTile = find.widgetWithText(ListTile, fullLabel(dockIdCampus));
    expect(campusTile, findsOneWidget);
    await tester.tap(
      find.descendant(of: campusTile, matching: find.byType(Switch)),
    );
    await tester.pumpAndSettle();
    expect(appConfig.visibleDockIds.value, [dockIdCourse, dockIdProfile]);
    expect(previewLabels(), [
      l10n.dockPreview,
      label(dockIdCourse),
      label(dockIdProfile),
    ]);
    expect(
      find.widgetWithText(ListTile, fullLabel(dockIdCampus)),
      findsOneWidget,
      reason: '删除后的图标应出现在隐藏区，便于再次添加',
    );

    // 在隐藏区打开「校园网设备」：加入可见列表与预览。
    final networkLabel = fullLabel(dockIdNetworkDevice);
    final scrollable = find.byType(Scrollable).first;
    await tester.scrollUntilVisible(
      find.widgetWithText(ListTile, networkLabel),
      200,
      scrollable: scrollable,
    );
    final networkTile = find.widgetWithText(ListTile, networkLabel);
    await tester.tap(
      find.descendant(of: networkTile, matching: find.byType(Switch)),
    );
    await tester.pumpAndSettle();
    expect(appConfig.visibleDockIds.value, [
      dockIdCourse,
      dockIdProfile,
      dockIdNetworkDevice,
    ]);
    expect(previewLabels(), [
      l10n.dockPreview,
      label(dockIdCourse),
      label(dockIdProfile),
      label(dockIdNetworkDevice),
    ]);
  });
}
