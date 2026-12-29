part of 'service_plugin_models.dart';

/// 完整可渲染 schema = get-formv 插件定义 + start-data 权限/预填。
class ServiceFormSchema {
  final String name;

  /// 事项 id（如 '350'）。
  final String appId;

  /// 当前生效的表单 id（get-formv 的 `d.id`，如 '1419'）。
  final String formId;

  /// 表单版本 id（get-formv 的 `d.form_version_id`，如 '2357'）。
  final String formVersionId;

  /// 全部插件（sort 升序）。
  final List<ServiceFormPlugin> plugins;

  /// 字段 key → 权限（require/writable/readable/front_readonly/hidden/forbidden）。
  final Map<String, String> auth;

  /// 字段 key → 服务端预填值（学号/姓名等）。
  final Map<String, dynamic> data;

  ServiceFormSchema({
    this.name = '',
    required this.appId,
    required this.formId,
    this.formVersionId = '',
    required List<ServiceFormPlugin> plugins,
    required Map<String, String> auth,
    required Map<String, dynamic> data,
  }) : plugins = List.unmodifiable(plugins),
       auth = Map.unmodifiable(auth),
       data = Map.unmodifiable(data);

  late final _byKey = {for (final p in plugins) p.key: p};
  late final sourceGraph = ServiceSourceGraph(dataSourcePlugins);

  /// 占位类型：不渲染、提交时按规则给 `''` 或 `[]`（复现已验证的 350 行为：
  /// Variate_75/ShowHide_44/ShowHide_83/Validate_86 提交 `''`，
  /// Conversion_74/RepeatTable_76 提交 `[]`）。
  static const Set<ServiceFieldType> placeholderTypes = {
    ServiceFieldType.alert,
    ServiceFieldType.showHide,
    ServiceFieldType.variate,
    ServiceFieldType.validate,
    ServiceFieldType.conversion,
    ServiceFieldType.repeatTable,
    ServiceFieldType.text,
    ServiceFieldType.image,
    ServiceFieldType.table,
    ServiceFieldType.unknown,
  };

  /// 占位字段提交空值（标量 `''`、数组型 `[]`；`''`/`[]` 选择复现 350 已验证
  /// 规则，数组型集合与前端 setComPluginData 的类型约定一致）。
  static dynamic placeholderValueFor(ServiceFieldType type) {
    return switch (type) {
      ServiceFieldType.conversion ||
      ServiceFieldType.repeatTable ||
      ServiceFieldType.countryV2 ||
      ServiceFieldType.selectV2 ||
      ServiceFieldType.checkbox ||
      ServiceFieldType.file => const <dynamic>[],
      _ => '',
    };
  }

  /// 字段是否必填（auth 为 require；ShowHide 动态必填见 controller）。
  bool isRequired(String fieldKey) => auth[fieldKey] == 'require';

  bool canWrite(String key) => auth[key] == 'writable' || isRequired(key);

  /// 字段是否只读（readable/front_readonly/readonly）。
  bool isReadOnly(String fieldKey) {
    final a = auth[fieldKey];
    return a == 'readable' || a == 'front_readonly' || a == 'readonly';
  }

  /// 字段是否被隐藏/禁用（auth 为 hidden/forbidden）：不渲染，
  /// 提交时按占位规则给空值（DataSource 写入的值除外）。
  bool isSuppressed(String fieldKey) {
    final a = auth[fieldKey];
    return a == 'hidden' || a == 'forbidden';
  }

  /// 需要用户填写的字段（非占位、非只读、非隐藏、非自动取数类）。
  List<ServiceFormPlugin> get editablePlugins => plugins
      .where(
        (p) =>
            canWrite(p.key) &&
            !placeholderTypes.contains(p.type) &&
            (p.type != ServiceFieldType.user || p.editableUser) &&
            p.type != ServiceFieldType.serial &&
            p.type != ServiceFieldType.dataSource,
      )
      .toList(growable: false);

  /// 只读展示字段：User 类（身份预填）或只读且有预填值的字段。
  List<ServiceFormPlugin> get readonlyInfoPlugins => plugins
      .where(
        (p) =>
            auth.containsKey(p.key) &&
            ((p.type == ServiceFieldType.user && !p.editableUser) ||
                isReadOnly(p.key)) &&
            !isSuppressed(p.key) &&
            data[p.key] != null &&
            data[p.key].toString().isNotEmpty,
      )
      .toList(growable: false);

  /// DataSource 字段（需取数，如辅导员）。
  List<ServiceFormPlugin> get dataSourcePlugins => plugins
      .where(
        (p) =>
            canWrite(p.key) &&
            p.type == ServiceFieldType.dataSource &&
            p.dataSource != null,
      )
      .toList(growable: false);

  /// 可应用的 ShowHide 规则（writable 的才作用于发起节点；
  /// readable 的是审批侧规则，如 350 的 ShowHide_68 / 357 的 ShowHide_46）。
  List<ServiceFormPlugin> get activeShowHidePlugins => plugins
      .where(
        (p) =>
            p.type == ServiceFieldType.showHide &&
            p.showHideRule != null &&
            canWrite(p.key),
      )
      .toList(growable: false);

  /// Validate 插件解析出的日期顺序校验列表。
  List<ServiceDateOrderRule> get dateOrderRules => [
    for (final p in plugins)
      if (canWrite(p.key) && p.dateOrderRule != null) p.dateOrderRule!,
  ];

  /// schema 是否可渲染（至少一个可编辑字段）。
  bool get isRenderable => editablePlugins.isNotEmpty;

  /// 按 key 查插件。
  ServiceFormPlugin? pluginByKey(String key) => _byKey[key];

  /// 从 get-formv 的 `d` 字段与 start-data 的 [ServiceFormDefinition] 合并
  /// 构建 schema。
  ///
  /// - `d.plugins` 为 JSON 字符串（二次编码），解码后为
  ///   `{nowNum, plugins: {<key>: <plugin>}, rtplugins}`；
  /// - `d.id` / `d.form_version_id` 给出表单与版本；
  /// - 解析失败、无插件时抛 [FormatException]，禁止使用过期数据。
  factory ServiceFormSchema.build({
    required String appId,
    required Map<String, dynamic> formvD,
    required ServiceFormDefinition startData,
  }) {
    final formId =
        _firstString(formvD, const ['id', 'form_id', 'formId']) ??
        (startData.currform.isNotEmpty
            ? startData.currform.first.toString()
            : '');
    final formVersionId =
        _firstString(formvD, const [
          'form_version_id',
          'version_id',
          'formVersionId',
        ]) ??
        '';

    final allPlugins = _parseFormPlugins(
      formvD,
      formId: formId,
      formVersionId: formVersionId,
    );
    if (allPlugins.isEmpty) {
      throw const FormatException('get-formv 无可解析插件');
    }
    allPlugins.sort((a, b) => a.sort.compareTo(b.sort));

    return ServiceFormSchema(
      name: safeString(formvD['name']),
      appId: appId,
      formId: formId,
      formVersionId: formVersionId,
      plugins: allPlugins,
      auth: startData.auth,
      data: startData.data,
    );
  }

  static List<ServiceFormPlugin> _parseFormPlugins(
    Map<String, dynamic> formvD, {
    required String formId,
    required String formVersionId,
  }) {
    var pluginsRaw = formvD['plugins'];
    if (pluginsRaw is String) {
      pluginsRaw = jsonDecode(pluginsRaw);
    }
    // 结构：{nowNum, plugins: {K: P}}（真实）；容错 {plugins: [...]} / 直接 List/Map
    if (pluginsRaw is Map && pluginsRaw['plugins'] != null) {
      pluginsRaw = pluginsRaw['plugins'];
    }
    final entries = <(String?, Map<String, dynamic>)>[];
    if (pluginsRaw is List) {
      for (final item in pluginsRaw) {
        if (item is Map) {
          entries.add((null, Map<String, dynamic>.from(item)));
        }
      }
    } else if (pluginsRaw is Map) {
      for (final entry in pluginsRaw.entries) {
        if (entry.value is Map) {
          entries.add((
            entry.key.toString(),
            Map<String, dynamic>.from(entry.value as Map),
          ));
        }
      }
    }
    final result = <ServiceFormPlugin>[];
    for (final (fallbackKey, json) in entries) {
      result.add(
        ServiceFormPlugin.fromJson(
          json,
          formId: formId,
          formVersionId: formVersionId,
          fallbackKey: fallbackKey,
        ),
      );
    }
    return result;
  }

  @override
  String toString() =>
      'ServiceFormSchema(appId=$appId, formId=$formId, '
      'formVersionId=$formVersionId, plugins=${plugins.length})';
}
