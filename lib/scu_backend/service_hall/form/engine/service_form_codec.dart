part of 'service_form_controller.dart';

/// 预填、控件输入和数据源结果共用同一套内部值类型。
Object? _decodeFieldValue(ServiceFormPlugin p, Object? raw) {
  if (raw == null || raw == '') return null;
  String? choice(Object? item) {
    final value = item is Map ? item['value'] : item;
    return value == null || value == '' ? null : value.toString();
  }

  if (p.multipleSelect || p.type == ServiceFieldType.checkbox) {
    final items = raw is Iterable ? raw : [raw];
    return Set<String>.unmodifiable(items.map(choice).whereType<String>());
  }
  switch (p.type) {
    case ServiceFieldType.radio:
    case ServiceFieldType.select:
    case ServiceFieldType.selectV2:
      return choice(raw is Iterable ? raw.firstOrNull : raw);
    case ServiceFieldType.countryV2:
      final country = raw is ServiceCountry
          ? raw
          : ServiceCountry.tryParse(raw is List ? raw.firstOrNull : raw);
      return country != null && p.allowsCountry(country) ? country : null;
    case ServiceFieldType.calendar:
      if (raw is DateTime) return raw;
      return p.raw['datetype'] == 'date'
          ? serviceCalendarDay(raw)
          : parseServiceDateTime(raw);
    case ServiceFieldType.region:
      if (raw is ServiceRegionSelection) return raw;
      return raw is Map ? ServiceRegionSelection.fromFormData(raw) : null;
    case ServiceFieldType.file:
      return raw is List && raw.isNotEmpty ? List.unmodifiable(raw) : null;
    case ServiceFieldType.dataSource:
      final value = raw is Map ? raw['list'] : raw;
      return value?.toString();
    default:
      return raw.toString();
  }
}

extension ServiceFormSerialization on ServiceFormController {
  /// 组装单个表单的字段 Map（不含外层 formId 包装）。
  ///
  /// 规则（复现 350 已验证 payload + 337/356/357 真实 auth 校准）：
  /// 1. 占位类型（ShowHide/Variate/Validate/Text/Image/Table）→ `''`/`[]`；
  /// 2. DataSource：有值 → `{list: name}` + resultKey 配对 Input；
  ///    取数为空时省略空配对，保留可编辑字段的有效值；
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
            p?.providesOptions(target) != true &&
            schema.auth.containsKey(target);
        if (v is String && v.isNotEmpty) {
          result[key] = {'list': v};
          // 目标字段按自身类型序列化，避免取数时的旧值覆盖后续编辑。
          if (paired && schema.pluginByKey(target) == null) {
            result[target] = v;
          }
        } else {
          omitted.add(key);
          // 只读配对为空时仍按学校的格式整对省略。可编辑字段可能已由
          // 用户手动补全，保留通过校验的值，与 auth 中的字段顺序无关。
          if (paired) {
            final field = schema.pluginByKey(target);
            if (field == null ||
                !_editable.contains(field) ||
                !isFieldVisible(field) ||
                !_hasValue(field, values[target])) {
              omitted.add(target);
            }
          }
        }
        continue;
      }

      if (p == null) {
        // 孤儿 auth key（插件已删/未下发）按前缀规则占位兜底
        result.putIfAbsent(
          key,
          () => ServiceFormSchema.placeholderValueFor(type),
        );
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
