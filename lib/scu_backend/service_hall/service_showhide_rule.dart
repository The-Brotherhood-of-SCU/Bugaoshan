/// ShowHide 插件规则模型与表达式求值。
///
/// 从 `service_plugin_models.dart` 拆分而来。语义说明（对照 350/337/357
/// 实表校准）：按条件顺序求值，**所有**命中条件的动作按顺序应用（后者覆盖
/// 前者的同字段设置）。"默认 true" 条件通常在最前给出基准状态。
library;

import 'package:bugaoshan/utils/json_values.dart';

/// ShowHide 插件的一个条件（`attr.data.conditions[i]`）。
class ServiceShowHideCondition {
  final String name;
  final String expression;
  final String key;

  final ServicePredicate? predicate;

  ServiceShowHideCondition({
    required this.name,
    required this.expression,
    required this.key,
  }) : predicate = compileServiceExpression(expression);
}

/// ShowHide 条件命中后的动作（`attr.data.controls[i].setInfo`）。
class ServiceShowHideControl {
  /// 目标字段是否显示（isShow: 1 → 显示，0 → 隐藏；null → 不动）。
  final bool? isShow;

  /// 目标字段是否必填（isRequired: 1 → 必填，0/2 → 非必填；null → 不动）。
  final bool? isRequired;

  /// 隐藏时是否清空值（isEmpty: 1 → 清空）。
  final bool clearWhenHidden;

  /// 作用目标字段 key 列表。
  final List<String> targets;

  const ServiceShowHideControl({
    this.isShow,
    this.isRequired,
    this.clearWhenHidden = false,
    this.targets = const [],
  });
}

/// ShowHide 插件的完整规则：有序条件 + conkey → 动作。
///
/// 表达式支持形态见 [evalServiceShowHideExpression]。
class ServiceShowHideRule {
  final List<ServiceShowHideCondition> conditions;
  final Map<String, List<ServiceShowHideControl>> controls;

  const ServiceShowHideRule({required this.conditions, required this.controls});

  /// 从 ShowHide 插件的 attr.data 解析；结构不符时返回 null。
  static ServiceShowHideRule? tryParse(Map<String, dynamic> attrData) {
    final rawConds = attrData['conditions'];
    final rawControls = attrData['controls'];
    if (rawConds == null || rawControls == null) return null;

    // conditions 可能是 List 或 Map（{"0": {...}, "1": {...}}）
    final conditions = <ServiceShowHideCondition>[];
    void addCond(dynamic key, dynamic v) {
      if (v is! Map) return;
      conditions.add(
        ServiceShowHideCondition(
          key: key.toString(),
          name: v['name']?.toString() ?? '',
          expression: v['expression']?.toString() ?? '',
        ),
      );
    }

    if (rawConds is List) {
      for (var i = 0; i < rawConds.length; i++) {
        addCond(i, rawConds[i]);
      }
    } else if (rawConds is Map) {
      for (final e in rawConds.entries) {
        addCond(e.key, e.value);
      }
    }
    if (conditions.isEmpty) return null;

    final controls = <String, List<ServiceShowHideControl>>{};
    if (rawControls is List) {
      for (final c in rawControls) {
        if (c is! Map) continue;
        final conkey = c['conkey']?.toString();
        final setInfo = c['setInfo'];
        if (conkey == null || setInfo is! Map) continue;
        (controls[conkey] ??= []).add(_parseControl(setInfo));
      }
    }
    return ServiceShowHideRule(conditions: conditions, controls: controls);
  }

  static ServiceShowHideControl _parseControl(Map<dynamic, dynamic> setInfo) {
    final isShow = safeInt(setInfo['isShow'], fallback: -1);
    final isRequired = safeInt(setInfo['isRequired'], fallback: -1);
    final isEmpty = safeInt(setInfo['isEmpty'], fallback: 0);
    final rawPlugins = setInfo['plugins'];
    final targets = rawPlugins is List
        ? rawPlugins.map((e) => e.toString()).toList(growable: false)
        : const <String>[];
    return ServiceShowHideControl(
      isShow: isShow == -1 ? null : isShow == 1,
      isRequired: isRequired == -1 ? null : isRequired == 1,
      clearWhenHidden: isEmpty == 1,
      targets: targets,
    );
  }
}

/// 求值 ShowHide 条件表达式。返回 null 表示形态未支持（按不命中处理，
/// "默认 true" 基准条件总是可求值，因此字段不会卡在未知状态）。
///
/// 已支持形态（全部来自 4 个实表的 conditions）：
/// - `true` / `false`
/// - `{p_K}==v` / `{p_K}!=v`（v 为数字或 '字符串'，宽松比较）
/// - `{p_K}.indexOf(v)!==-1` / `==-1`（包含 / 不包含）
/// - `{p_K}[0].value==v` / `{p_K}[0]==v`（SelectV2 数组取值，!=同理）
/// - `new Date({p_K}) <= new Date('yyyy-MM-dd')`（及 <, >, >=）
/// - `{p_K}.includes('s')`、`{p_K}==''` / `!=''`
/// - `A||B` 复合（356 的审批意见判断用到）
bool? evalServiceShowHideExpression(
  String expression,
  Object? Function(String key) valueOf,
) {
  return compileServiceExpression(expression)?.call(valueOf);
}

typedef ServicePredicate = bool? Function(Object? Function(String key) valueOf);

// 引号内的 &&、|| 属于字面量。仅识别下列形式，不执行服务端脚本。
final _tokens = RegExp(r''''[^']*'|"[^"]*"|&&|\|\|''');
const _literal = r"""('[^']*'|"[^"]*"|-?\d+(?:\.\d+)?)""";
const _field = r'^\{p_([A-Za-z0-9_]+)\}';
final _comparison = RegExp(
  _field + r'(\[0\](?:\.value)?)?\s*(==|!=)\s*' + _literal + r'$',
);
final _contains = RegExp(
  _field +
      r'\.(indexOf|includes)\(\s*' +
      _literal +
      r'\s*\)(?:\s*(!==?|===?)\s*-1)?$',
);
final _dateComparison = RegExp(
  r"^new Date\(\{p_([A-Za-z0-9_]+)\}\)\s*(<=|>=|<|>)\s*new Date\('([^']+)'\)$",
);

/// 先检查所有分支，再按 ||、&& 的优先级求值。语法不支持与字段尚未填写分开处理。
ServicePredicate? compileServiceExpression(String expression) {
  final groups = <List<ServicePredicate>>[[]];
  var start = 0;
  for (final token in _tokens.allMatches(expression)) {
    final op = token[0];
    if (op != '&&' && op != '||') continue;
    final predicate = _compileTerm(
      expression.substring(start, token.start).trim(),
    );
    if (predicate == null) return null;
    groups.last.add(predicate);
    if (op == '||') groups.add([]);
    start = token.end;
  }
  final last = _compileTerm(expression.substring(start).trim());
  if (last == null) return null;
  groups.last.add(last);
  if (groups.length == 1 && groups.single.length == 1) return last;
  return (valueOf) {
    for (final group in groups) {
      var hit = true;
      for (final predicate in group) {
        final result = predicate(valueOf);
        if (result == null) return null;
        if (!result) {
          hit = false;
          break;
        }
      }
      if (hit) return true;
    }
    return false;
  };
}

String _unquote(String s) =>
    s.startsWith("'") || s.startsWith('"') ? s.substring(1, s.length - 1) : s;

String _norm(Object? value) =>
    value is DateTime ? value.toIso8601String() : safeString(value).trim();

ServicePredicate? _compileTerm(String expr) {
  if (expr == 'true') return (_) => true;
  if (expr == 'false') return (_) => false;
  final comparison = _comparison.firstMatch(expr);
  if (comparison != null) {
    final key = comparison[1]!;
    final first = comparison[2] != null;
    final equal = comparison[3] == '==';
    final target = _unquote(comparison[4]!);
    return (valueOf) {
      final raw = valueOf(key);
      final value = first && raw is Iterable ? raw.firstOrNull : raw;
      return (_norm(value) == target) == equal;
    };
  }

  final contains = _contains.firstMatch(expr);
  if (contains != null) {
    final key = contains[1]!;
    final indexOf = contains[2] == 'indexOf';
    final needle = _unquote(contains[3]!);
    final operator = contains[4];
    if (indexOf != (operator != null)) return null;
    final positive = operator == null || operator.startsWith('!');
    return (valueOf) {
      final value = valueOf(key);
      final hit = value is Iterable
          ? value.contains(needle)
          : _norm(value).contains(needle);
      return hit == positive;
    };
  }

  final date = _dateComparison.firstMatch(expr);
  if (date == null) return null;
  final key = date[1]!;
  final op = date[2]!;
  final limit = DateTime.tryParse(date[3]!);
  if (limit == null) return null;
  return (valueOf) {
    final value = parseServiceDateTime(valueOf(key));
    if (value == null) return null;
    final cmp = value.compareTo(limit);
    return switch (op) {
      '<=' => cmp <= 0,
      '>=' => cmp >= 0,
      '<' => cmp < 0,
      '>' => cmp > 0,
      _ => null,
    };
  };
}

/// 宽松解析服务端日期（'2026-08-10'、'2026-08-10T17:10:21+' 等）。
DateTime? parseServiceDateTime(Object? raw) {
  if (raw == null) return null;
  if (raw is DateTime) return raw;
  var s = raw.toString().trim();
  if (s.isEmpty) return null;
  // 截断的时区标记（'2026-08-10T17:10:21+'）→ 去掉尾部非日期内容
  final m = RegExp(r'^(\d{4}-\d{2}-\d{2})(?:[T ](\d{2}:\d{2}(?::\d{2})?))?')
      .firstMatch(s);
  if (m == null) return null;
  s = m.group(2) != null ? '${m.group(1)}T${m.group(2)}' : m.group(1)!;
  return DateTime.tryParse(s);
}
