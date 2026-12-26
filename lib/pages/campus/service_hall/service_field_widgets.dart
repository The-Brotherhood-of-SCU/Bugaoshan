/// 办事大厅通用表单的字段组件。
///
/// 每个组件对应一种 [ServiceFieldType]，统一用 [CardWithTitle] 卡片外观
/// （与办事大厅各页面一致），通过回调向页面汇报值变化。
/// 必填字段标题带红色 `*`（由 `isRequired` 参数驱动，来自服务端 auth）。
library;

import 'dart:io';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import 'package:bugaoshan/scu_backend/service_hall/service_plugin_models.dart';
import 'package:bugaoshan/l10n/app_localizations.dart';
import 'package:bugaoshan/platform/platform_adapter.dart';
import 'package:bugaoshan/utils/app_log.dart';
import 'package:bugaoshan/theme_shape.dart';
import 'package:bugaoshan/widgets/common/service_region_picker.dart';
import 'package:bugaoshan/widgets/common/styled_card.dart';

part 'service_file_field.dart';

/// 字段类型的默认图标（服务端不下发图标，按类型给 Material 默认）。
IconData iconForServiceFieldType(ServiceFieldType type) {
  return switch (type) {
    ServiceFieldType.input => Icons.edit_outlined,
    ServiceFieldType.multiInput => Icons.edit_note_outlined,
    ServiceFieldType.radio => Icons.radio_button_checked_outlined,
    ServiceFieldType.select => Icons.arrow_drop_down_circle_outlined,
    ServiceFieldType.selectV2 => Icons.arrow_drop_down_circle_outlined,
    ServiceFieldType.checkbox => Icons.check_box_outlined,
    ServiceFieldType.calendar => Icons.schedule_outlined,
    ServiceFieldType.region => Icons.place_outlined,
    ServiceFieldType.file => Icons.attach_file_outlined,
    ServiceFieldType.dataSource => Icons.support_agent_outlined,
    ServiceFieldType.user => Icons.badge_outlined,
    _ => Icons.tune_outlined,
  };
}

/// 字段卡片外壳：标题 + 必填标记 + 内容。
class ServiceFieldCard extends StatelessWidget {
  final String label;
  final bool isRequired;
  final IconData icon;
  final Widget child;

  const ServiceFieldCard({
    super.key,
    required this.label,
    required this.isRequired,
    required this.icon,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    return CardWithTitle(
      title: label,
      icon: Icon(icon),
      requiredMark: isRequired,
      child: child,
    );
  }
}

/// 单选字段（Radio）。
class ServiceRadioField extends StatelessWidget {
  final ServiceFormPlugin plugin;
  final String? value;
  final bool isRequired;
  final ValueChanged<String> onChanged;

  const ServiceRadioField({
    super.key,
    required this.plugin,
    required this.value,
    required this.isRequired,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return ServiceFieldCard(
      label: plugin.label,
      isRequired: isRequired,
      icon: iconForServiceFieldType(plugin.type),
      child: RadioGroup<String>(
        groupValue: value,
        onChanged: (v) {
          if (v != null) onChanged(v);
        },
        child: Column(
          children: [
            for (final opt in plugin.options)
              RadioListTile<String>(
                value: opt.value,
                title: Text(opt.label),
                dense: true,
                contentPadding: EdgeInsets.zero,
              ),
          ],
        ),
      ),
    );
  }
}

/// 下拉选择字段（Select）。
class ServiceSelectField extends StatelessWidget {
  final ServiceFormPlugin plugin;
  final String? value;
  final bool isRequired;
  final String hint;
  final ValueChanged<String> onChanged;

  const ServiceSelectField({
    super.key,
    required this.plugin,
    required this.value,
    required this.isRequired,
    required this.hint,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return ServiceFieldCard(
      label: plugin.label,
      isRequired: isRequired,
      icon: iconForServiceFieldType(plugin.type),
      child: DropdownButtonFormField<String>(
        isExpanded: true,
        initialValue: plugin.options.any((o) => o.value == value)
            ? value
            : null,
        decoration: InputDecoration(
          hintText: plugin.hint ?? hint,
          border: const OutlineInputBorder(),
          isDense: true,
        ),
        items: [
          for (final opt in plugin.options)
            DropdownMenuItem(value: opt.value, child: Text(opt.label)),
        ],
        onChanged: (v) {
          if (v != null) onChanged(v);
        },
      ),
    );
  }
}

/// 多选字段（Checkbox）。
class ServiceCheckboxField extends StatelessWidget {
  final ServiceFormPlugin plugin;
  final Set<String> values;
  final bool isRequired;
  final ValueChanged<Set<String>> onChanged;

  const ServiceCheckboxField({
    super.key,
    required this.plugin,
    required this.values,
    required this.isRequired,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return ServiceFieldCard(
      label: plugin.label,
      isRequired: isRequired,
      icon: iconForServiceFieldType(plugin.type),
      child: Column(
        children: [
          for (final opt in plugin.options)
            CheckboxListTile(
              value: values.contains(opt.value),
              title: Text(opt.label),
              dense: true,
              contentPadding: EdgeInsets.zero,
              controlAffinity: ListTileControlAffinity.leading,
              onChanged: (checked) {
                final next = {...values};
                if (checked ?? false) {
                  next.add(opt.value);
                } else {
                  next.remove(opt.value);
                }
                onChanged(next);
              },
            ),
        ],
      ),
    );
  }
}

/// 日期字段（Calendar）。
class ServiceCalendarField extends StatelessWidget {
  final ServiceFormPlugin plugin;
  final DateTime? value;
  final bool isRequired;
  final String Function(DateTime) format;
  final ValueChanged<DateTime> onChanged;

  const ServiceCalendarField({
    super.key,
    required this.plugin,
    required this.value,
    required this.isRequired,
    required this.format,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final first = plugin.firstDate ?? DateTime(1900);
    final last = plugin.lastDate ?? DateTime(2100, 12, 31);
    final initial = value ?? now;
    return ServiceFieldCard(
      label: plugin.label,
      isRequired: isRequired,
      icon: iconForServiceFieldType(plugin.type),
      child: ListTile(
        leading: const Icon(Icons.event_outlined),
        title: Text(
          value == null
              ? (plugin.hint ??
                    AppLocalizations.of(context)!.serviceFormSelectHint)
              : format(value!),
          style: value == null
              ? Theme.of(context).textTheme.bodyMedium?.copyWith(
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                )
              : null,
        ),
        trailing: const Icon(Icons.chevron_right),
        contentPadding: EdgeInsets.zero,
        onTap: () async {
          final picked = await showDatePicker(
            context: context,
            initialDate: initial.isBefore(first)
                ? first
                : initial.isAfter(last)
                ? last
                : initial,
            firstDate: first,
            lastDate: last,
          );
          if (picked == null || !context.mounted) return;
          if (!plugin.withTime) {
            onChanged(picked);
            return;
          }
          final time = await showTimePicker(
            context: context,
            initialTime: TimeOfDay.fromDateTime(initial),
          );
          if (time != null && context.mounted) {
            onChanged(
              DateTime(
                picked.year,
                picked.month,
                picked.day,
                time.hour,
                time.minute,
              ),
            );
          }
        },
      ),
    );
  }
}

/// 单行文本字段（Input）。内部持有 controller，通过 [onChanged] 上报。
class ServiceInputField extends StatefulWidget {
  final ServiceFormPlugin plugin;
  final String initialValue;
  final bool isRequired;
  final ValueChanged<String> onChanged;

  const ServiceInputField({
    super.key,
    required this.plugin,
    this.initialValue = '',
    required this.isRequired,
    required this.onChanged,
  });

  @override
  State<ServiceInputField> createState() => _ServiceInputFieldState();
}

class _ServiceInputFieldState extends State<ServiceInputField> {
  late final TextEditingController _controller;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(text: widget.initialValue);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ServiceFieldCard(
      label: widget.plugin.label,
      isRequired: widget.isRequired,
      icon: iconForServiceFieldType(widget.plugin.type),
      child: TextField(
        controller: _controller,
        maxLength: widget.plugin.maxLength > 0 ? widget.plugin.maxLength : null,
        keyboardType: switch (widget.plugin.component) {
          'dIntegerInput' || 'dNumericInput' => TextInputType.number,
          'dPhoneNumber' => TextInputType.phone,
          _ => TextInputType.text,
        },
        decoration: InputDecoration(
          hintText: widget.plugin.hint,
          border: const OutlineInputBorder(),
          isDense: true,
        ),
        onChanged: widget.onChanged,
      ),
    );
  }
}

/// 多行文本字段（MultiInput）。
class ServiceMultiInputField extends StatefulWidget {
  final ServiceFormPlugin plugin;
  final String initialValue;
  final bool isRequired;
  final ValueChanged<String> onChanged;

  const ServiceMultiInputField({
    super.key,
    required this.plugin,
    this.initialValue = '',
    required this.isRequired,
    required this.onChanged,
  });

  @override
  State<ServiceMultiInputField> createState() => _ServiceMultiInputFieldState();
}

class _ServiceMultiInputFieldState extends State<ServiceMultiInputField> {
  late final TextEditingController _controller;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(text: widget.initialValue);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ServiceFieldCard(
      label: widget.plugin.label,
      isRequired: widget.isRequired,
      icon: iconForServiceFieldType(widget.plugin.type),
      child: TextField(
        controller: _controller,
        maxLines: 3,
        maxLength: widget.plugin.maxLength > 0 ? widget.plugin.maxLength : null,
        decoration: InputDecoration(
          hintText: widget.plugin.hint,
          border: const OutlineInputBorder(),
        ),
        onChanged: widget.onChanged,
      ),
    );
  }
}

/// 地区字段（Region，包装 [ServiceRegionPicker]）。
class ServiceRegionField extends StatelessWidget {
  final ServiceFormPlugin plugin;
  final ServiceRegionSelection? value;
  final bool isRequired;
  final List<ServiceRegionNode> provinces;
  final ServiceRegionLabels labels;
  final ValueChanged<ServiceRegionSelection> onChanged;

  const ServiceRegionField({
    super.key,
    required this.plugin,
    required this.value,
    required this.isRequired,
    required this.provinces,
    required this.labels,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return ServiceFieldCard(
      label: plugin.label,
      isRequired: isRequired,
      icon: iconForServiceFieldType(plugin.type),
      child: ServiceRegionPicker(
        provinces: provinces,
        depth: plugin.regionDepth,
        initial: value,
        labels: labels,
        onChanged: onChanged,
      ),
    );
  }
}
