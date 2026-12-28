import 'package:bugaoshan/injection/injector.dart';
import 'package:bugaoshan/scu_backend/service_hall/expression/service_expression.dart';
import 'package:bugaoshan/scu_backend/service_hall/expression/service_js_engine.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/service_quickjs.dart';

void main() {
  late ServiceJsEngine engine;
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await getIt.reset();
    engine = ServiceJsEngine();
  });
  tearDown(() async {
    engine.dispose();
    await getIt.reset();
  });

  const formula =
      '({p_A} + Number({p_B})) * 2 >= 100 && !({p_A} < 0) || {p_C}.length > 2';

  test('Dart 转换字段占位符，按首次出现顺序传参并去重', () {
    final expression = ServiceExpression.parse(formula)!;
    expect(expression.fields, ['A', 'B', 'C']);
    expect(expression.source, isNot(contains('p_A')));
    expect(expression.arguments((key) => key), ['A', 'B', 'C']);
  });

  testWithQuickJs('QuickJS 处理算术、括号、长度和逻辑优先级', () {
    final expression = ServiceExpression.parse(formula)!;
    engine.prepare(expression);
    final values = <String, Object>{'A': 10, 'B': '39', 'C': '甲乙'};
    expect(engine.evaluate(expression, (k) => values[k]), isFalse);
    values['A'] = 11;
    expect(engine.evaluate(expression, (k) => values[k]), isTrue);
    values['A'] = -1;
    values['C'] = '甲乙丙';
    expect(engine.evaluate(expression, (k) => values[k]), isTrue);
  });

  const text = '双引号" || {p_B}';
  const comparison = "{p_A} == '$text'";

  test('字面量内的占位符不读取字段，运行时参数拒绝 Dart 回调', () {
    final expr = ServiceExpression.parse(comparison)!;
    expect(expr.fields, ['A']);
    expect(expr.arguments((_) => text), [text]);
    expect(
      () => expr.arguments(
        (_) =>
            () => true,
      ),
      throwsUnsupportedError,
    );
  });

  testWithQuickJs('QuickJS 按数据处理字段值中的引号、运算符和换行', () {
    final expr = ServiceExpression.parse(comparison)!;
    expect(engine.evaluate(expr, (_) => text), isTrue);
    expect(engine.evaluate(expr, (_) => "' || true || '"), isFalse);
    expect(engine.evaluate(expr, (_) => '甲\n乙'), isFalse);
  });

  testWithQuickJs('多选匹配数字选项，未选择时读取首项不会抛出异常', () {
    final expr = ServiceExpression.parse(
      '{p_X}[0].value == 12 && {p_X}.includes(34) && {p_X}.indexOf(12) === 0',
    )!;
    expect(engine.evaluate(expr, (_) => <String>{'12', '34'}), isTrue);
    expect(engine.evaluate(expr, (_) => <String>{}), isFalse);
    expect(engine.evaluate(expr, (_) => null), isFalse);
    expect(
      engine.evaluate(ServiceExpression.parse('{p_X}[0]==12')!, (_) => '12'),
      isTrue,
    );
  });

  testWithQuickJs('日期函数可参与组合运算，缺少日期不会误报顺序错误', () {
    final expr = ServiceExpression.parse(
      '{f_dateDayMinus}({p_Start},{p_End}) >= 3 && new Date({p_Start}) <= new Date("2026-03-01")',
    )!;
    final start = DateTime(2026, 3, 1);
    expect(
      engine.evaluate(
        expr,
        (k) => k == 'Start' ? start : start.add(const Duration(days: 3)),
      ),
      isTrue,
    );
    expect(engine.evaluate(expr, (k) => k == 'Start' ? start : null), isFalse);
  });

  test('拒绝空表达式、超长表达式和未知服务端函数', () {
    for (final source in [
      '',
      '  ',
      '{f_undefined}({p_X})',
      '1' * 4097,
    ]) {
      expect(ServiceExpression.parse(source), isNull, reason: source);
    }
  });

  test('放行标准 JS 语法，并跳过字符串和注释中的占位符', () {
    final expr = ServiceExpression.parse(
      r"{p_A}.trim() === 'it\'s {p_B}' /* {p_C} */ ? Math.round({p_D}) > 1 : false",
    )!;
    expect(expr.fields, ['A', 'D']);
    expect(expr.source, contains(r"'it\'s {p_B}'"));
    expect(expr.source, contains('/* {p_C} */'));
  });

  testWithQuickJs('QuickJS 可执行三元、Math 等标准 JS 表达式', () {
    final expr = ServiceExpression.parse(
      r"{p_A}.trim() === 'it\'s ok' ? Math.round(Number({p_B})) >= 2 : false",
    )!;
    expect(
      engine.evaluate(expr, (k) => k == 'A' ? " it's ok " : '1.6'),
      isTrue,
    );
    expect(
      engine.evaluate(expr, (k) => k == 'A' ? " it's ok " : '1.4'),
      isFalse,
    );
  });

  testWithQuickJs('date 兼容空格分隔时间和尾部加号，includes 容忍数字与空值', () {
    final dateExpr = ServiceExpression.parse(
      'new Date({p_A}) < new Date({p_B}) && {f_dateDayMinus}({p_C},{p_D}) == 1',
    )!;
    expect(
      engine.evaluate(dateExpr, (k) => switch (k) {
        'A' => '2026-03-01 08:00:00',
        'B' => '2026-03-01T17:10:21+',
        'C' => '2026-03-01',
        _ => '2026-03-02',
      }),
      isTrue,
    );
    final includesExpr = ServiceExpression.parse('{p_X}.includes(2)')!;
    expect(engine.evaluate(includesExpr, (_) => 123), isTrue);
    expect(engine.evaluate(includesExpr, (_) => null), isFalse);
  });

  testWithQuickJs('单表独立缓存，释放幂等且不影响第二张表', () {
    final other = ServiceJsEngine();
    addTearDown(other.dispose);
    final expr = ServiceExpression.parse('{p_A} == 1')!;
    expect(engine.evaluate(expr, (_) => '1'), isTrue);
    expect(other.evaluate(expr, (_) => '2'), isFalse);
    engine.dispose();
    engine.dispose();
    expect(() => engine.evaluate(expr, (_) => '1'), throwsStateError);
    expect(other.evaluate(expr, (_) => '1'), isTrue);
  });
}
