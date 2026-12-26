/// 单表单状态与规则。无 Flutter、网络或存储依赖。
library;

import 'dart:collection';

import 'package:bugaoshan/utils/json_values.dart';

import 'service_form_fields.dart';
import 'service_plugin_models.dart';
import 'service_region.dart';

export 'service_plugin_models.dart' show parseServiceDateTime;

part 'service_form_codec.dart';
part 'service_form_sources.dart';
part 'service_form_validation.dart';

/// 表单值（[ServiceFormController.values]）的类型约定：
/// - input / multiInput / dataSource → String
/// - radio / select / selectV2 → String（选项 `value`；selectV2 单选也是单值，
///   提交时包装为 [{value, name}] 数组）
/// - checkbox / 多选 selectV2 → `Set<String>`（选项 value 集合）
/// - calendar → DateTime
/// - countryV2 → ServiceCountry（单选）
/// - region → ServiceRegionSelection
/// - file → `List<ServiceAttachment>`（提交前由页面把本地 File 上传后替换）
class ServiceFormController {
  final ServiceFormSchema schema;
  final Map<String, List<ServiceFieldOption>> _options = {};

  final _values = <String, Object?>{};
  final _visible = <String, bool>{};
  final _required = <String, bool>{};
  late final _editable = schema.editablePlugins;
  late final _rules = schema.activeShowHidePlugins
      .map((p) => p.showHideRule!)
      .toList();

  /// 外部只能读取。所有写入都经过类型转换和显隐规则。
  late final Map<String, Object?> values = UnmodifiableMapView(_values);

  ServiceFormController(this.schema) {
    resetToPrefill();
  }

  void resetToPrefill() {
    _values.clear();
    _options.clear();
    setValues(schema.data);
  }

  Set<String> setValue(String key, Object? value) => setValues({key: value});

  /// 一次处理整批写入，避免用一半新值、一半旧值触发清空规则。
  /// 返回发生变化的字段，包含被显隐规则连带清空的字段。
  Set<String> setValues(Map<String, Object?> updates) {
    final changed = <String>{};
    for (final entry in updates.entries) {
      final plugin = schema.pluginByKey(entry.key);
      if (plugin == null || !schema.auth.containsKey(entry.key)) continue;
      final value = _decodeFieldValue(plugin, entry.value);
      if (_values[entry.key] == value) continue;
      if (value == null) {
        _values.remove(entry.key);
      } else {
        _values[entry.key] = value;
      }
      changed.add(entry.key);
    }
    return changed..addAll(_refreshRules());
  }

  Object? _ruleValue(String key) {
    final value = values[key];
    if (value is ServiceCountry) return value.name;
    if (value is Set) return value.toList();
    return value;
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
      _editable.map(_resolve).toList();

  /// 命中动作按服务端顺序覆盖。每轮只删除实际存在的值，级联清空必然结束。
  Set<String> _refreshRules() {
    final cleared = <String>{};
    while (true) {
      _visible.clear();
      _required.clear();
      final clear = <String>{};
      for (final rule in _rules) {
        for (final condition in rule.conditions) {
          if (condition.predicate?.call(_ruleValue) != true) continue;
          for (final control
              in rule.controls[condition.key] ??
                  const <ServiceShowHideControl>[]) {
            for (final key in control.targets) {
              if (control.isShow case final show?) {
                _visible[key] = show;
                if (!show && control.clearWhenHidden) {
                  clear.add(key);
                } else {
                  clear.remove(key);
                }
              }
              if (control.isRequired case final required?) {
                _required[key] = required;
              }
            }
          }
        }
      }
      // 单值取数还在 DataSource 自身保存了一份提交值。目标被规则清空时一同清除。
      if (clear.isNotEmpty) {
        for (final source in schema.sourceGraph.ordered) {
          final ref = source.dataSource!;
          if (!ref.isSetPlugin &&
              clear.contains(ref.resultKey) &&
              !source.providesOptions(ref.resultKey)) {
            clear.add(source.key);
          }
        }
      }
      clear.retainWhere(_values.containsKey);
      if (clear.isEmpty) return cleared;
      for (final key in clear) {
        _values.remove(key);
      }
      cleared.addAll(clear);
    }
  }

  bool isFieldVisible(ServiceFormPlugin p) =>
      !schema.isSuppressed(p.key) && (_visible[p.key] ?? true);

  bool isFieldRequired(String key) => _required[key] ?? schema.isRequired(key);
}
