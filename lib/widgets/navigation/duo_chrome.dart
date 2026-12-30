import 'dart:async';
import 'dart:ui' show ImageFilter;

import 'package:bugaoshan/platform/duo_layout.dart';
import 'package:bugaoshan/widgets/navigation/adaptive_home_dock.dart';
import 'package:bugaoshan/widgets/route/router_utils.dart';
import 'package:flutter/material.dart';

/// 根 Navigator 的页面层级快照，用于决定右侧返回圆球与 Home Dock 是否显示。
@immutable
class DuoRouteState {
  const DuoRouteState({this.canPopPage = false, this.isHomeActive = false});

  final bool canPopPage;
  final bool isHomeActive;

  @override
  bool operator ==(Object other) =>
      other is DuoRouteState &&
      other.canPopPage == canPopPage &&
      other.isHomeActive == isHomeActive;

  @override
  int get hashCode => Object.hash(canPopPage, isHomeActive);
}

class DuoRouteObserver extends NavigatorObserver {
  final ValueNotifier<DuoRouteState> state = ValueNotifier(
    const DuoRouteState(),
  );
  final List<Route<dynamic>> _routes = [];
  DuoRouteState _pending = const DuoRouteState();
  bool _scheduled = false;
  bool _disposed = false;

  void _update() {
    final top = _routes.isEmpty ? null : _routes.last;
    final topIsPageRoute = top is PageRoute;
    final pageCount = _routes.whereType<PageRoute<dynamic>>().length;
    final next = DuoRouteState(
      canPopPage: topIsPageRoute && pageCount > 1,
      isHomeActive: _routes.length == 1 && topIsPageRoute,
    );
    if (next == _pending) return;
    _pending = next;
    if (_scheduled) return;
    _scheduled = true;
    // Navigator 初始路由的 didPush 发生在首帧构建中，同步通知会让根
    // ValueListenableBuilder 在构建期 setState；微任务中再更新即可。
    scheduleMicrotask(() {
      _scheduled = false;
      if (_disposed || state.value == _pending) return;
      state.value = _pending;
    });
  }

  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) {
    _routes.add(route);
    _update();
  }

  @override
  void didPop(Route<dynamic> route, Route<dynamic>? previousRoute) {
    _routes.remove(route);
    _update();
  }

  @override
  void didRemove(Route<dynamic> route, Route<dynamic>? previousRoute) {
    _routes.remove(route);
    _update();
  }

  @override
  void didReplace({Route<dynamic>? newRoute, Route<dynamic>? oldRoute}) {
    final index = oldRoute == null ? -1 : _routes.indexOf(oldRoute);
    if (index >= 0 && newRoute != null) {
      _routes[index] = newRoute;
    }
    _update();
  }

  void dispose() {
    _disposed = true;
    state.dispose();
  }
}

/// Home 在 Duo 竖直轨中使用的原生 Dock 数据。
@immutable
class HomeDockOverlayState {
  const HomeDockOverlayState({
    required this.destinations,
    required this.selectedIndex,
    required this.onDestinationSelected,
    required this.reduceMotion,
    required this.moreLabel,
    required this.cancelLabel,
  });

  final List<HomeDockDestination> destinations;
  final int selectedIndex;
  final ValueChanged<int> onDestinationSelected;
  final bool reduceMotion;
  final String moreLabel;
  final String cancelLabel;
}

/// 让页面在 Duo 布局变化（折叠/展开/旋转）时自动重建。
class DuoLayoutScope extends InheritedNotifier<DuoLayout> {
  DuoLayoutScope({super.key, required super.child})
    : super(notifier: DuoLayout.instance);

  static DuoLayoutInfo of(BuildContext context) =>
      context
          .dependOnInheritedWidgetOfExactType<DuoLayoutScope>()
          ?.notifier
          ?.value ??
      DuoLayoutInfo.none;
}

/// 当前路由是否由根层 DuoChrome 显示右侧返回圆球。
///
/// 只认挂在根 Navigator 上的可返回 PageRoute；弹窗与嵌套 Navigator 内的
/// 路由不会显示圆球，不能据此隐藏页面自己的返回控件。
bool duoShowsBackOrbFor(BuildContext context) {
  if (!DuoLayoutScope.of(context).hasVerticalRail ||
      !DuoBackOrbScope.readyOf(context)) {
    return false;
  }
  final route = ModalRoute.of(context);
  return route is PageRoute &&
      !route.isFirst &&
      route.navigator == navigatorKey.currentState;
}

/// 告知页面根层圆球当前是否拥有可绘制槽位。
class DuoBackOrbScope extends InheritedWidget {
  const DuoBackOrbScope({super.key, required this.ready, required super.child});

  final bool ready;

  static bool readyOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<DuoBackOrbScope>()?.ready ??
      false;

  @override
  bool updateShouldNotify(DuoBackOrbScope oldWidget) =>
      oldWidget.ready != ready;
}

/// 页面内部层级的返回动作，由根层 DuoChrome 的右侧圆球消费。
final ValueNotifier<VoidCallback?> duoInternalBack = ValueNotifier(null);

/// 为 Navigator 预留 Duo 竖直栏，同时从 MediaQuery 中消费掉对应安全区，
/// 避免页面内的 SafeArea 重复缩进。
class DuoRailPadding extends StatelessWidget {
  const DuoRailPadding({super.key, required this.info, required this.child});

  final DuoLayoutInfo info;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    if (!info.hasVerticalRail) return child;
    final media = MediaQuery.of(context);
    final rail = info.railWidth;
    final onLeft = info.railOnLeft;
    double consume(double value) => value > rail ? value - rail : 0;
    EdgeInsets trim(EdgeInsets value) => onLeft
        ? value.copyWith(left: consume(value.left))
        : value.copyWith(right: consume(value.right));
    final reduced = media.copyWith(
      size: Size(
        (media.size.width - rail).clamp(0, double.infinity),
        media.size.height,
      ),
      padding: trim(media.padding),
      viewPadding: trim(media.viewPadding),
      systemGestureInsets: trim(media.systemGestureInsets),
    );
    return Padding(
      padding: onLeft
          ? EdgeInsets.only(left: rail)
          : EdgeInsets.only(right: rail),
      child: MediaQuery(data: reduced, child: child),
    );
  }
}

/// 根层 Duo 布局：rail 背景、内容避让、原生 Dock 覆盖层与右侧返回圆球。
class DuoChrome extends StatelessWidget {
  const DuoChrome({
    super.key,
    required this.info,
    required this.routeState,
    required this.dockState,
    required this.child,
  });

  final DuoLayoutInfo info;
  final DuoRouteState routeState;
  final HomeDockOverlayState? dockState;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final routeState = this.routeState;
    final dockState = this.dockState;
    final theme = Theme.of(context);
    final orbRect = info.hasVerticalRail
        ? info.backOrbRect(viewport: MediaQuery.sizeOf(context))
        : null;
    final orbReady = orbRect != null;
    Widget content = child;
    if (info.hasVerticalRail) {
      content = DuoRailPadding(info: info, child: content);
      if (routeState.canPopPage && orbReady) {
        // 自动生成的返回/关闭图标交给右侧圆球；弹窗仍保留自己的控件。
        content = ActionIconTheme(
          data: ActionIconThemeData(
            backButtonIconBuilder: (_) => const SizedBox.shrink(),
            closeButtonIconBuilder: (_) => const SizedBox.shrink(),
          ),
          child: Theme(
            data: theme.copyWith(
              appBarTheme: theme.appBarTheme.copyWith(leadingWidth: 0),
            ),
            child: content,
          ),
        );
      }
    }
    content = DuoLayoutScope(
      child: DuoBackOrbScope(ready: orbReady, child: content),
    );
    if (!info.hasVerticalRail) return content;

    return ValueListenableBuilder<VoidCallback?>(
      valueListenable: duoInternalBack,
      builder: (context, internalBack, _) {
        final showOrb = routeState.canPopPage || internalBack != null;
        return Stack(
          fit: StackFit.expand,
          children: [
            Positioned.fill(
              child: ColoredBox(color: theme.scaffoldBackgroundColor),
            ),
            Positioned.fill(child: content),
            if (routeState.isHomeActive && dockState != null)
              Positioned(
                top: 0,
                bottom: 0,
                left: info.railOnLeft ? 0 : null,
                right: info.railOnLeft ? null : 0,
                width: info.railWidth,
                child: _DuoHomeDock(state: dockState),
              ),
            if (showOrb && orbRect != null)
              Positioned(
                left: orbRect.left,
                top: orbRect.top,
                width: orbRect.width,
                height: orbRect.height,
                child: DuoBackOrb(
                  onPressed: () {
                    if (internalBack != null) {
                      internalBack();
                    } else {
                      navigatorKey.currentState?.maybePop();
                    }
                  },
                ),
              ),
          ],
        );
      },
    );
  }
}

class _DuoHomeDock extends StatelessWidget {
  const _DuoHomeDock({required this.state});

  final HomeDockOverlayState state;

  @override
  Widget build(BuildContext context) => AdaptiveHomeDock(
    key: const ValueKey('duo-home-dock-overlay'),
    overlay: true,
    axis: Axis.vertical,
    selectedIndex: state.selectedIndex,
    reduceMotion: state.reduceMotion,
    onDestinationSelected: state.onDestinationSelected,
    moreLabel: state.moreLabel,
    cancelLabel: state.cancelLabel,
    destinations: state.destinations,
  );
}

/// Duo 竖直栏中的圆形玻璃返回按钮，与系统竖直导航控件槽位对齐。
class DuoBackOrb extends StatelessWidget {
  const DuoBackOrb({super.key, required this.onPressed});

  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final dark = theme.brightness == Brightness.dark;
    final highContrast = MediaQuery.highContrastOf(context);
    final fill = highContrast
        ? theme.colorScheme.surfaceContainerHighest
        : (dark
              ? theme.colorScheme.surfaceContainerHigh.withValues(alpha: 0.74)
              : theme.colorScheme.surface.withValues(alpha: 0.72));
    final border = dark
        ? Colors.white.withValues(alpha: 0.18)
        : Colors.white.withValues(alpha: 0.68);
    final label = MaterialLocalizations.of(context).backButtonTooltip;
    return Semantics(
      button: true,
      enabled: onPressed != null,
      label: label,
      child: DecoratedBox(
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: dark ? 0.32 : 0.12),
              blurRadius: 16,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: ClipOval(
          child: BackdropFilter(
            filter: ImageFilter.blur(sigmaX: 14, sigmaY: 14),
            child: Material(
              color: fill,
              shape: CircleBorder(side: BorderSide(color: border, width: 0.8)),
              clipBehavior: Clip.antiAlias,
              child: InkWell(
                customBorder: const CircleBorder(),
                onTap: onPressed,
                child: Icon(
                  Icons.arrow_back_ios_new_rounded,
                  size: 20,
                  color: theme.colorScheme.onSurface,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
