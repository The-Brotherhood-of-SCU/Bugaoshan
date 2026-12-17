import 'package:bugaoshan/injection/injector.dart';
import 'package:bugaoshan/models/campus_item_config.dart';
import 'package:bugaoshan/models/reminder_plan.dart';
import 'package:bugaoshan/models/student_type.dart';
import 'package:bugaoshan/models/widget_appearance.dart';
import 'package:bugaoshan/providers/app_config_provider.dart';
import 'package:bugaoshan/utils/constants.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<AppConfigProvider> _load(Map<String, Object> values) async {
  SharedPreferences.setMockInitialValues(values);
  final provider = AppConfigProvider(await SharedPreferences.getInstance());
  await provider.init();
  return provider;
}

void main() {
  setUp(() => getIt.reset());
  tearDown(() => getIt.reset());

  test('设置仍写入 double，重启读回整值或数字字符串时保留原设置', () async {
    final first = await _load({});
    final prefs = await SharedPreferences.getInstance();
    first.colorOpacity.value = 1.0;
    first.courseCardFontSize.value = 16.0;
    first.courseRowHeight.value = 80.0;
    first.backgroundImageOpacity.value = 0.45;

    // 模拟经 OHOS 平台通道重新加载，整值已不带小数类型。
    final restarted = await _load({
      'colorOpacity': prefs.getDouble('colorOpacity')!.toInt(),
      'courseCardFontSize': prefs.getDouble('courseCardFontSize')!.toInt(),
      'courseRowHeight': prefs.getDouble('courseRowHeight')!.toInt(),
      'backgroundImageOpacity': prefs
          .getDouble('backgroundImageOpacity')!
          .toString(),
    });
    expect(restarted.colorOpacity.value, 1.0);
    expect(restarted.courseCardFontSize.value, 16.0);
    expect(restarted.courseRowHeight.value, 80.0);
    expect(restarted.backgroundImageOpacity.value, 0.45);
    final reloaded = await SharedPreferences.getInstance();
    expect(reloaded.get('courseRowHeight'), isA<int>());
    restarted.courseRowHeight.value = 84.0;
    expect(reloaded.getDouble('courseRowHeight'), 84.0);
  });

  test('非法、非有限及越界值逐项回退，不覆盖其他配置', () async {
    final config = await _load({
      'colorOpacity': 'NaN',
      'courseCardFontSize': double.infinity,
      'courseRowHeight': -1,
      'backgroundImageOpacity': false,
      'showCourseGrid': 'false',
      'cardSizeAnimationDuration': -1,
      'backgroundImagePath': 123,
      'visibleDockIds': <Object>['course', 1],
      'locale': 'zh--CN',
      'themeMode': -1,
      'themeColorMode': -1,
      'widget_color_style': -1,
      'widget_density': 99,
      'studentType': -2,
      'dateDisplayFormat': 'bad',
      'reminder_lead_minutes': false,
      'log_persistence_enabled': 'bad',
      'acceptedEulaVersion': 5,
      'showTeacherName': false,
      'reminder_enabled': true,
      'reminder_quiet_end': 480,
    });
    expect(config.colorOpacity.value, 0.85);
    expect(config.courseCardFontSize.value, 14.0);
    expect(config.courseRowHeight.value, 72.0);
    expect(config.backgroundImageOpacity.value, 0.3);
    expect(config.showCourseGrid.value, isTrue);
    expect(config.cardSizeAnimationDuration.value.inMilliseconds, 200);
    expect(config.backgroundImagePath.value, isNull);
    expect(config.visibleDockIds.value, defaultVisibleDockIds);
    expect(config.locale.value, isNull);
    expect(config.themeMode.value, ThemeMode.system);
    expect(config.themeColorMode.value, ThemeColorMode.system);
    expect(config.widgetColorStyle.value, WidgetColorStyle.colorful);
    expect(config.widgetDensity.value, WidgetDensity.standard);
    expect(config.studentType.value, StudentType.undergraduate);
    expect(config.dateDisplayFormat.value, isNull);
    expect(config.reminderLeadMinutes.value, [15]);
    expect(config.logPersistenceEnabled.value, isFalse);
    expect(config.acceptedEulaVersion.value, 5);
    expect(config.showTeacherName.value, isFalse);
    expect(config.reminderEnabled.value, isTrue);
    expect(config.reminderQuietEnd.value, const TimeOfDay(hour: 8, minute: 0));
  });

  test('异常的排期天数和提前量不会参与启动时的日期计算', () async {
    final config = await _load({
      'reminder_window_days': 100000000,
      'reminder_lead_minutes': ['-1', '5', '144000000000'],
    });
    expect(config.reminderWindowDays.value, ReminderSettings.defaultWindowDays);
    expect(config.reminderLeadMinutes.value, [5]);
  });

  test('普通 double、平台返回的动态字符串列表及有效枚举照常加载', () async {
    final config = await _load({
      'colorOpacity': 0.65,
      'courseRowHeight': ' 96.0 ',
      'themeMode': ThemeMode.dark.index,
      'visibleDockIds': <Object>[dockIdCourse, 'removed'],
      'reminder_lead_minutes': <Object>['5', '10'],
    });
    expect(config.colorOpacity.value, 0.65);
    expect(config.courseRowHeight.value, 96.0);
    expect(config.themeMode.value, ThemeMode.dark);
    expect(config.visibleDockIds.value, [dockIdCourse]);
    expect(config.reminderLeadMinutes.value, [5, 10]);
    expect(config.logPersistenceEnabled.value, isTrue);
  });

  test('显示明天课程设置等待写入完成并可在重启后读回', () async {
    final config = await _load({});
    final prefs = await SharedPreferences.getInstance();

    await config.setWidgetShowTomorrow(true);

    expect(config.widgetShowTomorrow.value, isTrue);
    expect(prefs.getBool('widget_show_tomorrow'), isTrue);
    expect(
      (await _load({'widget_show_tomorrow': true})).widgetShowTomorrow.value,
      isTrue,
    );
  });
}
