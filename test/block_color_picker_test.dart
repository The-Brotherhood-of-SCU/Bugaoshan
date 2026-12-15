import 'package:bugaoshan/injection/injector.dart';
import 'package:bugaoshan/l10n/app_localizations.dart';
import 'package:bugaoshan/models/course.dart';
import 'package:bugaoshan/pages/course/edit/course_edit_page.dart';
import 'package:bugaoshan/pages/settings/set_theme_color_page.dart';
import 'package:bugaoshan/providers/app_config_provider.dart';
import 'package:bugaoshan/providers/course_provider.dart';
import 'package:bugaoshan/widgets/common/block_color_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _CourseProvider extends Fake implements CourseProvider {}

Widget _app(Widget page) => MaterialApp(
  locale: const Locale('zh'),
  localizationsDelegates: AppLocalizations.localizationsDelegates,
  supportedLocales: AppLocalizations.supportedLocales,
  home: page,
);

Finder _swatch(Color color) => find.byWidgetPredicate(
  (widget) =>
      widget is Container &&
      widget.decoration is BoxDecoration &&
      (widget.decoration as BoxDecoration).color == color &&
      (widget.decoration as BoxDecoration).shape == BoxShape.circle,
);

void main() {
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await getIt.reset();
  });
  tearDown(() => getIt.reset());

  testWidgets('主题色按 ARGB 回显，预览同步描边，确认后才应用自定义色', (tester) async {
    final config = AppConfigProvider(await SharedPreferences.getInstance());
    config.themeColorMode.value = ThemeColorMode.backgroundImage;
    config.themeColor.value = Color(Colors.blue.toARGB32());
    getIt.registerSingleton(config);
    await tester.pumpWidget(_app(const SetThemeColorPage()));
    await tester.pumpAndSettle();

    BoxBorder? outline(Color color) {
      final swatch = tester.widget<Container>(_swatch(color));
      return (swatch.decoration as BoxDecoration).border;
    }

    expect(outline(Colors.blue)?.top.width, 3);
    expect(outline(Colors.black), isNull);
    await tester.ensureVisible(_swatch(Colors.black));
    await tester.pumpAndSettle();
    await tester.tap(_swatch(Colors.black));
    await tester.pumpAndSettle();
    expect(outline(Colors.blue), isNull);
    expect(outline(Colors.black)?.top.width, 3);
    expect(config.themeColor.value.toARGB32(), Colors.blue.toARGB32());
    await tester.tap(find.byType(ElevatedButton));
    await tester.pumpAndSettle();
    expect(config.themeColor.value, Colors.black);
    expect(config.themeColorMode.value, ThemeColorMode.custom);
  });

  testWidgets('自定义课程颜色选择后关闭弹窗、回填色块，重新打开仍标记选中', (tester) async {
    getIt.registerSingleton<CourseProvider>(_CourseProvider());
    await tester.pumpWidget(
      _app(
        CourseEditPage(
          scheduleConfig: ScheduleConfig(
            semesterStartDate: DateTime(2026, 9, 1),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byIcon(Icons.add));
    await tester.pumpAndSettle();
    expect(find.byType(AlertDialog), findsOneWidget);
    await tester.tap(_swatch(Colors.teal));
    await tester.pumpAndSettle();
    expect(find.byType(AlertDialog), findsNothing);
    expect(find.byIcon(Icons.add), findsNothing);
    expect(_swatch(Colors.teal), findsOneWidget);
    await tester.tap(_swatch(Colors.teal));
    await tester.pumpAndSettle();
    final dialog = find.byType(AlertDialog);
    final picker = find.descendant(
      of: dialog,
      matching: find.byType(BlockColorPicker),
    );
    expect(tester.widget<BlockColorPicker>(picker).pickerColor, Colors.teal);
    final selected = find.descendant(
      of: dialog,
      matching: _swatch(Colors.teal),
    );
    expect(
      find.descendant(of: selected, matching: find.byIcon(Icons.done)),
      findsOneWidget,
    );
  });
}
