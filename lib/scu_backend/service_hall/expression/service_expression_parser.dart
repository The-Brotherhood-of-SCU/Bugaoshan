part of 'service_expression.dart';

// 单次扫描：字符串和注释排在前面原样保留，仅转换占位符与已知日期函数。
// 字段值始终通过参数数组传入，不拼接进源码，运行安全由 QuickJS 沙箱保障。
final _token = RegExp(
  r'''"(?:\\.|[^"\\])*"|'(?:\\.|[^'\\])*'|`(?:\\.|[^`\\])*`'''
  r'|//[^\n]*|/\*[\s\S]*?\*/'
  r'|\{p_([A-Za-z0-9_]+)\}(\[0\](?:\.value)?)?(?:\.(includes|indexOf)\s*\()?'
  r'|\{f_([A-Za-z0-9_]+)\}\s*\('
  r'|\bnew\s+Date\s*\(',
);

ServiceExpression? _translate(String expression) {
  if (expression.trim().isEmpty || expression.length > 4096) return null;
  final fields = <String, int>{};
  var unknownFunction = false;
  final source = expression.replaceAllMapped(_token, (match) {
    if (match[1] case final key?) {
      final index = fields.putIfAbsent(key, () => fields.length);
      final field = match[2] == null ? 'v[$index]' : 'first(v[$index])';
      final method = match[3];
      return method == null ? field : '$method($field,';
    }
    if (match[4] case final fn?) {
      if (fn != 'dateDayMinus') unknownFunction = true;
      return 'dateDayMinus(';
    }
    return match[0]!.startsWith('new') ? 'date(' : match[0]!;
  });
  return unknownFunction ? null : ServiceExpression._(source, fields.keys);
}
