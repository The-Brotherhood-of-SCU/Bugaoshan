import 'dart:async';
import 'dart:ui' show PointerDeviceKind;

// 这个库是为了在iOS上使用CupertinoPageTransitionsBuilder，flutter新版已经分离出来了，不要删
// ignore: unnecessary_import
import 'package:flutter/cupertino.dart';

import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'package:bugaoshan/injection/injector.dart';
import 'package:bugaoshan/pages/home_page.dart';
import 'package:bugaoshan/pages/wizard/eula_gate_page.dart';
import 'package:bugaoshan/pages/wizard/wizard_page.dart';
import 'package:bugaoshan/providers/app_config_provider.dart';
import 'package:bugaoshan/services/background_cache_service.dart';
import 'package:bugaoshan/services/reminder/live_activity_coordinator.dart';
import 'package:bugaoshan/services/reminder/reminder_service.dart';
import 'package:bugaoshan/theme.dart';
import 'package:bugaoshan/utils/app_logger.dart';
import 'package:bugaoshan/utils/app_log.dart';
import 'package:bugaoshan/utils/platform_utils.dart';
import 'package:bugaoshan/services/widget_update_service.dart';
import 'package:bugaoshan/platform/duo_layout.dart';
import 'package:bugaoshan/widgets/common/session_expired_listener.dart';
import 'package:bugaoshan/widgets/eula_content.dart';
import 'package:bugaoshan/widgets/navigation/duo_chrome.dart';
import 'package:bugaoshan/widgets/route/mouse_back_handler.dart';
import 'package:bugaoshan/widgets/route/router_utils.dart';
import 'package:system_theme/system_theme.dart';

import 'l10n/app_localizations.dart';

class MyApp extends StatefulWidget {
  const MyApp({super.key});

  @override
  State<MyApp> createState() => _MyAppState();
}

class _MyAppState extends State<MyApp> with WidgetsBindingObserver {
  static const String _tag = 'MyAppState';
  final AppConfigProvider _appConfig = getIt<AppConfigProvider>();
  late final BackgroundCacheService _bgCache = getIt<BackgroundCacheService>();
  late final void Function() _logPersistenceListener;
  final DuoRouteObserver _routeObserver = DuoRouteObserver();
  final ValueNotifier<HomeDockOverlayState?> _dockOverlay =
      ValueNotifier<HomeDockOverlayState?>(null);
  Timer? _duoLayoutRefreshTimer;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    unawaited(DuoLayout.instance.refresh());
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _bgCache.precache();
      unawaited(DuoLayout.instance.refresh());
    });
    _bindLogPersistence();
  }

  /// 按用户开关启停 warn/error 日志落盘。
  ///
  /// 默认开启（`AppConfigProvider.logPersistenceEnabled`）：落盘是崩溃现场的
  /// 唯一后手，默认关闭等于要求用户在出问题前就去设置里翻开关。用户关闭时
  /// 同时清理可能残留的旧文件。
  void _bindLogPersistence() {
    final logger = getIt<AppLogger>();
    final notifier = _appConfig.logPersistenceEnabled;
    void apply(bool enabled) {
      if (kIsWeb) return;
      if (enabled) {
        unawaited(logger.enableFileSink());
      } else {
        unawaited(logger.deletePersistedFiles());
      }
    }

    _logPersistenceListener = () => apply(notifier.value);
    notifier.addListener(_logPersistenceListener);
    // 启动时 initializeLogPersistence 已处理用户显式关闭的清理。
    // 读取失败也会显示为关闭，此时不能误删原有日志。
    if (notifier.value) apply(true);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _duoLayoutRefreshTimer?.cancel();
    _appConfig.logPersistenceEnabled.removeListener(_logPersistenceListener);
    _bgCache.dispose();
    _dockOverlay.dispose();
    _routeObserver.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    super.didChangeAppLifecycleState(state);
    // 应用恢复前台时重新触发排期：处理系统设置中的权限变更以及覆盖时间窗口滚动的更新场景。
    if (state != AppLifecycleState.resumed) return;
    _duoLayoutRefreshTimer?.cancel();
    unawaited(DuoLayout.instance.refresh());
    // 校验异步单例就绪状态（isReadySync）：避免在冷启动或注册未完成的异步间隙中直接调用
    // `getIt<ReminderService>()` 引发 StateError。
    if (getIt.isReadySync<ReminderService>()) {
      unawaited(getIt<ReminderService>().reschedule());
    }
    // 实时活动必须在前台启动，前台唤醒是核心触发节点；同时用于对齐课间与下一节课程的状态转换。
    if (getIt.isReadySync<LiveActivityCoordinator>()) {
      unawaited(getIt<LiveActivityCoordinator>().tick(force: isOhos));
    }
    if (isOhos && getIt.isReadySync<WidgetUpdateService>()) {
      unawaited(
        getIt<WidgetUpdateService>().updateWidgetData(force: true).catchError((
          Object error,
          StackTrace stackTrace,
        ) {
          AppLog.e(_tag, '恢复前台后刷新课表卡片失败', error: error, stackTrace: stackTrace);
        }),
      );
    }
  }

  @override
  void didChangeMetrics() {
    super.didChangeMetrics();
    _duoLayoutRefreshTimer?.cancel();
    _duoLayoutRefreshTimer = Timer(const Duration(milliseconds: 100), () {
      if (mounted) unawaited(DuoLayout.instance.refresh());
    });
  }

  void _clearDockOverlay() {
    if (_dockOverlay.value == null) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _dockOverlay.value = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([
        _appConfig.locale,
        _appConfig.themeColor,
        _appConfig.themeColorMode,
        _appConfig.themeMode,
        _appConfig.useGoogleFonts,
        // 页面转场时长跟随设置变化，需要重建 MaterialApp 使新主题生效
        // （「页面切换动画」开关只控制 Dock 栏切换，不进全局主题）
        _appConfig.cardSizeAnimationDuration,
        DuoLayout.instance,
      ]),
      builder: (context, _) => MaterialApp(
        navigatorKey: navigatorKey,
        navigatorObservers: [_routeObserver],
        locale: _appConfig.locale.value,
        onGenerateTitle: (ctx) => AppLocalizations.of(ctx)!.bugaoshan,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        scrollBehavior: const AppScrollBehavior(),
        theme: _buildTheme(Brightness.light, context),
        darkTheme: _buildTheme(Brightness.dark, context),
        themeMode: _appConfig.themeMode.value,
        builder: (context, child) {
          final scale = MediaQuery.textScalerOf(context).scale(1.0);
          final clamped = scale.clamp(1.0, 2.0);
          return MediaQuery(
            data: MediaQuery.of(context)
                .copyWith(textScaler: TextScaler.linear(clamped)),
            child: ValueListenableBuilder<DuoRouteState>(
              valueListenable: _routeObserver.state,
              builder: (context, routeState, _) =>
                  ValueListenableBuilder<HomeDockOverlayState?>(
                    valueListenable: _dockOverlay,
                    builder: (context, dockState, _) => DuoChrome(
                      info: DuoLayout.instance.value,
                      routeState: routeState,
                      dockState: dockState,
                      child: MouseBackHandler(
                        child: SessionExpiredListener(
                          child: child ?? const SizedBox(),
                        ),
                      ),
                    ),
                  ),
            ),
          );
        },
        home: ValueListenableBuilder<int>(
          valueListenable: _appConfig.acceptedEulaVersion,
          builder: (_, eulaVersion, _) {
            if (eulaVersion < currentEulaVersion) {
              _clearDockOverlay();
              return const EulaGatePage();
            }
            return ValueListenableBuilder<bool>(
              valueListenable: _appConfig.firstLaunchWizardCompleted,
              builder: (_, completed, _) {
                if (!completed) {
                  _clearDockOverlay();
                  return const WizardPage();
                }
                return HomePage(duoDockOverlay: _dockOverlay);
              },
            );
          },
        ),
      ),
    );
  }

  ThemeData _buildTheme(Brightness brightness, BuildContext context) {
    final seedColor = _appConfig.themeColorMode.value == ThemeColorMode.system
        ? SystemTheme.accentColor.accent
        : _appConfig.themeColor.value;
    final textScale = MediaQuery.textScalerOf(context).scale(1.0);
    return buildTheme(
      brightness: brightness,
      seedColor: seedColor,
      useGoogleFonts: _appConfig.useGoogleFonts.value,
      textScale: textScale,
      pageTransitionDuration: _appConfig.cardSizeAnimationDuration.value,
    );
  }
}

/// 全局滚动行为：桌面端允许鼠标左键拖动滚动视图。
///
/// Flutter 默认的 [ScrollBehavior.dragDevices] 不含 [PointerDeviceKind.mouse]，
/// 桌面 / Web 上按住鼠标拖不动任何列表与横向标签条（只能滚轮）。在默认集合
/// 基础上追加鼠标，不手动抄整套——默认值里的 `unknown` 是 Android 无障碍
/// 语音滚动（VoiceAccess）依赖的，漏掉会让 TalkBack 用户滑不动列表，以后
/// Flutter 新增设备类型也不会在这里漏跟。
class AppScrollBehavior extends MaterialScrollBehavior {
  const AppScrollBehavior();

  @override
  Set<PointerDeviceKind> get dragDevices => {
    ...super.dragDevices,
    PointerDeviceKind.mouse,
  };
}
