import 'package:flutter/material.dart';

class PopupContext extends InheritedWidget {
  final bool isInPopup;

  /// 弹窗内的 Navigator 只能看到自己的路由，需要单独传递外层弹窗的前台状态。
  final bool isCurrent;

  const PopupContext({
    super.key,
    required this.isInPopup,
    this.isCurrent = true,
    required super.child,
  });

  static PopupContext? of(BuildContext context) {
    return context.dependOnInheritedWidgetOfExactType<PopupContext>();
  }

  @override
  bool updateShouldNotify(PopupContext oldWidget) {
    return isInPopup != oldWidget.isInPopup || isCurrent != oldWidget.isCurrent;
  }
}
