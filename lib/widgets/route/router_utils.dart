import 'dart:async';

import 'package:flutter/material.dart';
import 'package:bugaoshan/theme_shape.dart';

import 'popup_context.dart';

final GlobalKey<NavigatorState> navigatorKey = GlobalKey<NavigatorState>();

/// 根 Navigator 的 BuildContext；Navigator 尚未挂载时为 null。
///
/// 与 [logicRootContext] 的区别是**不做强制非空断言**。
/// 供「允许降级运行」的路径使用（如纯单测环境、App 启动早期）：
/// 拿不到 context 时应退回到默认文案，而不是抛 TypeError 中断业务流程。
BuildContext? get maybeLogicRootContext => navigatorKey.currentContext;

BuildContext get logicRootContext => navigatorKey.currentContext!;
const bool _showCloseButton = false;

Future popupContent(
  Widget child,
  double width, {
  double? height,
  BuildContext? context,
  bool useFragment = true,
  bool adaptiveHeight = false,
}) {
  final widget = SizedBox(
    width: width,
    height: height,
    child: useFragment ? Fragment(child: child) : child,
  );
  final context0 = context ?? logicRootContext;
  return showDialog(
    context: context0,
    barrierDismissible: true,
    useRootNavigator: false,
    builder: (dialogContext) {
      return PopupContext(
        isInPopup: true,
        isCurrent: ModalRoute.isCurrentOf(dialogContext) ?? true,
        child: Dialog(
          backgroundColor: Colors.transparent,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppShapes.largeIncreased),
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(AppShapes.largeIncreased),
            child: Container(
              color: DialogTheme.of(context0).backgroundColor,
              child: Stack(
                children: [
                  widget,
                  if (_showCloseButton)
                    Positioned(
                      top: 4,
                      right: 4,
                      child: IconButton(
                        icon: Icon(Icons.close),
                        onPressed: () => Navigator.of(context0).pop(),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      );
    },
  );
}

enum ScreenSizeType { landscape, bigPortrait, smallPortrait }

ScreenSizeType getScreenSizeType(MediaQueryData mediaQuery) {
  var width = mediaQuery.size.width;
  final height = mediaQuery.size.height;
  bool isLandscape = mediaQuery.orientation == Orientation.landscape;
  if (isLandscape) {
    return ScreenSizeType.landscape;
  }
  bool isBigScreen = (width > 600 && height > 600);
  if (isBigScreen) {
    return ScreenSizeType.bigPortrait;
  }
  return ScreenSizeType.smallPortrait;
}

Future<dynamic> popupOrNavigate(
  BuildContext context,
  Widget page, {
  bool adaptiveHeight = false,
  bool useFragment = true,
}) async {
  // 检查是否已经在弹窗内
  final popupContext = PopupContext.of(context);
  final bool isInPopup = popupContext?.isInPopup ?? false;

  final mediaQuery = MediaQuery.of(context);
  final screenSizeType = getScreenSizeType(mediaQuery);

  // 如果已经在弹窗内，直接导航而不是再弹窗
  if (isInPopup) {
    unawaited(
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (builder) {
            return page;
          },
        ),
      ),
    );
    return;
  }

  if (screenSizeType == ScreenSizeType.landscape ||
      screenSizeType == ScreenSizeType.bigPortrait) {
    // 宽屏用悬浮弹层；折叠到直板屏大小时，弹层在同一路由内热切换为全屏页，
    // 保留内部 Fragment 导航栈，避免折叠后仍残留异常悬浮的二级菜单。
    return await _adaptivePopupContent(context, page, useFragment: useFragment);
  }
  return await Navigator.push(
    context,
    MaterialPageRoute(
      builder: (builder) {
        return page;
      },
    ),
  );
}

/// 折叠屏热切换弹层：
/// - 横屏 / 大屏竖屏：居中悬浮对话框（横屏 1/2 宽、竖屏 2/3 宽高）；
/// - 折叠到小屏竖屏：当前弹层直接铺满为全屏页面。
///
/// 始终使用同一棵子树（Center → SizedBox → Material → 内容），只随
/// [MediaQuery] 尺寸变化调整约束与外观，因此内部 Navigator 的二级页面状态
/// 不会在折叠/展开时丢失。
Future<dynamic> _adaptivePopupContent(
  BuildContext context,
  Widget child, {
  bool useFragment = true,
}) {
  return showDialog(
    context: context,
    barrierDismissible: true,
    useRootNavigator: false,
    useSafeArea: false,
    builder: (dialogContext) {
      final mediaQuery = MediaQuery.of(dialogContext);
      final screenSizeType = getScreenSizeType(mediaQuery);
      final bool fullScreen = screenSizeType == ScreenSizeType.smallPortrait;
      final double dialogWidth = screenSizeType == ScreenSizeType.landscape
          ? mediaQuery.size.width / 2
          : mediaQuery.size.width * 2 / 3;
      final double dialogHeight = screenSizeType == ScreenSizeType.landscape
          ? mediaQuery.size.height - 48
          : mediaQuery.size.height * 2 / 3;
      final Widget content = useFragment ? Fragment(child: child) : child;
      final theme = Theme.of(dialogContext);
      final backgroundColor = fullScreen
          ? theme.scaffoldBackgroundColor
          : DialogTheme.of(dialogContext).backgroundColor ??
                theme.colorScheme.surface;

      return PopupContext(
        isInPopup: true,
        isCurrent: ModalRoute.isCurrentOf(dialogContext) ?? true,
        child: SafeArea(
          top: !fullScreen,
          bottom: !fullScreen,
          left: !fullScreen,
          right: !fullScreen,
          child: Dialog(
            backgroundColor: backgroundColor,
            insetPadding: fullScreen ? EdgeInsets.zero : null,
            shape: RoundedRectangleBorder(
              borderRadius: fullScreen
                  ? BorderRadius.zero
                  : BorderRadius.circular(AppShapes.largeIncreased),
            ),
            clipBehavior: Clip.antiAlias,
            child: SizedBox(
              width: fullScreen ? mediaQuery.size.width : dialogWidth,
              height: fullScreen ? mediaQuery.size.height : dialogHeight,
              child: content,
            ),
          ),
        ),
      );
    },
  );
}

class Fragment extends StatelessWidget {
  final Widget child;
  final String root;

  const Fragment({required this.child, this.root = "/", super.key});

  @override
  Widget build(BuildContext context) {
    return Navigator(
      initialRoute: root,
      onGenerateRoute: (RouteSettings settings) {
        WidgetBuilder builder;
        builder = (context) => child;
        return MaterialPageRoute(builder: builder);
      },
    );
  }
}
