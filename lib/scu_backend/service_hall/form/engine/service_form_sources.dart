part of 'service_form_controller.dart';

/// 数据源只提供原始值和选项，字段转换与显隐交给控制器统一处理。
extension ServiceFormSources on ServiceFormController {
  List<ServiceFormPlugin> invalidateDependents(String key) =>
      invalidateInputs({key});

  /// 先清空整条依赖链，再开始下一轮请求。显隐规则也可能清空链外的输入。
  List<ServiceFormPlugin> invalidateInputs(Set<String> keys) {
    final graph = schema.sourceGraph;
    final affected = <ServiceFormPlugin>{};
    final changed = {...keys};
    while (changed.isNotEmpty) {
      final clear = <String, Object?>{};
      for (final source in graph.ordered) {
        if (affected.contains(source) ||
            !graph.inputsOf(source).values.any(changed.contains)) {
          continue;
        }
        affected.add(source);
        for (final key in [source.key, ...source.targetFields]) {
          changed.add(key);
          clear[key] = null;
          if (source.providesOptions(key)) _options[key] = const [];
        }
      }
      if (clear.isEmpty) break;
      final cleared = setValues(clear)..removeAll(clear.keys);
      changed
        ..clear()
        ..addAll(cleared);
    }
    return affected.toList();
  }

  /// 条件未满足时不发请求。参数按原字段类型编码，不发送整份表单。
  Map<String, Object?>? sourceArguments(ServiceFormPlugin source) {
    final result = <String, Object?>{};
    for (final entry in schema.sourceGraph.inputsOf(source).entries) {
      final input = schema.pluginByKey(entry.value);
      final value = values[entry.value];
      if (input == null ||
          !schema.auth.containsKey(input.key) ||
          _isEmptyValue(input, value)) {
        return null;
      }
      result[entry.key] = serializeServiceFieldValue(_resolve(input), value);
    }
    return result;
  }

  /// 返回额外被规则清空的输入，供调度器撤销仍使用这些值的请求。
  Set<String> applyDataSourceValue(
    ServiceFormPlugin source,
    Object? listValue,
  ) {
    final ref = source.dataSource;
    if (ref == null) return {};
    final updates = <String, Object?>{};
    for (final key in source.targetFields) {
      if (!schema.auth.containsKey(key) || schema.pluginByKey(key) == null) {
        continue;
      }
      final raw = ref.isSetPlugin
          ? (listValue is Map ? listValue[ref.mapConfig[key]] : null)
          : listValue;
      if (source.providesOptions(key)) {
        final options = _parseSourceOptions(raw);
        _options[key] = List.unmodifiable(options.values);
        final selected = values[key];
        updates[key] = selected is Set<String>
            ? selected.where(options.containsKey).toSet()
            : options.containsKey(selected)
            ? selected
            : null;
      } else {
        updates[key] = raw;
      }
    }
    if (!ref.isSetPlugin && !source.providesOptions(ref.resultKey)) {
      updates[source.key] = listValue;
    }
    return setValues(updates)..removeAll(updates.keys);
  }
}

Map<String, ServiceFieldOption> _parseSourceOptions(Object? raw) {
  final options = <String, ServiceFieldOption>{};
  if (raw is! List) return options;
  for (final item in raw) {
    final value = safeString(item is Map ? item['value'] ?? item['id'] : item);
    final label = safeString(
      item is Map ? item['name'] ?? item['label'] : item,
    );
    if (value.isNotEmpty && label.isNotEmpty) {
      options[value] = ServiceFieldOption(value, label);
    }
  }
  return options;
}
