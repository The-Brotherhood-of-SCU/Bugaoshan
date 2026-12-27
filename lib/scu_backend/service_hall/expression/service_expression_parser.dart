part of 'service_expression.dart';

// 逐个接受学校表达式中的词元。只输出固定运算符、重新编码的字面量和
// 位置参数，连短路分支也要完整扫描。运算优先级、短路、类型转换由 JS 处理。
final _operand = RegExp(
  r'''\{p_([A-Za-z0-9_]+)\}(\[0\](?:\.value)?)?(?:\.(includes|indexOf)\s*\()?'''
  r'''|'([^'\\\r\n]*)'|"([^"\\\r\n]*)"'''
  r'|true|false|(?:0|[1-9]\d*)(?:\.\d+)?'
  r'|(?:Number|new\s+Date|\{f_dateDayMinus\})\s*\('
  r'|[(!+-]',
);
final _operator = RegExp(r'===?|!==?|<=|>=|&&|\|\||[<>+*/%,)-]|\.length');
final _space = RegExp(r'\s+');

ServiceExpression? _translate(String expression) {
  if (expression.isEmpty || expression.length > 4096) return null;
  final fields = <String, int>{};
  final output = <String>[];
  // 每层括号尚需的逗号数，只有 dateDayMinus 接受两个参数。
  final commas = <int>[];
  var operand = true;
  var offset = 0;
  while (offset < expression.length) {
    offset = _space.matchAsPrefix(expression, offset)?.end ?? offset;
    if (offset == expression.length) break;
    if (output.length >= 256 || commas.length > 32) return null;
    final match = (operand ? _operand : _operator).matchAsPrefix(
      expression,
      offset,
    );
    if (match == null) return null;
    offset = match.end;
    final token = match[0]!;

    if (!operand) {
      if (token == ')') {
        if (commas.isEmpty || commas.removeLast() != 0) return null;
      } else if (token != '.length') {
        if (token == ',') {
          if (commas.isEmpty || commas.last != 1) return null;
          commas.last = 0;
        }
        operand = true;
      }
      output.add(token);
      continue;
    }

    if (match[1] case final key?) {
      final index = fields.putIfAbsent(key, () => fields.length);
      final field = match[2] == null ? 'v[$index]' : 'first(v[$index])';
      if (match[3] case final method?) {
        output.add('$method($field,');
        commas.add(0);
        continue;
      }
      output.add(field);
    } else if (match[4] != null || match[5] != null) {
      output.add(jsonEncode(match[4] ?? match[5]));
    } else if (token.endsWith('(')) {
      final two = token.startsWith('{f_dateDayMinus}');
      commas.add(two ? 1 : 0);
      output.add(
        two
            ? 'dateDayMinus('
            : token.startsWith('new')
            ? 'date('
            : token,
      );
      continue;
    } else {
      output.add(token);
      if (token == '!' || token == '+' || token == '-') continue;
    }
    operand = false;
  }
  if (operand || commas.isNotEmpty) return null;
  return ServiceExpression._(output.join(' '), fields.keys);
}
