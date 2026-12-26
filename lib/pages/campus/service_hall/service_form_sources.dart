part of 'service_form_controller.dart';

/// 每个控制器单独保存动态选项，不改动服务端下发的原始插件。
extension ServiceFormSources on ServiceFormController {
  /// 清除下游旧值和旧选项。每个数据源至多访问一次，避免循环引用。
  List<ServiceFormPlugin> invalidateDependents(String key) {
    final changed = {key};
    final affected = <ServiceFormPlugin>[];
    var expanded = true;
    while (expanded) {
      expanded = false;
      for (final source in schema.dataSourcePlugins) {
        if (affected.contains(source) ||
            !source.inputFields.values.any(changed.contains)) {
          continue;
        }
        affected.add(source);
        for (final target in source.targetFields) {
          if (target == key) continue;
          values.remove(target);
          if (source.providesOptions(target)) _options.remove(target);
          if (changed.add(target)) expanded = true;
        }
      }
    }
    return affected;
  }

  /// 条件未满足时不发请求。参数按原字段类型编码，不发送整份表单。
  Map<String, Object?>? sourceArguments(ServiceFormPlugin source) {
    final result = <String, Object?>{};
    for (final entry in source.inputFields.entries) {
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

  void applyDataSourceValue(ServiceFormPlugin source, Object? listValue) {
    final ref = source.dataSource;
    if (ref == null) return;
    for (final key in source.targetFields) {
      if (!schema.auth.containsKey(key)) continue;
      final target = schema.pluginByKey(key);
      if (target == null) continue;
      final raw = ref.isSetPlugin && listValue is Map
          ? listValue[ref.mapConfig[key]]
          : listValue;
      if (source.providesOptions(key)) {
        if (raw is! List) continue;
        final options = <String, ServiceFieldOption>{};
        for (final item in raw) {
          final value = safeString(
            item is Map ? item['value'] ?? item['id'] : item,
          );
          final label = safeString(
            item is Map ? item['name'] ?? item['label'] : item,
          );
          if (value.isNotEmpty && label.isNotEmpty) {
            options[value] = ServiceFieldOption(value, label);
          }
        }
        _options[key] = options.values.toList();
        if (!options.containsKey(values[key])) values.remove(key);
      } else if (raw != null && raw != '') {
        if (target.type == ServiceFieldType.calendar) {
          final parsed = target.raw['datetype'] == 'date'
              ? serviceCalendarDay(raw)
              : parseServiceDateTime(raw);
          if (parsed != null) values[key] = parsed;
        } else if (target.type == ServiceFieldType.selectV2 ||
            target.type == ServiceFieldType.select ||
            target.type == ServiceFieldType.radio) {
          final selected = ServiceFormController._choice(
            raw is List ? raw.firstOrNull : raw,
          );
          if (selected != null) values[key] = selected;
        } else {
          values[key] = raw.toString();
        }
      }
    }
    if (!ref.isSetPlugin &&
        !source.providesOptions(ref.resultKey) &&
        listValue != null &&
        listValue != '') {
      values[source.key] = listValue.toString();
    }
  }
}
