part of 'service_plugin_models.dart';

/// 字典中既有数字 id（156），也有带前导零的字符串（'036'）。
/// 网页端把选中的字典项原样放进数组，不能将两者统一转成数值。
class ServiceCountry {
  final Object id;
  final String name;

  const ServiceCountry._(this.id, this.name);

  static ServiceCountry? tryParse(Object? value) {
    if (value is! Map) return null;
    final id = value['id'];
    final name = value['name'];
    if (id is! int && id is! String) return null;
    if (safeString(id).trim().isEmpty ||
        name is! String ||
        name.trim().isEmpty) {
      return null;
    }
    return ServiceCountry._(id, name.trim());
  }

  Map<String, Object> toFormData() => {'id': id, 'name': name};
}

/// 学校把北京时间零点编码为 UTC 时间戳，按校历日期还原，避免受设备时区影响。
DateTime? serviceCalendarDay(Object? raw) {
  final date = DateTime.tryParse(safeString(raw));
  if (date == null) return null;
  final local = date.isUtc ? date.add(const Duration(hours: 8)) : date;
  return DateTime(local.year, local.month, local.day);
}

/// 服务端表单配置。选择器和提交前校验共用这些约束。
extension ServiceFieldConstraints on ServiceFormPlugin {
  bool get editableUser =>
      type == ServiceFieldType.user && raw['ischange'] == '是';
  bool get multipleSelect =>
      type == ServiceFieldType.selectV2 && safeBool(raw['isMultiple']);
  bool get withTime => raw['datetype'] == 'datetime';
  int get maxLength => safeInt(raw['maxWord']);
  bool allowsCountry(ServiceCountry country) {
    final hidden = raw['hideCountry'];
    return hidden is! List ||
        !hidden.any((v) => v.toString() == country.id.toString());
  }

  /// 数据源参数名 → 关联的表单字段。忽略设计器产生的空条件行。
  Map<String, String> get inputFields {
    final conditions = raw['conditions'];
    if (conditions is! List) return const {};
    return {
      for (final row in conditions.whereType<Map>())
        if (safeInt(row['type']) == 1 &&
            safeString(row['key']).isNotEmpty &&
            safeString(row['value']).isNotEmpty)
          safeString(row['key']): safeString(row['value']),
    };
  }

  Iterable<String> get targetFields {
    final ref = dataSource;
    if (ref == null || ref.resultKey.isEmpty) return const [];
    return ref.isSetPlugin ? ref.mapConfig.keys : [ref.resultKey];
  }

  /// targetColumn=2 填充选择项；1 写值。每列可单独覆盖数据源的设置。
  bool providesOptions(String target) {
    final map = raw['mapConfig'];
    final column = map is Map ? map[target] : null;
    final fallback = safeInt(raw['targetColumn'], fallback: 1);
    return (column is Map
            ? safeInt(column['targetColumn'], fallback: fallback)
            : fallback) ==
        2;
  }

  ServiceFormPlugin withPresentation(
    String title,
    List<ServiceFieldOption> choices,
  ) => ServiceFormPlugin(
    key: key,
    type: type,
    label: title,
    sort: sort,
    options: choices,
    component: component,
    hint: hint,
    maxCount: maxCount,
    isImageUpload: isImageUpload,
    dataSource: dataSource,
    dateOrderRule: dateOrderRule,
    showHideRule: showHideRule,
    raw: raw,
  );

  int get regionDepth {
    final depth = safeInt(raw['limitval']);
    return depth >= 1 && depth <= 4 ? depth : 4;
  }

  bool get verifyFullRegion => safeBool(raw['verifyFull']);

  DateTime? get firstDate => _bound('beforeTime');
  DateTime? get lastDate => _bound('laterTime');

  DateTime? _bound(String key) {
    if (raw['disableType'] == 'relative') {
      final before = key == 'beforeTime';
      final days = safeInt(
        raw[before ? 'beforeDays' : 'laterDays'],
        fallback: -1,
      );
      if (days < 0) return null;
      final now = DateTime.now().toUtc().add(const Duration(hours: 8));
      return DateTime(now.year, now.month, now.day + (before ? -days : days));
    }
    if (raw['disableType'] != 'absolute') return null;
    return serviceCalendarDay(raw[key]);
  }

  int get maxImageMB => safeInt(raw['size'] ?? raw['MBlimit']);
  double? get imageWidth {
    final width = safeDouble(raw['maxWidth']);
    return width > 0 ? width : null;
  }

  List<String> get imageExtensions {
    final extensions = raw['Haslimit'];
    if (!safeBool(raw['islimit']) || extensions is! List) return const [];
    return extensions.whereType<String>().map((v) => v.toLowerCase()).toList();
  }

  bool acceptsImage(String fileName, int bytes) {
    final extensions = imageExtensions;
    final suffix = fileName.split('.').last.toLowerCase();
    return (extensions.isEmpty || extensions.contains(suffix)) &&
        (maxImageMB <= 0 || bytes <= maxImageMB * 1024 * 1024) &&
        bytes >= safeDouble(raw['smallsize']) * 1024 * 1024;
  }
}

/// 不按事项白名单决定提交能力。缺失权限、交互组件未实现或规则无法解释时，
/// 不生成可能漏字段的提交体。服务端表达式只允许显式支持的语法。
extension ServiceFormSupport on ServiceFormSchema {
  Iterable<String> get notices sync* {
    for (final p in plugins) {
      if (p.type != ServiceFieldType.alert || !canWrite(p.key)) continue;
      final text = safeString(p.raw['alertContent'])
          .replaceAll(RegExp(r'<[^>]*>'), '')
          .trim();
      if (text.isNotEmpty) yield text;
    }
  }

  bool get supportsNativeForm =>
      auth.isNotEmpty && isRenderable && unsupportedKeys.isEmpty;

  /// 表单本身仍然解析。记录无法完整编辑或校验的字段，供预览说明原因。
  Iterable<String> get unsupportedKeys sync* {
    for (final key in auth.keys) {
      if (isRequired(key) &&
          pluginByKey(key) == null &&
          serviceFieldTypeFromKey(key) == ServiceFieldType.unknown) {
        yield key;
      }
    }
    final optionTargets = {
      for (final source in dataSourcePlugins)
        for (final key in source.targetFields)
          if (source.providesOptions(key)) key,
    };
    for (final p in plugins.where((p) => canWrite(p.key))) {
      if (p.type == ServiceFieldType.unknown ||
          p.type == ServiceFieldType.repeatTable ||
          (p.type == ServiceFieldType.countryV2 &&
              safeBool(p.raw['multiple'])) ||
          (p.type == ServiceFieldType.dataSource && p.dataSource == null)) {
        yield p.key;
      }
      if (p.type == ServiceFieldType.showHide) {
        final rule = p.showHideRule;
        if (rule == null ||
            rule.conditions.any(
              (condition) =>
                  evalServiceShowHideExpression(
                    condition.expression,
                    (_) => DateTime(2000),
                  ) ==
                  null,
            )) {
          yield p.key;
        }
      }
      if (p.type == ServiceFieldType.validate && p.dateOrderRule == null) {
        final type = safeInt(p.raw['type']);
        if (type == 1 &&
            !serviceValidators.containsKey(safeInt(p.raw['method']))) {
          yield p.key;
        }
        if (type == 2 &&
            evalServiceShowHideExpression(
                  safeString(p.raw['rule']),
                  (_) => DateTime(2000),
                ) ==
                null) {
          yield p.key;
        }
      }
      if (p.type == ServiceFieldType.calendar) {
        if (!const [null, '', 'date', 'datetime'].contains(p.raw['datetype'])) {
          yield p.key;
        }
        if (p.firstDate != null &&
            p.lastDate != null &&
            p.firstDate!.isAfter(p.lastDate!)) {
          yield p.key;
        }
      }
      if (p.type == ServiceFieldType.radio ||
          p.type == ServiceFieldType.select ||
          p.type == ServiceFieldType.selectV2 ||
          p.type == ServiceFieldType.checkbox) {
        if ((p.options.isEmpty && !optionTargets.contains(p.key)) ||
            safeBool(p.raw['isRemote'])) {
          yield p.key;
        }
      }
      if (p.type == ServiceFieldType.file &&
          data[p.key] is List &&
          (data[p.key] as List).isNotEmpty) {
        yield p.key;
      }
    }
  }
}

/// Validate.type=1 的本地格式检查。仅识别预定义方法，不执行接口返回的代码。
final serviceValidators = <int, RegExp>{
  3: RegExp(r'^[a-zA-Z]+$'),
  4: RegExp(r'^1[0-9]{10}$'),
  5: RegExp(r'^[a-zA-Z0-9._-]+@[a-zA-Z0-9_-]+(?:\.[a-zA-Z0-9_-]+)+$'),
  6: RegExp(
    r'^[1-9]\d{5}(?:(?:18|19|[23]\d)\d{2}(?:0[1-9]|1[0-2])(?:0[1-9]|[12]\d|3[01])\d{3}[0-9Xx]|\d{2}(?:0[1-9]|1[0-2])(?:0[1-9]|[12]\d|3[01])\d{3})$',
  ),
  17: RegExp(r'^[0-9]+$'),
};
