import 'package:flutter/widgets.dart';

/// 标记录 Home dock 当前选中的页面 id。
///
/// 隐藏中的 dock 页仍保留在 IndexedStack 中，内部返回注册需要据此停用。
class HomeDockPageScope extends InheritedWidget {
  const HomeDockPageScope({
    super.key,
    required this.selectedId,
    required super.child,
  });

  final String? selectedId;

  static String? selectedIdOf(BuildContext context) => context
      .dependOnInheritedWidgetOfExactType<HomeDockPageScope>()
      ?.selectedId;

  @override
  bool updateShouldNotify(HomeDockPageScope oldWidget) =>
      oldWidget.selectedId != selectedId;
}
