import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:bugaoshan/injection/injector.dart';
import 'package:bugaoshan/l10n/app_localizations.dart';
import 'package:bugaoshan/models/campus_item_config.dart';
import 'package:bugaoshan/models/student_type.dart';
import 'package:bugaoshan/providers/app_config_provider.dart';
import 'package:bugaoshan/providers/app_info_provider.dart';
import 'package:bugaoshan/providers/scu_auth_provider.dart';
import 'package:bugaoshan/providers/update_provider.dart';
import 'package:bugaoshan/utils/app_log.dart';
import 'package:bugaoshan/utils/platform_utils.dart';
import 'package:bugaoshan/services/widget_update_service.dart';
import 'package:bugaoshan/utils/constants.dart';
import 'package:bugaoshan/widgets/common/auth_scoped_indexed_stack.dart';
import 'package:bugaoshan/widgets/navigation/adaptive_home_dock.dart';
import 'package:bugaoshan/widgets/navigation/duo_chrome.dart';
import 'package:bugaoshan/widgets/navigation/home_dock_symbols.dart';
import 'package:bugaoshan/widgets/navigation/home_dock_insets.dart';
import 'package:bugaoshan/widgets/navigation/home_dock_scope.dart';

class HomePage extends StatefulWidget {
  const HomePage({super.key, this.duoDockOverlay});

  final ValueNotifier<HomeDockOverlayState?>? duoDockOverlay;

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> with WidgetsBindingObserver {
  static const String _tag = 'HomePageState';

  int _currentIndex = 0;
  bool _nativeDock = false;
  String? _duoDockSignature;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _checkForUpdateInBackground();
    // 启动阶段不发起任何认证或登录。
    //
    // 有 token 时 init 已乐观置为 ready，首次业务请求会自行验证；
    // 无 token 时只可能来自首次安装、主动退出登录或清除数据，这三种
    // 场景都不应在启动时自动登录——尤其退出登录，自动补登会撤销用户
    // 刚做出的选择。需要登录的功能由页面入口处按需认证并在失败时引导。
  }

  Future<void> _checkForUpdateInBackground() async {
    try {
      await Future.wait([
        getIt.isReady<AppInfoProvider>(),
        getIt.isReady<UpdateProvider>(),
        getIt.isReady<AppConfigProvider>(),
      ]);
      final updateProvider = getIt<UpdateProvider>();
      // 红点由 UpdateProvider 按渠道与检查结果统一维护（#448），页面只触发一次。
      await updateProvider.checkForUpdateInBackground();
    } catch (e, logStackTrace) {
      AppLog.e(
        _tag,
        '_checkForUpdateInBackground 失败',
        error: e,
        stackTrace: logStackTrace,
      );
    }
  }

  @override
  void dispose() {
    widget.duoDockOverlay?.value = null;
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _updateWidget();
    }
  }

  Future<void> _updateWidget() async {
    if (!kIsWeb &&
        (isOhos || Platform.isAndroid || Platform.isIOS || Platform.isMacOS)) {
      try {
        await getIt<WidgetUpdateService>().updateWidgetData();
      } catch (e, logStackTrace) {
        AppLog.e(_tag, '_updateWidget 失败', error: e, stackTrace: logStackTrace);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return _buildMainScreen();
  }

  Widget _buildMainScreen() {
    final appConfig = getIt<AppConfigProvider>();
    final authProvider = getIt<ScuAuthProvider>();
    final l10n = AppLocalizations.of(context)!;
    final duo = DuoLayoutScope.of(context);
    final duoRailed = duo.hasVerticalRail;

    return ValueListenableBuilder<List<String>>(
      valueListenable: appConfig.visibleDockIds,
      builder: (context, savedIds, _) {
        // dock 中不属于当前学生身份的功能项临时隐藏，
        // 不改动 visibleDockIds 里保存的配置，切回身份后恢复。
        return ValueListenableBuilder<StudentType>(
          valueListenable: appConfig.studentType,
          builder: (context, studentType, _) {
            final visibleIds = [
              for (final id in savedIds)
                if (campusItemVisibleForStudentType(
                  campusItemConfigById(id),
                  studentType,
                ))
                  id,
            ];
            _clampCurrentIndex(visibleIds);

            return ValueListenableBuilder<bool>(
              valueListenable: appConfig.hasUpdateNotification,
              builder: (context, hasUpdate, _) {
                return LayoutBuilder(
                  builder: (context, constraints) {
                    final keyboardVisible =
                        MediaQuery.viewInsetsOf(context).bottom > 0;
                    final isWide = constraints.maxWidth >= 600;
                    final showRail =
                        isWide &&
                        !duoRailed &&
                        !duo.isWidePhone &&
                        visibleIds.length >= 2;
                    final showBar =
                        !duoRailed &&
                        (!isWide || duo.isWidePhone) &&
                        visibleIds.length >= 2 &&
                        (!_nativeDock || !keyboardVisible);
                    final extendBehindDock = showBar && _nativeDock;
                    final showDuoOverlay =
                        duoRailed && visibleIds.length >= 2 && !keyboardVisible;
                    _scheduleDuoDockOverlay(
                      enabled: showDuoOverlay,
                      appConfig: appConfig,
                      hasUpdate: hasUpdate,
                      visibleIds: visibleIds,
                      l10n: l10n,
                    );
                    final pageContent = ListenableBuilder(
                      listenable: Listenable.merge([
                        appConfig.cardSizeAnimationDuration,
                        appConfig.enableDockSwitchAnimation,
                      ]),
                      builder: (context, _) {
                        return HomeDockPageScope(
                          selectedId: visibleIds.isEmpty
                              ? null
                              : visibleIds[_currentIndex.clamp(
                                  0,
                                  visibleIds.length - 1,
                                )],
                          child: AuthScopedIndexedStack(
                            authListenable: authProvider,
                            isAuthenticated: () => authProvider.isLoggedIn,
                            visibleIds: visibleIds,
                            selectedIndex: _currentIndex,
                            duration: appConfig.cardSizeAnimationDuration.value,
                            enableAnimation:
                                appConfig.enableDockSwitchAnimation.value,
                            axis: showRail ? Axis.vertical : Axis.horizontal,
                            pageBuilder: _buildDockPage,
                          ),
                        );
                      },
                    );
                    return Scaffold(
                      extendBody: extendBehindDock,
                      body: Row(
                        children: [
                          // Rail placeholder: always present, hidden via Offstage
                          Offstage(
                            offstage: !showRail,
                            child: showRail
                                ? ValueListenableBuilder<bool>(
                                    valueListenable:
                                        appConfig.enableDockSwitchAnimation,
                                    builder: (context, enableAnimation, _) =>
                                        AdaptiveHomeDock(
                                          axis: Axis.vertical,
                                          reduceMotion: !enableAnimation,
                                          selectedIndex: _currentIndex,
                                          onDestinationSelected: (index) {
                                            setState(
                                              () => _currentIndex = index,
                                            );
                                          },
                                          destinations: visibleIds
                                              .map(
                                                (id) => _buildDockDestination(
                                                  id,
                                                  hasUpdate,
                                                  l10n,
                                                ),
                                              )
                                              .toList(),
                                        ),
                                  )
                                : const SizedBox.shrink(),
                          ),
                          Offstage(
                            offstage: !showRail,
                            child: const VerticalDivider(
                              thickness: 1,
                              width: 1,
                            ),
                          ),
                          // Page content: always at index 2
                          Expanded(
                            child: HomeDockBody(
                              extended: extendBehindDock,
                              child: pageContent,
                            ),
                          ),
                        ],
                      ),
                      bottomNavigationBar: showBar
                          ? ValueListenableBuilder<bool>(
                              valueListenable:
                                  appConfig.enableDockSwitchAnimation,
                              builder: (context, enableAnimation, _) =>
                                  AdaptiveHomeDock(
                                    selectedIndex: _currentIndex,
                                    reduceMotion: !enableAnimation,
                                    moreLabel: l10n.moreFeaturesTitle,
                                    cancelLabel: l10n.cancel,
                                    onNativeModeChanged: (native) {
                                      if (_nativeDock != native) {
                                        setState(() => _nativeDock = native);
                                      }
                                    },
                                    onDestinationSelected: (index) {
                                      setState(() => _currentIndex = index);
                                    },
                                    destinations: visibleIds
                                        .map(
                                          (id) => _buildDockDestination(
                                            id,
                                            hasUpdate,
                                            l10n,
                                          ),
                                        )
                                        .toList(),
                                  ),
                            )
                          : null,
                    );
                  },
                );
              },
            );
          },
        );
      },
    );
  }

  void _scheduleDuoDockOverlay({
    required bool enabled,
    required AppConfigProvider appConfig,
    required bool hasUpdate,
    required List<String> visibleIds,
    required AppLocalizations l10n,
  }) {
    final notifier = widget.duoDockOverlay;
    if (notifier == null) return;
    final signature = [
      enabled,
      visibleIds.join(','),
      _currentIndex,
      hasUpdate,
      appConfig.enableDockSwitchAnimation.value,
      l10n.localeName,
    ].join('|');
    if (_duoDockSignature == signature) return;
    _duoDockSignature = signature;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      HomeDockOverlayState? next;
      if (enabled) {
        next = HomeDockOverlayState(
          destinations: List<HomeDockDestination>.unmodifiable(
            visibleIds.map((id) => _buildDockDestination(id, hasUpdate, l10n)),
          ),
          selectedIndex: _currentIndex,
          onDestinationSelected: _onDockDestinationSelected,
          reduceMotion: !appConfig.enableDockSwitchAnimation.value,
          moreLabel: l10n.moreFeaturesTitle,
          cancelLabel: l10n.cancel,
        );
      }
      notifier.value = next;
    });
  }

  void _onDockDestinationSelected(int index) {
    if (index == _currentIndex) return;
    setState(() => _currentIndex = index);
  }

  Widget _buildDockPage(String id) {
    final page = campusItemConfigById(id).page();
    if (id == dockIdCourse || id == dockIdCampus || id == dockIdProfile) {
      return page;
    }
    // 其余自定义业务入口由外层整页抬起一块 Dock 高度的空间，保留表单与 FAB
    // 的可操作区域，同时屏蔽被 extendBody 注入的底部 padding：若页面自带底栏
    // （如改造前第二课堂的 NavigationBar）或内层滚动组件再消费一次，就会多留出
    // 一整个 Dock 高度的空白 (#376)。已适配的三张主页不走这里，它们把这段
    // 空间放到滚动内容末尾，而非裁短 viewport。
    return Builder(
      builder: (context) => Padding(
        padding: EdgeInsets.only(bottom: HomeDockInsets.bottomOf(context)),
        child: HomeDockInsets.consumed(context: context, child: page),
      ),
    );
  }

  void _clampCurrentIndex(List<String> ids) {
    if (ids.isEmpty) {
      _currentIndex = 0;
    } else if (_currentIndex >= ids.length) {
      _currentIndex = ids.length - 1;
    }
  }

  HomeDockDestination _buildDockDestination(
    String id,
    bool hasUpdate,
    AppLocalizations l10n,
  ) {
    final config = campusItemConfigById(id);
    final symbols = homeDockSymbols(id);
    return HomeDockDestination(
      id: id,
      icon: config.icon,
      selectedIcon: config.selectedIcon,
      label: config.dockLabel(l10n),
      symbol: symbols.normal,
      selectedSymbol: symbols.selected,
      showBadge: id == dockIdProfile && hasUpdate,
      badgeLabel: l10n.newVersionAvailable,
    );
  }
}
