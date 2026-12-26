part of 'service_form_page.dart';

/// 身份预填信息卡，已适配的表单还可展示数据源带出的辅导员等信息。
class _ServiceInfoCard extends StatelessWidget {
  final ServiceFormController controller;
  final bool previewOnly;

  const _ServiceInfoCard({required this.controller, this.previewOnly = false});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final schema = controller.schema;
    final infoPlugins = schema.plugins.where(
      (p) =>
          p.type == ServiceFieldType.user &&
          !schema.isSuppressed(p.key) &&
          ((controller.values[p.key] ?? schema.data[p.key])
                  ?.toString()
                  .isNotEmpty ??
              false),
    );
    // setplugin 分发型 DataSource 不在信息卡展示（其效果经目标字段呈现，
    // 如 337 的年级）；单值型（辅导员）正常展示
    final dsPlugins = schema.dataSourcePlugins.where(
      (p) => !previewOnly && p.dataSource?.isSetPlugin != true,
    );
    if (infoPlugins.isEmpty && dsPlugins.isEmpty) {
      return const SizedBox.shrink();
    }
    String dsLabel(ServiceFormPlugin p) {
      final ref = p.dataSource;
      if (ref != null && ref.resultKey.isNotEmpty && !ref.isSetPlugin) {
        final target = schema.pluginByKey(ref.resultKey);
        if (target != null && target.label.isNotEmpty) return target.label;
      }
      return controller.labelOf(p);
    }

    return CardWithTitle(
      title: l10n.leaveInfo,
      icon: const Icon(Icons.badge_outlined),
      child: Column(
        children: [
          for (final p in infoPlugins)
            _readonlyRow(
              context,
              controller.labelOf(p),
              controller.values[p.key]?.toString() ??
                  schema.data[p.key]?.toString() ??
                  '',
              iconForServiceFieldType(p.type),
            ),
          for (final p in dsPlugins)
            _readonlyRow(
              context,
              dsLabel(p),
              controller.values[p.key]?.toString() ?? '',
              iconForServiceFieldType(p.type),
            ),
        ],
      ),
    );
  }

  Widget _readonlyRow(
    BuildContext context,
    String label,
    String value,
    IconData icon,
  ) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          Icon(icon, size: 18, color: Theme.of(context).colorScheme.primary),
          const SizedBox(width: 8),
          SizedBox(
            width: 64,
            child: Text(
              label,
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
            ),
          ),
          Expanded(
            child: Text(
              value.isEmpty ? '—' : value,
              style: Theme.of(context).textTheme.bodyMedium,
            ),
          ),
        ],
      ),
    );
  }
}

/// 按插件类型选择输入组件。字段值由外层编辑器管理，改变后重新计算显隐与必填。
class _ServiceFormField extends StatelessWidget {
  final ServiceFormPlugin plugin;
  final ServiceFormController controller;
  final List<ServiceRegionNode> regions;
  final ValueChanged<Object?> onChanged;

  const _ServiceFormField({
    super.key,
    required this.plugin,
    required this.controller,
    required this.regions,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final p = plugin;
    final required = controller.isFieldRequired(p.key);
    // 标签：服务端 label > override > key（labelOf 结果回填，卡片直接展示）
    final display = ServiceFormPlugin(
      key: p.key,
      type: p.type,
      label: controller.labelOf(p),
      sort: p.sort,
      options: p.options,
      hint: p.hint,
      maxCount: p.maxCount,
      dataSource: p.dataSource,
      raw: p.raw,
    );
    return switch (p.type) {
      ServiceFieldType.radio => ServiceRadioField(
        plugin: display,
        value: controller.values[p.key]?.toString(),
        isRequired: required,
        onChanged: onChanged,
      ),
      ServiceFieldType.select ||
      ServiceFieldType.selectV2 => ServiceSelectField(
        plugin: display,
        value: controller.values[p.key]?.toString(),
        isRequired: required,
        hint: l10n.serviceFormSelectHint,
        onChanged: onChanged,
      ),
      ServiceFieldType.checkbox => ServiceCheckboxField(
        plugin: display,
        values: (controller.values[p.key] as Set<String>?) ?? const <String>{},
        isRequired: required,
        onChanged: onChanged,
      ),
      ServiceFieldType.calendar => ServiceCalendarField(
        plugin: display,
        value: controller.values[p.key] as DateTime?,
        isRequired: required,
        format: (d) => DateFormat('yyyy-MM-dd').format(d),
        onChanged: onChanged,
      ),
      ServiceFieldType.region => ServiceRegionField(
        plugin: display,
        value: controller.values[p.key] as ServiceRegionSelection?,
        isRequired: required,
        provinces: regions,
        labels: ServiceRegionLabels(
          province: l10n.regionProvince,
          city: l10n.regionCity,
          area: l10n.regionArea,
          selectHint: l10n.regionSelectHint,
          detailHint: l10n.regionDetailHint,
          pickProvince: l10n.regionPickProvince,
          pickCity: l10n.regionPickCity,
          pickArea: l10n.regionPickArea,
        ),
        onChanged: onChanged,
      ),
      ServiceFieldType.file => ServiceFileField(
        plugin: display,
        files:
            (controller.values[p.key] as List?)?.whereType<File>().toList() ??
            const [],
        isRequired: required,
        hint: l10n.leaveAttachmentHint,
        addLabel: l10n.leaveAttachmentAdd,
        onChanged: onChanged,
      ),
      ServiceFieldType.multiInput => ServiceMultiInputField(
        plugin: display,
        initialValue: controller.values[p.key]?.toString() ?? '',
        isRequired: required,
        onChanged: onChanged,
      ),
      _ => ServiceInputField(
        plugin: display,
        initialValue: controller.values[p.key]?.toString() ?? '',
        isRequired: required,
        onChanged: onChanged,
      ),
    };
  }
}
