/// 地区节点（省/市/区县），对应办事大厅 dRegion 组件的节点结构。
class ServiceRegionNode {
  final String label;
  final String value;
  final List<ServiceRegionNode> children;

  /// 原始 children 是否为 List（而非 dict）。
  ///
  /// 用于可靠区分直辖市和普通省：
  /// - 直辖市（北京/上海/天津/重庆）：省.children 是 **list**（区）
  /// - 在线接口普通省（河北/广东…）：省.children 是 **dict**（市，key 为序号）
  /// - 本地 modood 普通省：省.children 是 **list**（市，市有 children）
  /// - 香港/澳门/台湾：省无 children 或为 dict
  ///
  /// 只靠"children 是否全无下级"无法区分——普通省可能混入直筒子市
  /// （如广东的东莞/中山无区），导致误判为直辖市。
  final bool childrenIsList;

  const ServiceRegionNode({
    required this.label,
    required this.value,
    this.children = const [],
    this.childrenIsList = false,
  });

  bool get hasChildren => children.isNotEmpty;

  /// 是否为直辖市（省的直接 children 是区，无"市"这一级）。
  ///
  /// 判断依据：children 是 list 且所有元素（区）都没有下级。
  /// - 北京（list 区）：true
  /// - 广东（dict 市，即使混入东莞直筒子市）：false
  /// - 本地 modood 省（list 市，市有区）：false
  /// - 香港（无 children）：false
  bool get isMunicipality {
    if (!childrenIsList || children.isEmpty) return false;
    return !children.every((c) => c.hasChildren);
  }

  /// 完整保留树结构（不按 depth 截断）。
  ///
  /// 数据结构可能为：
  /// - 在线接口普通省：省 → children(dict 市) → children(list 区)（三级）
  /// - 在线接口直辖市：省 → children(list 区)（两级，无市）
  /// - 本地 modood（已剥离街道级）：省 → 市 → 区（三级，街道由用户手填详细地址）
  /// - 香港/澳门：省无 children（Region_80 选到省即可）
  /// - 直筒子市（东莞/中山/济源）：市无 children
  ///
  /// children 兼容 list 和 dict 两种形式。完整解析，由 picker 根据
  /// `childrenIsList` 与 children 内容自适应，避免 depth 截断破坏判断。
  factory ServiceRegionNode.fromJson(Map<String, dynamic> json) {
    final rawChildren = json['children'];
    return ServiceRegionNode(
      // region_data.json（modood pcas-code）字段名为 code/name；
      // 在线接口 /api/dictionary/province 字段名为 value/label。
      label: (json['name'] ?? json['label'] ?? '').toString(),
      value: normalizeRegionCode(
        (json['code'] ?? json['value'] ?? '').toString(),
      ),
      children: _parseChildren(rawChildren),
      childrenIsList: rawChildren is List,
    );
  }

  /// 解析 children：支持 list（`[{...}]`）和 dict（`{"1": {...}, "2": {...}}`）。
  ///
  /// 注意：不要用 `whereType<Map<String, dynamic>>()`——dart:convert 解码出的
  /// `_Map` 是 `Map<String, dynamic>` 的实现，但 `whereType` 的泛型运行时检查
  /// 在某些 Dart 版本/平台下不可靠，可能导致 children 被静默丢弃，进而让
  /// `isMunicipality` 误判。这里改用显式的 `is Map` + `cast`。
  static List<ServiceRegionNode> _parseChildren(dynamic raw) {
    if (raw is List) {
      return raw
          // ignore: prefer_iterable_wheretype
          .where((e) => e is Map)
          .map((e) => ServiceRegionNode.fromJson(e as Map<String, dynamic>))
          .toList(growable: false);
    }
    if (raw is Map) {
      return raw.values
          // ignore: prefer_iterable_wheretype
          .where((e) => e is Map)
          .map((e) => ServiceRegionNode.fromJson(e as Map<String, dynamic>))
          .toList(growable: false);
    }
    return const [];
  }
}

/// 将行政区划代码补全为 6 位（办事大厅 Region_80 的 value 格式）。
///
/// 本地数据库（modood 行政区划库）使用 2/4/6 位变长码：
/// - 省级 `11` → `110000`
/// - 市级 `1101` → `110100`
/// - 区级 `110101` 保持
/// 办事大厅抓包中 value 为 6 位完整区划代码（如 `440111`）。
String normalizeRegionCode(String code) {
  final trimmed = code.trim();
  if (trimmed.length >= 6) return trimmed;
  return trimmed.padRight(6, '0');
}

/// 已选地区。
class ServiceRegionSelection {
  final ServiceRegionNode? province;
  final ServiceRegionNode? city;
  final ServiceRegionNode? area;
  final String details;

  const ServiceRegionSelection({
    this.province,
    this.city,
    this.area,
    this.details = '',
  });

  factory ServiceRegionSelection.fromFormData(Map data) {
    ServiceRegionNode? node(String key) {
      final row = data[key];
      if (row is! Map<String, dynamic> || (row['value'] ?? '') == '') {
        return null;
      }
      return ServiceRegionNode.fromJson(row);
    }

    return ServiceRegionSelection(
      province: node('province'),
      city: node('city'),
      area: node('area'),
      details: data['details']?.toString() ?? '',
    );
  }

  bool get isEmpty =>
      province == null && city == null && area == null && details.isEmpty;

  /// 服务器的 limitval 限制选择层级。直辖市的区在字典中直接属于省级节点。
  bool isComplete(int depth) {
    final p = province;
    if (p == null) return false;
    if (depth >= 2 && p.hasChildren) {
      if (depth == 2 || !p.isMunicipality) {
        if (city == null) return false;
        if (depth >= 3 && city!.hasChildren && area == null) return false;
      } else if (area == null) {
        return false;
      }
    }
    return depth < 4 || details.trim().isNotEmpty;
  }

  /// 组装成办事大厅 Region_80 的提交结构。
  Map<String, dynamic> toRegionData({int depth = 4}) {
    final p = province?.label ?? '';
    final c = depth >= 2 ? city?.label ?? '' : '';
    final a = depth >= 3 ? area?.label ?? '' : '';
    final d = depth == 4 ? details.trim() : '';
    return {
      'province': {'label': p, 'value': province?.value ?? ''},
      'city': {'label': c, 'value': depth >= 2 ? city?.value ?? '' : ''},
      'area': {'label': a, 'value': depth >= 3 ? area?.value ?? '' : ''},
      'details': d,
      'address': [
        if (p.isNotEmpty) p,
        if (c.isNotEmpty) c,
        if (a.isNotEmpty) a,
        if (d.isNotEmpty) d,
      ].join('/'),
    };
  }

  String get displayText {
    final parts = <String>[
      if (province != null) province!.label,
      if (city != null) city!.label,
      if (area != null) area!.label,
      if (details.isNotEmpty) details,
    ];
    return parts.join('/');
  }
}
