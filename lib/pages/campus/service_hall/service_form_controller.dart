/// 按服务器下发的插件、字段权限和条件规则管理表单值并生成 form_data。
library;

import 'package:bugaoshan/scu_backend/service_hall/service_api_service.dart'
    show ServiceAttachment;
import 'package:bugaoshan/scu_backend/service_hall/service_plugin_models.dart';
import 'package:bugaoshan/widgets/common/service_region_picker.dart';
import 'package:bugaoshan/utils/json_utils.dart';
import 'package:bugaoshan/scu_backend/service_hall/service_form_fields.dart';

part 'service_form_sources.dart';

/// 校验问题类型。
enum ServiceValidationKind { required, dateRange, invalid, custom }

/// 一次校验发现的问题。
class ServiceValidationIssue {
  /// 相关字段 key（自定义校验可为空）。
  final String fieldKey;

  final ServiceValidationKind kind;

  /// 说明文案（Validate 插件的服务端 alert 原样带出；为空时 UI 用 l10n）。
  final String? message;

  const ServiceValidationIssue(this.fieldKey, this.kind, {this.message});

  @override
  String toString() => 'ServiceValidationIssue($fieldKey, $kind, $message)';
}

/// 表单值（[ServiceFormController.values]）的类型约定：
/// - input / multiInput / dataSource → String
/// - radio / select / selectV2 → String（选项 `value`；selectV2 单选也是单值，
///   提交时包装为 [{value, name}] 数组）
/// - checkbox → `Set<String>`（选项 value 集合）
/// - calendar → DateTime
/// - countryV2 → ServiceCountry（单选）
/// - region → ServiceRegionSelection
/// - file → `List<ServiceAttachment>`（提交前由页面把本地 File 上传后替换）
class ServiceFormController {
  final ServiceFormSchema schema;
  final Map<String, List<ServiceFieldOption>> _options = {};

  /// 字段 key → 当前值（类型见上）。构造时从 schema.data 播种预填。
  final Map<String, Object?> values = {};

  ServiceFormController(this.schema) {
    _seedFromPrefill();
  }

  /// 从服务端预填播种（calendar 字段的字符串宽容解析为 DateTime）。
  void _seedFromPrefill() {
    for (final e in schema.data.entries) {
      final p = schema.pluginByKey(e.key);
      final v = e.value;
      if (v == null) continue;
      if (p == null || !schema.auth.containsKey(e.key)) continue;
      if (p.type == ServiceFieldType.checkbox || p.multipleSelect) {
        if (v is List) {
          values[e.key] = v.map(_choice).whereType<String>().toSet();
        }
      } else if (p.type == ServiceFieldType.radio ||
          p.type == ServiceFieldType.select ||
          p.type == ServiceFieldType.selectV2) {
        final selected = _choice(v is List ? v.firstOrNull : v);
        if (selected != null) values[e.key] = selected;
      } else if (p.type == ServiceFieldType.countryV2) {
        final country = ServiceCountry.tryParse(v is List ? v.firstOrNull : v);
        if (country != null && p.allowsCountry(country)) {
          values[e.key] = country;
        }
      } else if (p.type == ServiceFieldType.calendar) {
        final parsed = p.raw['datetype'] == 'date'
            ? serviceCalendarDay(v)
            : parseServiceDateTime(v);
        if (parsed != null) values[e.key] = parsed;
      } else if (p.type == ServiceFieldType.region) {
        if (v is Map) values[e.key] = ServiceRegionSelection.fromFormData(v);
      } else if (p.type == ServiceFieldType.file) {
        if (v is List && v.isNotEmpty) values[e.key] = v;
      } else if (v is String && v.isEmpty) {
        continue; // 空串预填不播种（如 Calendar_25: ''）
      } else {
        values[e.key] = v;
      }
    }
  }

  static String? _choice(Object? raw) {
    final value = raw is Map ? raw['value'] : raw;
    return value == null || value == '' ? null : value.toString();
  }

  Object? _ruleValue(String key) {
    final value = values[key];
    if (value is ServiceCountry) return value.name;
    if (value is Set) return value.toList();
    return value;
  }

  /// 按学校 isEmpty 规则清除被隐藏的联动字段，切回时不能带出上次输入。
  void setValue(String key, Object? value) {
    values[key] = value;
    final clear = <String>{};
    _evalShowHide(clear: clear);
    for (final target in clear) {
      values.remove(target);
    }
  }

  /// 提交成功后重置：清空用户输入，重新播种预填。
  void resetToPrefill() {
    values.clear();
    _options.clear();
    _seedFromPrefill();
  }

  String labelOf(ServiceFormPlugin p) => p.label.isNotEmpty ? p.label : p.key;

  String labelOfKey(String key) {
    final plugin = schema.pluginByKey(key);
    return plugin == null ? key : labelOf(plugin);
  }

  ServiceFormPlugin _resolve(ServiceFormPlugin p) {
    final options = _options[p.key];
    if (p.label.isNotEmpty && options == null) return p;
    return p.withPresentation(labelOf(p), options ?? p.options);
  }

  List<ServiceFormPlugin> get displayPlugins =>
      schema.editablePlugins.map(_resolve).toList();

  /// 跑一遍 ShowHide 引擎：按条件顺序求值，命中条件的动作按序应用
  /// （后者覆盖前者的同字段设置）。返回 (visibility, required) 两张表。
  (Map<String, bool>, Map<String, bool>) _evalShowHide({Set<String>? clear}) {
    final vis = <String, bool>{};
    final req = <String, bool>{};
    for (final p in schema.activeShowHidePlugins) {
      final rule = p.showHideRule!;
      for (final condition in rule.conditions) {
        if (evalServiceShowHideExpression(condition.expression, _ruleValue) !=
            true) {
          continue;
        }
        for (final control
            in rule.controls[condition.key] ??
                const <ServiceShowHideControl>[]) {
          for (final t in control.targets) {
            if (control.isShow != null) {
              vis[t] = control.isShow!;
              if (!control.isShow! && control.clearWhenHidden) {
                clear?.add(t);
              } else {
                clear?.remove(t);
              }
            }
            if (control.isRequired != null) req[t] = control.isRequired!;
          }
        }
      }
    }
    return (vis, req);
  }

  bool isFieldVisible(ServiceFormPlugin p) {
    final (vis, _) = _evalShowHide();
    return !schema.isSuppressed(p.key) && (vis[p.key] ?? true);
  }

  /// 字段当前是否必填（ShowHide 引擎 → auth require）。
  bool isFieldRequired(String fieldKey) {
    final (_, req) = _evalShowHide();
    final dyn = req[fieldKey];
    if (dyn != null) return dyn;
    return schema.isRequired(fieldKey);
  }

  /// 提交前校验。返回 null 表示通过。
  ///
  /// 规则：每个**可见**的可编辑字段若当前必填则按类型判空；
  /// 然后检查服务端下发的 Validate 规则。
  ServiceValidationIssue? validate() {
    for (final p in schema.editablePlugins) {
      if (!isFieldVisible(p)) continue;
      final value = values[p.key];
      if (value is String &&
              p.maxLength > 0 &&
              value.runes.length > p.maxLength ||
          p.type == ServiceFieldType.file &&
              value is List &&
              value.length > p.maxCount) {
        return ServiceValidationIssue(p.key, ServiceValidationKind.invalid);
      }
      if (p.type == ServiceFieldType.calendar && value is DateTime) {
        final first = p.firstDate;
        final last = p.lastDate;
        final day = DateTime(value.year, value.month, value.day);
        if ((first != null && day.isBefore(first)) ||
            (last != null && day.isAfter(last))) {
          return ServiceValidationIssue(p.key, ServiceValidationKind.dateRange);
        }
      }
      if (isFieldRequired(p.key) && _isEmptyValue(p, value)) {
        return ServiceValidationIssue(p.key, ServiceValidationKind.required);
      }
    }
    for (final plugin in schema.plugins) {
      if (plugin.type != ServiceFieldType.validate ||
          !schema.canWrite(plugin.key)) {
        continue;
      }
      final raw = plugin.raw;
      final target = safeString(raw['validateKey']);
      final value = values[target]?.toString() ?? '';
      final field = schema.pluginByKey(target);
      if (field != null && !isFieldVisible(field)) continue;
      final invalid = switch (safeInt(raw['type'])) {
        1 =>
          value.isNotEmpty &&
              serviceValidators[safeInt(raw['method'])]?.hasMatch(value) ==
                  false,
        2 =>
          plugin.dateOrderRule == null &&
              evalServiceShowHideExpression(
                    safeString(raw['rule']),
                    _ruleValue,
                  ) ==
                  true,
        _ => false,
      };
      if (invalid) {
        final message = safeString(raw['alert']);
        return ServiceValidationIssue(
          target,
          ServiceValidationKind.invalid,
          message: message.isEmpty ? null : message,
        );
      }
    }
    for (final rule in schema.dateOrderRules) {
      final a = values[rule.firstKey];
      final b = values[rule.secondKey];
      if (a is DateTime && b is DateTime && a.isAfter(b)) {
        return ServiceValidationIssue(
          rule.secondKey,
          ServiceValidationKind.custom,
          message: rule.message,
        );
      }
    }
    return null;
  }

  bool _isEmptyValue(ServiceFormPlugin p, Object? v) {
    return switch (p.type) {
      ServiceFieldType.radio ||
      ServiceFieldType.select ||
      ServiceFieldType.selectV2 =>
        v is Set ? v.isEmpty : v == null || v.toString().isEmpty,
      ServiceFieldType.checkbox => v is! Set || v.isEmpty,
      ServiceFieldType.user ||
      ServiceFieldType.input ||
      ServiceFieldType.multiInput ||
      ServiceFieldType.dataSource => v == null || v.toString().trim().isEmpty,
      ServiceFieldType.countryV2 => v is! ServiceCountry || !p.allowsCountry(v),
      ServiceFieldType.region =>
        v is! ServiceRegionSelection ||
            v.isEmpty ||
            (p.verifyFullRegion && !v.isComplete(p.regionDepth)),
      ServiceFieldType.file => v is! List || v.isEmpty,
      ServiceFieldType.calendar => v == null,
      _ => v == null,
    };
  }

  bool _hasValue(ServiceFormPlugin p, Object? v) => !_isEmptyValue(p, v);

  /// 组装单个表单的字段 Map（不含外层 formId 包装）。
  ///
  /// 规则（复现 350 已验证 payload + 337/356/357 真实 auth 校准）：
  /// 1. 占位类型（ShowHide/Variate/Validate/Text/Image/Table）→ `''`/`[]`；
  /// 2. DataSource：有值 → `{list: name}` + resultKey 配对 Input；空 → 整对省略
  ///    （350 已验证行为）；
  /// 3. 只读/隐藏/User：有值 → 类型感知序列化（预填/取数结果透传），
  ///    空 → `''`（孤儿 auth key 无插件，直接占位兜底）；
  /// 4. 可编辑：可见 → 类型感知序列化；被条件隐藏 → 空值（350 已验证：
  ///    未选"其它"时 MultiInput_40 为 `''`）；数组型（selectV2/checkbox/file）
  ///    隐藏/占位给 `[]`。
  Map<String, dynamic> buildFormFields({
    Map<String, List<ServiceAttachment>> uploads = const {},
  }) {
    final result = <String, dynamic>{};
    final omitted = <String>{};

    for (final key in schema.auth.keys) {
      final original = schema.pluginByKey(key);
      final p = original == null ? null : _resolve(original);
      final type = p?.type ?? serviceFieldTypeFromKey(key);
      final v = uploads[key] ?? values[key];

      if (ServiceFormSchema.placeholderTypes.contains(type)) {
        result[key] = ServiceFormSchema.placeholderValueFor(type);
        continue;
      }

      if (type == ServiceFieldType.dataSource) {
        final ref = p?.dataSource;
        final target = ref?.resultKey ?? '';
        final paired =
            target.isNotEmpty &&
            ref?.isSetPlugin != true &&
            schema.auth.containsKey(target);
        if (v is String && v.isNotEmpty) {
          result[key] = {'list': v};
          if (paired) result[target] = v;
        } else {
          omitted.add(key);
          if (paired) omitted.add(target);
        }
        continue;
      }

      if (p == null) {
        // 孤儿 auth key（插件已删/未下发）按前缀规则占位兜底
        result[key] = ServiceFormSchema.placeholderValueFor(type);
        continue;
      }

      if (schema.canWrite(key) && !isFieldVisible(p)) {
        result[key] = ServiceFormSchema.placeholderValueFor(type);
        continue;
      }
      if (schema.isReadOnly(key) ||
          schema.isSuppressed(key) ||
          type == ServiceFieldType.user) {
        result[key] = _hasValue(p, v)
            ? serializeServiceFieldValue(p, v)
            : ServiceFormSchema.placeholderValueFor(type);
        continue;
      }

      result[key] = serializeServiceFieldValue(p, v);
    }

    result.removeWhere((k, _) => omitted.contains(k));
    return result;
  }

  /// 完整 `form_data`（外层以 formId 包装）。
  Map<String, dynamic> buildFormData() => {schema.formId: buildFormFields()};
}

/// 宽容解析服务端日期（公开供 controller/页面使用）：
/// '2026-08-10'、'2026-08-10T17:10:21+'（截断时区）等。
DateTime? parseServiceDateTime(Object? raw) {
  if (raw == null) return null;
  if (raw is DateTime) return raw;
  var s = raw.toString().trim();
  if (s.isEmpty) return null;
  final m = RegExp(r'^(\d{4}-\d{2}-\d{2})(?:[T ](\d{2}:\d{2}(?::\d{2})?))?')
      .firstMatch(s);
  if (m == null) return null;
  s = m.group(2) != null ? '${m.group(1)}T${m.group(2)}' : m.group(1)!;
  return DateTime.tryParse(s);
}

/// 类型感知序列化（公开纯函数便于单测）。
///
/// - radio/select → `{"value": v, "name": <选项 label>}`（350 抓包确认）
/// - selectV2/checkbox → `[{"value","name"}, ...]`（前端 setComPluginData 确认：
///   dSelectV2/dCheckbox 一律数组，单选也是单元素数组）
/// - calendar → UTC ISO 8601
/// - region → [ServiceRegionSelection.toRegionData]
/// - dFile → `[{name,url,id}]`，dXImage → `[url]`，dCountryV2 → `[{id,name}]`
/// - dataSource → `{"list": name}`（空值给 `''`）
/// - input/multiInput/user → 字符串
/// - 空值统一给 `''`（数组型给 `[]`）
Object? serializeServiceFieldValue(ServiceFormPlugin p, Object? value) {
  String optionName(String v) {
    for (final o in p.options) {
      if (o.value == v) return o.label;
    }
    return '';
  }

  switch (p.type) {
    case ServiceFieldType.radio:
    case ServiceFieldType.select:
      final v = value?.toString() ?? '';
      if (v.isEmpty) return '';
      return {'value': v, 'name': optionName(v)};
    case ServiceFieldType.selectV2:
      if (value is Set) {
        return [
          for (final v in value) {'value': '$v', 'name': optionName('$v')},
        ];
      }
      final v = value?.toString() ?? '';
      if (v.isEmpty) return const <dynamic>[];
      return [
        {'value': v, 'name': optionName(v)},
      ];
    case ServiceFieldType.checkbox:
      final selected = value is Set ? value : const <dynamic>{};
      return [
        for (final v in selected) {'value': '$v', 'name': optionName('$v')},
      ];
    case ServiceFieldType.countryV2:
      return [
        if (value is ServiceCountry && p.allowsCountry(value))
          value.toFormData(),
      ];
    case ServiceFieldType.calendar:
      if (value is! DateTime) return '';
      if (p.raw['datetype'] == 'date') {
        return DateTime.utc(
          value.year,
          value.month,
          value.day,
        ).subtract(const Duration(hours: 8)).toIso8601String();
      }
      return value.toUtc().toIso8601String();
    case ServiceFieldType.region:
      if (value is! ServiceRegionSelection || value.isEmpty) return '';
      return value.toRegionData(depth: p.regionDepth);
    case ServiceFieldType.file:
      if (value is! List) return const <dynamic>[];
      return [
        for (final a in value)
          if (a is ServiceAttachment)
            p.isImageUpload ? a.url : a.toFormData()
          else if (p.isImageUpload && a is String ||
              !p.isImageUpload && a is Map)
            a,
      ];
    case ServiceFieldType.dataSource:
      final name = value?.toString() ?? '';
      return name.isEmpty ? '' : {'list': name};
    case ServiceFieldType.input:
    case ServiceFieldType.multiInput:
    case ServiceFieldType.user:
      return value?.toString() ?? '';
    default:
      return value?.toString() ?? '';
  }
}
