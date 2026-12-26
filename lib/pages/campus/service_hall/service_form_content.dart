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
          schema.auth.containsKey(p.key) &&
          controller.isFieldVisible(p) &&
          (schema.isReadOnly(p.key) ||
              (p.type == ServiceFieldType.user &&
                  (!p.editableUser || previewOnly))) &&
          !ServiceFormSchema.placeholderTypes.contains(p.type) &&
          (controller.values[p.key] ?? '').toString().isNotEmpty,
    );
    if (infoPlugins.isEmpty) {
      return const SizedBox.shrink();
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

/// 按当前显示顺序分组，隐藏字段不占位置。每张表单单独调用。
Iterable<List<ServiceFormPlugin>> _fieldGroups(
  Iterable<ServiceFormPlugin> fields,
) sync* {
  var group = <ServiceFormPlugin>[];
  for (final field in fields) {
    if (group.isNotEmpty && group.last.type != field.type) {
      yield group;
      group = [];
    }
    group.add(field);
  }
  if (group.isNotEmpty) yield group;
}

class _ServiceFieldPane extends StatelessWidget {
  const _ServiceFieldPane({super.key, required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return StyledCard(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.fromLTRB(20, 10, 20, 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final (index, field) in children.indexed) ...[
            if (index > 0) const Divider(height: 28),
            field,
          ],
        ],
      ),
    );
  }
}

/// 不完整的表单也展示可见字段和选项。保持只读，避免在无法提交的页面重复填写。
class _ServiceFormPreview extends StatelessWidget {
  const _ServiceFormPreview({required this.controller});

  final ServiceFormController controller;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final schema = controller.schema;
    final unsupported = schema.unsupportedKeys.toSet();
    final fields = [
      for (final field in schema.editablePlugins)
        if (field.type != ServiceFieldType.user &&
            !unsupported.contains(field.key) &&
            controller.isFieldVisible(field))
          field,
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (schema.name.isNotEmpty)
          Text(schema.name, style: Theme.of(context).textTheme.titleMedium),
        _ServiceInfoCard(controller: controller, previewOnly: true),
        for (final key in unsupported)
          ListTile(
            leading: const Icon(Icons.info_outline),
            title: Text(controller.labelOfKey(key)),
            subtitle: Text(l10n.serviceFormUnsupportedField),
          ),
        for (final group in _fieldGroups(fields))
          _ServiceFieldPane(
            children: [
              for (final field in group)
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: Icon(iconForServiceFieldType(field.type)),
                  title: Text(controller.labelOf(field)),
                  subtitle: field.options.isNotEmpty
                      ? Text(
                          field.options
                              .map((option) => option.label)
                              .join(' / '),
                        )
                      : field.hint == null
                      ? null
                      : Text(field.hint!),
                ),
            ],
          ),
      ],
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
    return switch (p.type) {
      ServiceFieldType.radio => ServiceRadioField(
        plugin: p,
        value: controller.values[p.key]?.toString(),
        isRequired: required,
        onChanged: onChanged,
      ),
      ServiceFieldType.countryV2 => _ServiceCountryField(
        plugin: p,
        value: controller.values[p.key] as ServiceCountry?,
        isRequired: required,
        onChanged: onChanged,
      ),
      ServiceFieldType.selectV2 when p.multipleSelect => ServiceCheckboxField(
        plugin: p,
        values: (controller.values[p.key] as Set<String>?) ?? const <String>{},
        isRequired: required,
        onChanged: onChanged,
      ),
      ServiceFieldType.select ||
      ServiceFieldType.selectV2 => ServiceSelectField(
        plugin: p,
        value: controller.values[p.key]?.toString(),
        isRequired: required,
        hint: l10n.serviceFormSelectHint,
        onChanged: onChanged,
      ),
      ServiceFieldType.checkbox => ServiceCheckboxField(
        plugin: p,
        values: (controller.values[p.key] as Set<String>?) ?? const <String>{},
        isRequired: required,
        onChanged: onChanged,
      ),
      ServiceFieldType.calendar => ServiceCalendarField(
        plugin: p,
        value: controller.values[p.key] as DateTime?,
        isRequired: required,
        format: (d) =>
            DateFormat(p.withTime ? 'yyyy-MM-dd HH:mm' : 'yyyy-MM-dd')
                .format(d),
        onChanged: onChanged,
      ),
      ServiceFieldType.region => ServiceRegionField(
        plugin: p,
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
        plugin: p,
        files:
            (controller.values[p.key] as List?)?.whereType<File>().toList() ??
            const [],
        isRequired: required,
        hint: [
          l10n.serviceFormFileCount(p.maxCount),
          if (p.maxImageMB > 0) l10n.serviceFormFileSize(p.maxImageMB),
          if (p.imageExtensions.isNotEmpty)
            p.imageExtensions.join(' / ').toUpperCase(),
        ].join(' · '),
        addLabel: p.isImageUpload
            ? l10n.leaveAttachmentAdd
            : l10n.serviceFormAddFile,
        onChanged: onChanged,
      ),
      ServiceFieldType.multiInput => ServiceMultiInputField(
        plugin: p,
        initialValue: controller.values[p.key]?.toString() ?? '',
        isRequired: required,
        onChanged: onChanged,
      ),
      _ => ServiceInputField(
        plugin: p,
        initialValue: controller.values[p.key]?.toString() ?? '',
        isRequired: required,
        onChanged: onChanged,
      ),
    };
  }
}
