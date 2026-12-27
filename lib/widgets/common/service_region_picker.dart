import 'package:flutter/material.dart';
import 'package:bugaoshan/theme_shape.dart';
import 'package:bugaoshan/scu_backend/service_hall/form/models/service_region.dart';

export 'package:bugaoshan/scu_backend/service_hall/form/models/service_region.dart';

/// 省市区三级级联选择器文案（可本地化）。
class ServiceRegionLabels {
  final String province;
  final String city;
  final String area;
  final String selectHint;
  final String detailHint;
  final String pickProvince;
  final String pickCity;
  final String pickArea;

  const ServiceRegionLabels({
    this.province = '省',
    this.city = '市',
    this.area = '区县',
    this.selectHint = '请选择',
    this.detailHint = '详细地址（街道、门牌号等）',
    this.pickProvince = '选择省份',
    this.pickCity = '选择城市',
    this.pickArea = '选择区县',
  });
}

/// 省市区三级级联选择器。
///
/// 数据由外部传入（[provinces]，本地内置行政区划数据库）。
/// 用户逐级选择省 → 市 → 区县，并填写详细地址。
/// 文案可用 [labels] 本地化，默认中文。
class ServiceRegionPicker extends StatefulWidget {
  const ServiceRegionPicker({
    super.key,
    required this.provinces,
    this.initial,
    this.onChanged,
    this.labels = const ServiceRegionLabels(),
    this.depth = 4,
  });

  final List<ServiceRegionNode> provinces;
  final ServiceRegionSelection? initial;
  final ValueChanged<ServiceRegionSelection>? onChanged;
  final ServiceRegionLabels labels;

  /// limitval=2 只取前两级。直辖市的区是第二级，按网页规则填入 city。
  final int depth;

  @override
  State<ServiceRegionPicker> createState() => _ServiceRegionPickerState();
}

class _ServiceRegionPickerState extends State<ServiceRegionPicker> {
  late final TextEditingController _detailsController;
  ServiceRegionNode? _province;
  ServiceRegionNode? _city;
  ServiceRegionNode? _area;

  @override
  void initState() {
    super.initState();
    _province = widget.initial?.province;
    _city = widget.initial?.city;
    _area = widget.initial?.area;
    _detailsController = TextEditingController(
      text: widget.initial?.details ?? '',
    );
  }

  @override
  void didUpdateWidget(ServiceRegionPicker oldWidget) {
    super.didUpdateWidget(oldWidget);
    final initial = widget.initial;
    if (initial == oldWidget.initial) return;
    _province = initial?.province;
    _city = initial?.city;
    _area = initial?.area;
    final details = initial?.details ?? '';
    if (_detailsController.text != details) _detailsController.text = details;
  }

  @override
  void dispose() {
    _detailsController.dispose();
    super.dispose();
  }

  void _emit() {
    widget.onChanged?.call(
      ServiceRegionSelection(
        province: _province,
        city: _city,
        area: _area,
        details: _detailsController.text,
      ),
    );
  }

  Future<void> _pickProvince() async {
    final sel = await showModalBottomSheet<ServiceRegionNode>(
      context: context,
      builder: (ctx) => _RegionListSheet(
        title: widget.labels.pickProvince,
        nodes: widget.provinces,
        selectedValue: _province?.value,
      ),
    );
    if (sel == null || !mounted) return;
    setState(() {
      _province = sel;
      _city = null;
      _area = null;
    });
    _emit();
  }

  /// 直辖市：省的 children 直接是区（如北京/上海），无"市"这一级。
  bool get _isMunicipality =>
      (_province?.isMunicipality ?? false) && (_province?.hasChildren ?? false);

  /// 是否需要显示"市"列：普通省（省有 children 且非直辖市）。
  bool get _needsCity {
    final p = _province;
    return widget.depth >= 2 &&
        p != null &&
        p.hasChildren &&
        (widget.depth == 2 || !_isMunicipality);
  }

  /// 是否需要显示"区"列：
  /// - 直辖市：需要（省.children 就是区）
  /// - 普通省：已选市且市有 children（排除直筒子市，如东莞/中山/济源）
  bool get _needsArea =>
      widget.depth >= 3 && (_isMunicipality || (_city?.hasChildren ?? false));

  Future<void> _pickCity() async {
    final p = _province;
    if (p == null || !_needsCity) return;
    final sel = await showModalBottomSheet<ServiceRegionNode>(
      context: context,
      builder: (ctx) => _RegionListSheet(
        title: _isMunicipality
            ? widget.labels.pickArea
            : widget.labels.pickCity,
        nodes: p.children,
        selectedValue: _city?.value,
      ),
    );
    if (sel == null || !mounted) return;
    setState(() {
      _city = sel;
      _area = null;
    });
    _emit();
  }

  Future<void> _pickArea() async {
    // 直辖市：从省.children 选区（省.children 就是区列表）。
    if (_isMunicipality) {
      final p = _province!;
      if (!p.hasChildren) return;
      final sel = await showModalBottomSheet<ServiceRegionNode>(
        context: context,
        builder: (ctx) => _RegionListSheet(
          title: widget.labels.pickArea,
          nodes: p.children,
          selectedValue: _area?.value,
        ),
      );
      if (sel == null || !mounted) return;
      setState(() => _area = sel);
      _emit();
      return;
    }
    // 普通省：从市.children 选区。
    final c = _city;
    if (c == null || c.children.isEmpty) return;
    final sel = await showModalBottomSheet<ServiceRegionNode>(
      context: context,
      builder: (ctx) => _RegionListSheet(
        title: widget.labels.pickArea,
        nodes: c.children,
        selectedValue: _area?.value,
      ),
    );
    if (sel == null || !mounted) return;
    setState(() => _area = sel);
    _emit();
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // 省/市/区按需竖排，保证窄屏下选中值完整显示。
        // 省列总是显示；市/区列根据结构自适应：
        // - 普通省：省→市→区
        // - 直辖市：省→区（隐藏市列）
        // - 香港/澳门（省无 children）：只选省
        // - 直筒子市（市无 children）：省→市（隐藏区列）
        _SelectorTile(
          label: widget.labels.province,
          value: _province?.label,
          selectHint: widget.labels.selectHint,
          onTap: _pickProvince,
        ),
        if (_needsCity) ...[
          const SizedBox(height: 8),
          _SelectorTile(
            label: _isMunicipality ? widget.labels.area : widget.labels.city,
            value: _city?.label,
            selectHint: widget.labels.selectHint,
            onTap: _pickCity,
          ),
        ],
        if (_needsArea) ...[
          const SizedBox(height: 8),
          _SelectorTile(
            label: widget.labels.area,
            value: _area?.label,
            selectHint: widget.labels.selectHint,
            onTap: _pickArea,
          ),
        ],
        if (widget.depth == 4) ...[
          const SizedBox(height: 12),
          TextField(
            controller: _detailsController,
            onChanged: (_) => _emit(),
            decoration: InputDecoration(
              hintText: widget.labels.detailHint,
              border: const OutlineInputBorder(),
              isDense: true,
            ),
          ),
        ],
      ],
    );
  }
}

class _SelectorTile extends StatelessWidget {
  final String label;
  final String? value;
  final String selectHint;
  final VoidCallback onTap;

  const _SelectorTile({
    required this.label,
    required this.value,
    required this.onTap,
    this.selectHint = '请选择',
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(AppShapes.small),
      child: InputDecorator(
        decoration: InputDecoration(
          labelText: label,
          border: const OutlineInputBorder(),
          isDense: true,
          suffixIcon: const Icon(Icons.arrow_drop_down),
        ),
        child: Text(
          value ?? selectHint,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            color: value == null
                ? Theme.of(context).hintColor
                : Theme.of(context).textTheme.bodyMedium?.color,
          ),
        ),
      ),
    );
  }
}

class _RegionListSheet extends StatelessWidget {
  final String title;
  final List<ServiceRegionNode> nodes;
  final String? selectedValue;

  const _RegionListSheet({
    required this.title,
    required this.nodes,
    this.selectedValue,
  });

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: SizedBox(
        height: 400,
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.all(12),
              child: Text(
                title,
                style: Theme.of(context).textTheme.titleMedium
                    ?.copyWith(fontWeight: FontWeight.w600),
              ),
            ),
            const Divider(height: 1),
            Expanded(
              child: ListView.builder(
                itemCount: nodes.length,
                itemBuilder: (context, i) {
                  final node = nodes[i];
                  final selected = node.value == selectedValue;
                  return ListTile(
                    title: Text(node.label),
                    trailing: selected
                        ? Icon(
                            Icons.check,
                            color: Theme.of(context).colorScheme.primary,
                          )
                        : null,
                    selected: selected,
                    onTap: () => Navigator.pop(context, node),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}
