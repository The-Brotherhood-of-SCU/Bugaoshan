/// ShowHide 插件规则模型。
///
/// 从 `service_plugin_models.dart` 拆分而来。语义说明（对照 350/337/357
/// 实表校准）：按条件顺序求值，**所有**命中条件的动作按顺序应用（后者覆盖
/// 前者的同字段设置）。"默认 true" 条件通常在最前给出基准状态。
library;

import 'package:bugaoshan/utils/json_values.dart';

import '../../expression/service_expression.dart';

/// ShowHide 插件的一个条件（`attr.data.conditions[i]`）。
class ServiceShowHideCondition {
  final String name;
  final String expression;
  final String key;

  final ServiceExpression? predicate;

  ServiceShowHideCondition({
    required this.name,
    required this.expression,
    required this.key,
  }) : predicate = ServiceExpression.parse(expression);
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
/// 表达式由 [ServiceExpression] 转换。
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
