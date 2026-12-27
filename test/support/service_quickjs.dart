import 'dart:io';

import 'package:bugaoshan/scu_backend/service_hall/expression/service_expression.dart';
import 'package:bugaoshan/scu_backend/service_hall/expression/service_js_engine.dart';
import 'package:flutter_test/flutter_test.dart';

/// 仅在有预编译库时运行原生集成测试。显式指定的库若路径或 ABI 有误，
/// 让插件报错，避免 CI 因构建配置错误而静默跳过。
final bool quickJsEnabled =
    [
      'FLUTTER_QJS_NEXT_TEST_LIB',
      'FLUTTER_QJS_NEXT_LIBRARY',
    ].any((key) => Platform.environment[key]?.isNotEmpty == true) ||
    switch (Platform.operatingSystem) {
      'linux' => File(
        'build/test-lib/libflutter_qjs_next_plugin.so',
      ).existsSync(),
      'macos' => File(
        'build/test-lib/libflutter_qjs_next_plugin.dylib',
      ).existsSync(),
      'windows' => File(
        'build/test-lib/flutter_qjs_next_plugin.dll',
      ).existsSync(),
      _ => false,
    };

const quickJsSkipReason =
    '未提供 QuickJS 测试库，可选运行 dart tool/build_quickjs_test.dart';

void testWithQuickJs(String description, void Function() body) {
  test(description, body, skip: quickJsEnabled ? null : quickJsSkipReason);
}

void testWidgetsWithQuickJs(String description, WidgetTesterCallback body) {
  testWidgets(description, body, skip: !quickJsEnabled);
}

bool? evalServiceShowHideExpression(
  String expression,
  Object? Function(String) read,
) {
  final predicate = ServiceExpression.parse(expression);
  if (predicate == null) return null;
  final engine = ServiceJsEngine();
  try {
    return engine.evaluate(predicate, read);
  } finally {
    engine.dispose();
  }
}
