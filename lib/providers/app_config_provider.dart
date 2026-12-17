import 'dart:ui';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart'
    show Colors, Curve, Curves, ThemeMode, TimeOfDay;
import 'package:bugaoshan/models/background_crop.dart';
import 'package:bugaoshan/models/date_display_format.dart';
import 'package:bugaoshan/models/reminder_plan.dart';
import 'package:bugaoshan/models/student_type.dart';
import 'package:bugaoshan/models/widget_appearance.dart';
import 'package:bugaoshan/utils/json_utils.dart';
import 'package:bugaoshan/utils/locale_utils.dart';
import 'package:bugaoshan/models/campus_item_config.dart';
import 'package:bugaoshan/models/course.dart' show kMaxCourseWeeks;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:system_theme/system_theme.dart';

//define key
const String _keyLocale = 'locale';
const String _keyCardSizeAnimationDuration = 'cardSizeAnimationDuration';
const String _keyThemeColor = 'themeColor';
const String _keyColorOpacity = 'colorOpacity';
const String _keyCourseCardFontSize = 'courseCardFontSize';
const String _keyShowCourseGrid = 'showCourseGrid';
const String _keyCourseRowHeight = 'courseRowHeight';
const String _keyBackgroundImageOpacity = 'backgroundImageOpacity';
const String _keyBackgroundImagePath = 'backgroundImagePath';
const String _keyBackgroundImageCrop = 'backgroundImageCrop';
const String _keyFirstLaunchWizardCompleted = 'firstLaunchWizardCompleted';
const String _keyHasUpdateNotification = 'hasUpdateNotification';
const String _keyVisibleDockIds = 'visibleDockIds';
const String _keyAcceptedEulaVersion = 'acceptedEulaVersion';
const String _keyThemeColorMode = 'themeColorMode';
const String _keyThemeMode = 'themeMode';
const String _keyWidgetShowTomorrow = 'widget_show_tomorrow';
const String _keyWidgetColorStyle = 'widget_color_style';
const String _keyWidgetDensity = 'widget_density';
const String _keyUsePreviewUpdateSource = 'usePreviewUpdateSource';
const String _keyUseGithubProxy = 'useGithubProxy';
const String _keyShowTeacherName = 'showTeacherName';
const String _keyShowLocation = 'showLocation';
const String _keyShowCourseWeeks = 'showCourseWeeks';
const String _keyShowWeekend = 'showWeekend';
const String _keyShowNonCurrentWeekCourses = 'showNonCurrentWeekCourses';
const String _keyUseGoogleFonts = 'useGoogleFonts';
const String _keyCampusGridView = 'campusGridView';
const String _keyAutoSampleBalanceOnLogin = 'autoSampleBalanceOnLogin';
const String _keyForceCaptchaForDownload = 'forceCaptchaForDownload';
const String _keyEnablePageTransitionAnimation =
    'enablePageTransitionAnimation';
const String _keyStudentType = 'studentType';
const String _keyDateDisplayFormat = 'dateDisplayFormat';
// ── 本地提醒（见 docs/decisions 与 issue #358）───────────────────────
const String _keyReminderEnabled = 'reminder_enabled';
const String _keyReminderLeadMinutes = 'reminder_lead_minutes';
// 免打扰时段以「当日分钟数」存储（0..1439）；负值表示未启用。
const String _keyReminderQuietStart = 'reminder_quiet_start';
const String _keyReminderQuietEnd = 'reminder_quiet_end';
const String _keyReminderWindowDays = 'reminder_window_days';

/// 是否把 warn/error 级日志落盘到本机文件。
const String _keyLogPersistenceEnabled = 'log_persistence_enabled';
const Curve appCurve = Curves.easeOutQuart;

enum ThemeColorMode { system, backgroundImage, custom }

class AppConfigProvider {
  final SharedPreferences _sharedPreferences;

  // 课前提醒无须超出最长学期，防止异常整数造成日期溢出或超长排期循环。
  static const _maxReminderDays = kMaxCourseWeeks * DateTime.daysPerWeek;

  AppConfigProvider(this._sharedPreferences);

  /// 缺省时开启；类型损坏时返回 null，既不写入日志也不删除旧文件。
  static bool? readLogPersistenceEnabled(SharedPreferences preferences) =>
      switch (preferences.get(_keyLogPersistenceEnabled)) {
        null => true,
        bool enabled => enabled,
        _ => null,
      };

  Future<void> init() async {
    await _loadPreferences();
    _addSaveCallback();
  }

  /// 更新「当天课程结束后显示第二天课程」并等待写入完成，
  /// 让随后的小组件立即刷新能读到新值。
  Future<void> setWidgetShowTomorrow(bool value) async {
    widgetShowTomorrow.value = value;
    await _sharedPreferences.setBool(_keyWidgetShowTomorrow, value);
  }

  //variable
  final ValueNotifier<Locale?> locale = ValueNotifier<Locale?>(null);
  final ValueNotifier<Duration> cardSizeAnimationDuration =
      ValueNotifier<Duration>(const Duration(milliseconds: 200));
  final ValueNotifier<Color> themeColor = ValueNotifier<Color>(
    Colors.blueAccent,
  );
  final ValueNotifier<double> colorOpacity = ValueNotifier<double>(0.85);
  final ValueNotifier<double> courseCardFontSize = ValueNotifier<double>(13.0);
  final ValueNotifier<bool> showCourseGrid = ValueNotifier<bool>(true);
  final ValueNotifier<double> courseRowHeight = ValueNotifier<double>(72.0);
  final ValueNotifier<double> backgroundImageOpacity = ValueNotifier<double>(
    0.3,
  );
  final ValueNotifier<String?> backgroundImagePath = ValueNotifier<String?>(
    null,
  );

  /// 背景图裁剪/显示区域参数；null 表示沿用 BoxFit.cover 居中裁剪（旧行为）。
  final ValueNotifier<BackgroundCropParams?> backgroundImageCrop =
      ValueNotifier<BackgroundCropParams?>(null);
  final ValueNotifier<bool> firstLaunchWizardCompleted = ValueNotifier<bool>(
    false,
  );
  final ValueNotifier<bool> hasUpdateNotification = ValueNotifier<bool>(false);
  final ValueNotifier<List<String>> visibleDockIds =
      ValueNotifier<List<String>>([]);
  final ValueNotifier<int> acceptedEulaVersion = ValueNotifier<int>(0);
  final ValueNotifier<ThemeColorMode> themeColorMode =
      ValueNotifier<ThemeColorMode>(ThemeColorMode.system);

  /// 深色模式：跟随系统 / 浅色 / 深色，驱动 MaterialApp.themeMode。
  final ValueNotifier<ThemeMode> themeMode = ValueNotifier<ThemeMode>(
    ThemeMode.system,
  );

  /// 持久化请走 [setWidgetShowTomorrow]，等待写入完成后再刷新小组件。
  final ValueNotifier<bool> widgetShowTomorrow = ValueNotifier<bool>(false);
  final ValueNotifier<WidgetColorStyle> widgetColorStyle =
      ValueNotifier<WidgetColorStyle>(WidgetColorStyle.colorful);
  final ValueNotifier<WidgetDensity> widgetDensity =
      ValueNotifier<WidgetDensity>(WidgetDensity.standard);
  final ValueNotifier<bool> usePreviewUpdateSource = ValueNotifier<bool>(false);

  /// GitHub 资源（软件更新包、校历）是否走 gh-proxy 镜像。**默认开启**。
  ///
  /// 开启：镜像优先，请求失败自动回退直连（由 [GithubResourceService] 统一
  /// 处理，对消费方透明）；关闭：严格直连，不使用镜像。默认值与历史行为
  /// 一致——更新包下载此前被无条件加 gh-proxy 前缀。
  final ValueNotifier<bool> useGithubProxy = ValueNotifier<bool>(true);
  final ValueNotifier<bool> useGoogleFonts = ValueNotifier<bool>(true);
  final ValueNotifier<bool> showTeacherName = ValueNotifier<bool>(true);
  final ValueNotifier<bool> showLocation = ValueNotifier<bool>(true);
  final ValueNotifier<bool> showCourseWeeks = ValueNotifier<bool>(true);
  final ValueNotifier<bool> showWeekend = ValueNotifier<bool>(false);
  final ValueNotifier<bool> showNonCurrentWeekCourses = ValueNotifier<bool>(
    true,
  );
  final ValueNotifier<bool> campusGridView = ValueNotifier<bool>(false);
  final ValueNotifier<bool> autoSampleBalanceOnLogin = ValueNotifier<bool>(
    true,
  );
  final ValueNotifier<bool> forceCaptchaForDownload = ValueNotifier<bool>(
    false,
  );
  final ValueNotifier<bool> enableDockSwitchAnimation = ValueNotifier<bool>(
    true,
  );

  /// 课表日期格式。null 表示跟随系统语言（默认），用户可显式覆盖。
  ///
  /// 默认从 locale 映射而不是硬编码某一国写法：中文系统给 MM/DD/YYYY，
  /// 德语系统给 DD/MM/YYYY，都不需要用户先改一次设置。
  final ValueNotifier<DateDisplayFormat?> dateDisplayFormat =
      ValueNotifier<DateDisplayFormat?>(null);

  /// 学生身份（本科生 / 研究生），决定课表导入入口与校园页功能分区展示范围。
  final ValueNotifier<StudentType> studentType = ValueNotifier<StudentType>(
    StudentType.undergraduate,
  );

  // ── 本地提醒 ──────────────────────────────────────────────────────
  //
  // 提醒的**内容**由 AppConfigProvider 的隐私开关约束（showLocation /
  // showTeacherName），这里只保存提醒自身的开关与时机。默认全部关闭：
  // 请求通知权限属于高打扰动作，不在用户未表达意愿时替他决定。
  final ValueNotifier<bool> reminderEnabled = ValueNotifier<bool>(false);

  /// 是否把 warn/error 级日志落盘。**默认开启**。
  ///
  /// 落盘是崩溃现场唯一的后手——内存缓冲在进程退出后必然丢失，而默认关闭
  /// 的话，崩溃时用户没提前开开关 → 问题依旧无解；需要报障的用户恰恰不会
  /// 去设置里翻诊断开关。留后路的开关等于没解决。
  ///
  /// 历史上曾默认关闭：`AppLogger` 的轮转在**同步突发写入**下会丢日志
  /// （`log()` 同步而 `_rotate()` 异步，实测 400 条仅落盘 30 行）。
  /// 已改为**单写入队列**（同步写只入队、由串行异步消费者串行落盘与轮转），
  /// 并在真机压测验证：200 条 warn 全部落盘，序号 0–199 无缺失。
  ///
  /// 若发现该开关被默认关闭，先读这段历史再改回去——会丢日志的落盘比不落盘
  /// 更糟，它给出「已经记录了」的假象。
  final ValueNotifier<bool> logPersistenceEnabled = ValueNotifier<bool>(true);

  /// 提前量（分钟），可多选。存为升序去重的列表。
  final ValueNotifier<List<int>> reminderLeadMinutes = ValueNotifier<List<int>>(
    const [15],
  );

  /// 免打扰时段。两者同为 null 表示不启用。
  final ValueNotifier<TimeOfDay?> reminderQuietStart =
      ValueNotifier<TimeOfDay?>(null);
  final ValueNotifier<TimeOfDay?> reminderQuietEnd = ValueNotifier<TimeOfDay?>(
    null,
  );

  /// 排期窗口长度（天）。见 [ReminderSettings.defaultWindowDays] 的取值理由。
  final ValueNotifier<int> reminderWindowDays = ValueNotifier<int>(
    ReminderSettings.defaultWindowDays,
  );

  /// 汇总成构建器所需的设置对象，并保持与隐私开关同源。
  ReminderSettings get reminderSettings => ReminderSettings(
    courseReminderEnabled: reminderEnabled.value,
    leadMinutes: reminderLeadMinutes.value,
    quietStart: reminderQuietStart.value,
    quietEnd: reminderQuietEnd.value,
    windowDays: reminderWindowDays.value,
    includeLocation: showLocation.value,
    includeTeacher: showTeacherName.value,
  );

  Future<void> _loadPreferences() async {
    // 逐项校验缓存，避免一个类型不符的旧值中断整个启动流程。
    T? read<T>(String key) {
      final value = _sharedPreferences.get(key);
      return value is T ? value : null;
    }

    List<String>? readStrings(String key) {
      final values = read<List<Object?>>(key);
      if (values == null || values.any((item) => item is! String)) return null;
      return List<String>.from(values);
    }

    T? readEnum<T extends Enum>(String key, List<T> values) {
      final index = read<int>(key);
      if (index == null || index < 0 || index >= values.length) return null;
      return values[index];
    }

    // OHOS 的 setDouble 以 number 存储，整值经平台通道返回时可能是 int。
    // 保持原写入类型，在读取时兼容数字字符串，并按设置页滑块范围校验。
    double? readStyle(String key, {required double min, required double max}) {
      final value = safeDouble(
        _sharedPreferences.get(key),
        fallback: double.nan,
      );
      return value.isFinite && value >= min && value <= max ? value : null;
    }

    final localeString = read<String>(_keyLocale);
    locale.value = localeString != null && !localeString.split('-').contains('')
        ? parseLocale(localeString)
        : null;
    final duration = read<int>(_keyCardSizeAnimationDuration);
    cardSizeAnimationDuration.value = Duration(
      milliseconds: duration != null && duration >= 0 && duration <= 1000
          ? duration
          : 200,
    );
    themeColor.value = Color(
      read<int>(_keyThemeColor) ?? Colors.blueAccent.toARGB32(),
    );
    colorOpacity.value = readStyle(_keyColorOpacity, min: 0.3, max: 1) ?? 0.85;
    courseCardFontSize.value =
        readStyle(_keyCourseCardFontSize, min: 8, max: 20) ?? 14.0;
    showCourseGrid.value = read<bool>(_keyShowCourseGrid) ?? true;
    courseRowHeight.value =
        readStyle(_keyCourseRowHeight, min: 48, max: 120) ?? 72.0;
    backgroundImageOpacity.value =
        readStyle(_keyBackgroundImageOpacity, min: 0.05, max: 0.8) ?? 0.3;
    // Load the saved path immediately to allow early image loading.
    // Existence will be checked later in the Settings UI when needed.
    final savedPath = read<String>(_keyBackgroundImagePath);
    backgroundImagePath.value = savedPath;
    backgroundImageCrop.value = BackgroundCropParams.tryDecode(
      read<String>(_keyBackgroundImageCrop),
    );
    firstLaunchWizardCompleted.value =
        read<bool>(_keyFirstLaunchWizardCompleted) ?? kDebugMode;
    hasUpdateNotification.value =
        read<bool>(_keyHasUpdateNotification) ?? false;
    final savedDockIds = readStrings(_keyVisibleDockIds);
    visibleDockIds.value = savedDockIds == null
        ? List<String>.from(defaultVisibleDockIds)
        : [
            for (final id in savedDockIds)
              if (campusItemIdExists(id)) id,
          ];
    acceptedEulaVersion.value =
        read<int>(_keyAcceptedEulaVersion) ??
        (kDebugMode ? 114514 : 0); //debug mode default 114514, skip eula check
    themeColorMode.value =
        readEnum(_keyThemeColorMode, ThemeColorMode.values) ??
        ThemeColorMode.system;
    themeMode.value =
        readEnum(_keyThemeMode, ThemeMode.values) ?? ThemeMode.system;
    widgetShowTomorrow.value = read<bool>(_keyWidgetShowTomorrow) ?? false;
    widgetColorStyle.value =
        readEnum(_keyWidgetColorStyle, WidgetColorStyle.values) ??
        WidgetColorStyle.colorful;
    widgetDensity.value =
        readEnum(_keyWidgetDensity, WidgetDensity.values) ??
        WidgetDensity.standard;
    usePreviewUpdateSource.value =
        read<bool>(_keyUsePreviewUpdateSource) ?? false;
    useGithubProxy.value = read<bool>(_keyUseGithubProxy) ?? true;
    useGoogleFonts.value = read<bool>(_keyUseGoogleFonts) ?? true;
    showTeacherName.value = read<bool>(_keyShowTeacherName) ?? true;
    showLocation.value = read<bool>(_keyShowLocation) ?? true;
    showCourseWeeks.value = read<bool>(_keyShowCourseWeeks) ?? true;
    showWeekend.value = read<bool>(_keyShowWeekend) ?? false;
    showNonCurrentWeekCourses.value =
        read<bool>(_keyShowNonCurrentWeekCourses) ?? true;
    campusGridView.value = read<bool>(_keyCampusGridView) ?? false;
    autoSampleBalanceOnLogin.value =
        read<bool>(_keyAutoSampleBalanceOnLogin) ?? false;
    forceCaptchaForDownload.value =
        read<bool>(_keyForceCaptchaForDownload) ?? false;
    enableDockSwitchAnimation.value =
        read<bool>(_keyEnablePageTransitionAnimation) ?? true;
    dateDisplayFormat.value = readEnum(
      _keyDateDisplayFormat,
      DateDisplayFormat.values,
    );
    studentType.value =
        readEnum(_keyStudentType, StudentType.values) ??
        StudentType.undergraduate;

    reminderEnabled.value = read<bool>(_keyReminderEnabled) ?? false;
    logPersistenceEnabled.value =
        readLogPersistenceEnabled(_sharedPreferences) ?? false;
    reminderLeadMinutes.value =
        _decodeLeadMinutes(readStrings(_keyReminderLeadMinutes)) ?? const [15];
    reminderQuietStart.value = _decodeTimeOfDay(
      read<int>(_keyReminderQuietStart),
    );
    reminderQuietEnd.value = _decodeTimeOfDay(read<int>(_keyReminderQuietEnd));
    final savedWindowDays = read<int>(_keyReminderWindowDays);
    reminderWindowDays.value =
        savedWindowDays != null &&
            savedWindowDays > 0 &&
            savedWindowDays <= _maxReminderDays
        ? savedWindowDays
        : ReminderSettings.defaultWindowDays;
  }

  /// 「当日分钟数」→ [TimeOfDay]；越界或负值一律视为未设置。
  static TimeOfDay? _decodeTimeOfDay(int? minutes) {
    if (minutes == null || minutes < 0 || minutes >= 24 * 60) return null;
    return TimeOfDay(hour: minutes ~/ 60, minute: minutes % 60);
  }

  static int _encodeTimeOfDay(TimeOfDay? time) =>
      time == null ? -1 : time.hour * 60 + time.minute;

  /// 提前量存为字符串列表（SharedPreferences 无 int 列表），脏值一律丢弃；
  /// 解析不出任何有效值时返回 null，由调用方回退默认。
  static List<int>? _decodeLeadMinutes(List<String>? raw) {
    if (raw == null) return null;
    final values = raw
        .map(int.tryParse)
        .whereType<int>()
        .where(
          (value) =>
              value > 0 && value <= _maxReminderDays * Duration.minutesPerDay,
        )
        .toList();
    return values.isEmpty ? null : values;
  }

  void _addSaveCallback() {
    locale.addListener(() {
      if (locale.value != null) {
        _sharedPreferences.setString(_keyLocale, locale.value!.toLanguageTag());
      } else {
        _sharedPreferences.remove(_keyLocale);
      }
    });
    cardSizeAnimationDuration.addListener(() {
      _sharedPreferences.setInt(
        _keyCardSizeAnimationDuration,
        cardSizeAnimationDuration.value.inMilliseconds,
      );
    });
    themeColor.addListener(() {
      _sharedPreferences.setInt(_keyThemeColor, themeColor.value.toARGB32());
    });
    colorOpacity.addListener(() {
      _sharedPreferences.setDouble(_keyColorOpacity, colorOpacity.value);
    });
    courseCardFontSize.addListener(() {
      _sharedPreferences.setDouble(
        _keyCourseCardFontSize,
        courseCardFontSize.value,
      );
    });
    showCourseGrid.addListener(() {
      _sharedPreferences.setBool(_keyShowCourseGrid, showCourseGrid.value);
    });
    courseRowHeight.addListener(() {
      _sharedPreferences.setDouble(_keyCourseRowHeight, courseRowHeight.value);
    });
    backgroundImageOpacity.addListener(() {
      _sharedPreferences.setDouble(
        _keyBackgroundImageOpacity,
        backgroundImageOpacity.value,
      );
    });
    backgroundImagePath.addListener(() {
      final path = backgroundImagePath.value;
      if (path != null) {
        _sharedPreferences.setString(_keyBackgroundImagePath, path);
      } else {
        _sharedPreferences.remove(_keyBackgroundImagePath);
      }
      if (path == null &&
          themeColorMode.value == ThemeColorMode.backgroundImage) {
        _switchToSystemColor();
      }
    });
    backgroundImageCrop.addListener(() {
      final crop = backgroundImageCrop.value;
      if (crop != null) {
        _sharedPreferences.setString(_keyBackgroundImageCrop, crop.encode());
      } else {
        _sharedPreferences.remove(_keyBackgroundImageCrop);
      }
    });
    firstLaunchWizardCompleted.addListener(() {
      _sharedPreferences.setBool(
        _keyFirstLaunchWizardCompleted,
        firstLaunchWizardCompleted.value,
      );
    });
    hasUpdateNotification.addListener(() {
      _sharedPreferences.setBool(
        _keyHasUpdateNotification,
        hasUpdateNotification.value,
      );
    });
    visibleDockIds.addListener(() {
      _sharedPreferences.setStringList(
        _keyVisibleDockIds,
        visibleDockIds.value,
      );
    });
    acceptedEulaVersion.addListener(() {
      _sharedPreferences.setInt(
        _keyAcceptedEulaVersion,
        acceptedEulaVersion.value,
      );
    });
    themeColorMode.addListener(() {
      _sharedPreferences.setInt(_keyThemeColorMode, themeColorMode.value.index);
    });
    themeMode.addListener(() {
      _sharedPreferences.setInt(_keyThemeMode, themeMode.value.index);
    });
    widgetColorStyle.addListener(() {
      _sharedPreferences.setInt(
        _keyWidgetColorStyle,
        widgetColorStyle.value.index,
      );
    });
    widgetDensity.addListener(() {
      _sharedPreferences.setInt(_keyWidgetDensity, widgetDensity.value.index);
    });
    usePreviewUpdateSource.addListener(() {
      _sharedPreferences.setBool(
        _keyUsePreviewUpdateSource,
        usePreviewUpdateSource.value,
      );
    });
    useGithubProxy.addListener(() {
      _sharedPreferences.setBool(_keyUseGithubProxy, useGithubProxy.value);
    });
    useGoogleFonts.addListener(() {
      _sharedPreferences.setBool(_keyUseGoogleFonts, useGoogleFonts.value);
    });
    showTeacherName.addListener(() {
      _sharedPreferences.setBool(_keyShowTeacherName, showTeacherName.value);
    });
    showLocation.addListener(() {
      _sharedPreferences.setBool(_keyShowLocation, showLocation.value);
    });
    showCourseWeeks.addListener(() {
      _sharedPreferences.setBool(_keyShowCourseWeeks, showCourseWeeks.value);
    });
    showWeekend.addListener(() {
      _sharedPreferences.setBool(_keyShowWeekend, showWeekend.value);
    });
    showNonCurrentWeekCourses.addListener(() {
      _sharedPreferences.setBool(
        _keyShowNonCurrentWeekCourses,
        showNonCurrentWeekCourses.value,
      );
    });
    campusGridView.addListener(() {
      _sharedPreferences.setBool(_keyCampusGridView, campusGridView.value);
    });
    autoSampleBalanceOnLogin.addListener(() {
      _sharedPreferences.setBool(
        _keyAutoSampleBalanceOnLogin,
        autoSampleBalanceOnLogin.value,
      );
    });
    forceCaptchaForDownload.addListener(() {
      _sharedPreferences.setBool(
        _keyForceCaptchaForDownload,
        forceCaptchaForDownload.value,
      );
    });
    enableDockSwitchAnimation.addListener(() {
      _sharedPreferences.setBool(
        _keyEnablePageTransitionAnimation,
        enableDockSwitchAnimation.value,
      );
    });
    studentType.addListener(() {
      _sharedPreferences.setInt(_keyStudentType, studentType.value.index);
    });
    dateDisplayFormat.addListener(() {
      final value = dateDisplayFormat.value;
      if (value == null) {
        _sharedPreferences.remove(_keyDateDisplayFormat);
      } else {
        _sharedPreferences.setInt(_keyDateDisplayFormat, value.index);
      }
    });
    reminderEnabled.addListener(() {
      _sharedPreferences.setBool(_keyReminderEnabled, reminderEnabled.value);
    });
    logPersistenceEnabled.addListener(() {
      _sharedPreferences.setBool(
        _keyLogPersistenceEnabled,
        logPersistenceEnabled.value,
      );
    });
    reminderLeadMinutes.addListener(() {
      _sharedPreferences.setStringList(
        _keyReminderLeadMinutes,
        reminderLeadMinutes.value.map((e) => e.toString()).toList(),
      );
    });
    reminderQuietStart.addListener(() {
      _sharedPreferences.setInt(
        _keyReminderQuietStart,
        _encodeTimeOfDay(reminderQuietStart.value),
      );
    });
    reminderQuietEnd.addListener(() {
      _sharedPreferences.setInt(
        _keyReminderQuietEnd,
        _encodeTimeOfDay(reminderQuietEnd.value),
      );
    });
    reminderWindowDays.addListener(() {
      _sharedPreferences.setInt(
        _keyReminderWindowDays,
        reminderWindowDays.value,
      );
    });
  }

  void resetDockToDefault() {
    visibleDockIds.value = List<String>.from(defaultVisibleDockIds);
  }

  Future<void> clearAll() async {
    await _sharedPreferences.clear();
    await _loadPreferences();
  }

  Future<void> _switchToSystemColor() async {
    themeColorMode.value = ThemeColorMode.system;
    await SystemTheme.accentColor.load();
    themeColor.value = SystemTheme.accentColor.accent;
  }
}
