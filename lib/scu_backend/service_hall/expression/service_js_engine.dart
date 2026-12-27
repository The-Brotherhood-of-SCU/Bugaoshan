import 'package:flutter_qjs_next/flutter_qjs_next.dart';

import 'service_expression.dart';

part 'service_js_functions.dart';

/// 同步调用保持一次字段变动中的显隐、清空和校验一致。每张表独立编译、释放。
final class ServiceJsEngine {
  QuickJsRuntime? _runtime;
  final _functions = <ServiceExpression, JsInvokable>{};
  bool _disposed = false;

  void prepare(ServiceExpression expression) {
    if (_disposed) throw StateError('表单已关闭');
    if (_functions.containsKey(expression)) return;
    if (_functions.length >= 256) throw UnsupportedError('表单规则过多');
    if (_runtime == null) {
      _runtime = createJsRuntime(
        callTimeout: const Duration(milliseconds: 10),
        memoryLimit: 8 * 1024 * 1024,
        webApis: const JsWebApis.none(),
        autoExecutePendingJobs: false,
      );
      _runtime!.eval(_helpers);
    }
    final source = expression.source;
    _functions[expression] =
        _runtime!.eval('"use strict"; (v) => !!($source)') as JsInvokable;
  }

  bool evaluate(ServiceExpression expression, Object? Function(String) read) {
    prepare(expression);
    return _functions[expression]!.invoke([expression.arguments(read)]) as bool;
  }

  void dispose() {
    if (_disposed) return;
    _disposed = true;
    for (final function in _functions.values) {
      function.dispose();
    }
    _functions.clear();
    _runtime?.dispose();
    _runtime = null;
  }
}
