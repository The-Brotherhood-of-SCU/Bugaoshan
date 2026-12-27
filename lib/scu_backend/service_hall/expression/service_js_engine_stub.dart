import 'service_expression.dart';

/// 无 FFI 的平台仍可打开无脚本表单，有表达式时交由学校网页办理。
final class ServiceJsEngine {
  Never prepare(ServiceExpression expression) =>
      throw UnsupportedError('当前平台无 QuickJS');
  Never evaluate(ServiceExpression expression, Object? Function(String) read) =>
      prepare(expression);
  void dispose() {}
}
