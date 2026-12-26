part of 'service_api_service.dart';

final _excludedName = RegExp(
  r'预约|测试|(?:^|[^a-z])test(?:ing)?(?:$|[^a-z])',
  caseSensitive: false,
);

/// 学校服务目录中的动态表单。同一编号只显示一条，开放状态随本次请求刷新。
typedef ServiceAppInfo = ({String appId, String title, bool available});

/// is_online=2 表示不可在线办理，0 可以办理。只展示服务端实际列出的
/// 流程表单，缺席的事项不代表停用。目录组不可用时子项也不可办理。
void _addCatalogForms(
  Map<String, ServiceAppInfo> forms,
  List rows, {
  bool parentAvailable = true,
}) {
  for (final row in rows.whereType<Map>()) {
    final name = safeString(row['name']).trim();
    if (safeInt(row['source_type']) != 0 || _excludedName.hasMatch(name)) {
      continue;
    }
    final available = parentAvailable && safeInt(row['is_online']) != 2;
    if (safeInt(row['is_folder']) == 1) {
      final children = row['apps'];
      if (children is List) {
        _addCatalogForms(forms, children, parentAvailable: available);
      }
      continue;
    }
    final id = safeInt(row['id']);
    if (id > 0 && name.isNotEmpty && safeInt(row['type']) == 1) {
      forms['$id'] = (appId: '$id', title: name, available: available);
    }
  }
}

/// 从 select-department 响应中提取部门 id：
/// `d.depart` 列表中 select==1 项的 college；兜底首项 college / 各候选键。
String? _extractDepartId(dynamic d) {
  String? pickCollege(dynamic item) {
    if (item is! Map) return null;
    for (final k in const [
      'college',
      'depart_id',
      'department_id',
      'value',
      'id',
    ]) {
      final v = item[k];
      if (v != null && v.toString().isNotEmpty && v.toString() != '0') {
        return v.toString();
      }
    }
    return null;
  }

  if (d is Map) {
    final depart = d['depart'];
    if (depart is List && depart.isNotEmpty) {
      for (final item in depart) {
        if (item is Map && safeInt(item['select']) == 1) {
          final id = pickCollege(item);
          if (id != null) return id;
        }
      }
      return pickCollege(depart.first);
    }
    final direct = pickCollege(d);
    if (direct != null) return direct;
    final list = d['list'] ?? d['data'];
    if (list is List && list.isNotEmpty) return pickCollege(list.first);
  } else if (d is List && d.isNotEmpty) {
    return pickCollege(d.first);
  }
  return null;
}

/// 学校网页按 qs 的索引方式编码下拉框等结构化依赖项。
void _encodeParameter(Map<String, String> fields, String name, Object? value) {
  if (value is List) {
    for (var i = 0; i < value.length; i++) {
      _encodeParameter(fields, '$name[$i]', value[i]);
    }
  } else if (value is Map) {
    for (final entry in value.entries) {
      _encodeParameter(fields, '$name[${entry.key}]', entry.value);
    }
  } else {
    fields[name] = safeString(value);
  }
}

/// 上传附件信息（对应 File_71 数组元素）。
///
/// 真实结构：`{"name": "图片1.png", "url": "https://service.scu.edu.cn/site/attach/auth-download?file_id=1774464", "id": 1774464}`
class ServiceAttachment {
  final String name;
  final String url;
  final String id;

  const ServiceAttachment({
    required this.name,
    required this.url,
    required this.id,
  });

  /// 组装成 File_71 提交数组元素。
  Map<String, dynamic> toFormData() => {'name': name, 'url': url, 'id': id};
}
