import 'dart:convert';

part 'service_expression_parser.dart';

/// 只允许由白名单转换器构造。JS 源码不包含字段名或表单值。
final class ServiceExpression {
  final String source;
  final List<String> fields;

  ServiceExpression._(this.source, Iterable<String> fields)
    : fields = List.unmodifiable(fields);

  static ServiceExpression? parse(String expression) => _translate(expression);

  List<Object> arguments(Object? Function(String) read) => [
    for (final key in fields) _argument(read(key)),
  ];

  // 只允许标量和选择项越过 FFI 边界，绝不传递文件、对象或 Dart 回调。
  Object _argument(Object? value) => switch (value) {
    null => '',
    String() || num() || bool() => value,
    DateTime() => value.toIso8601String(),
    Iterable<String>() => value.toList(growable: false),
    _ => throw UnsupportedError('不支持的表单规则参数'),
  };
}
