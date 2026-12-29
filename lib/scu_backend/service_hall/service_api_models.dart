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

/// 服务端返回的候选审批人。
class ServiceApproverUser {
  final String uid;
  final String name;
  final String departName;

  const ServiceApproverUser({
    required this.uid,
    required this.name,
    this.departName = '',
  });

  static ServiceApproverUser? tryParse(Object? raw) {
    if (raw is! Map) return null;
    final uid = safeString(raw['uid']).trim();
    if (uid.isEmpty) return null;
    return ServiceApproverUser(
      uid: uid,
      name: safeString(raw['name']).trim(),
      departName: safeString(raw['depart_name']).trim(),
    );
  }
}

/// 提交流程返回 `e=10100` 时需要指定审批人的节点。
class ServiceApproverNode {
  final String nodeKey;
  final String? subprocessIndex;
  final String nodeName;
  final bool selectable;
  final List<ServiceApproverUser> users;
  final bool limitNumber;
  final int minNumber;
  final int maxNumber;
  final int smsPermit;

  const ServiceApproverNode({
    required this.nodeKey,
    this.subprocessIndex,
    required this.nodeName,
    required this.selectable,
    required this.users,
    this.limitNumber = false,
    this.minNumber = 0,
    this.maxNumber = 0,
    this.smsPermit = 0,
  });

  /// 与网页端 `examAddSetKey` 一致：区分同 `node_key` 的不同子流程实例。
  String get compositeKey => '$nodeKey\$@\$$subprocessIndex';

  static List<ServiceApproverNode> parseList(Object? d) {
    if (d is! Map) return const [];
    final rawNodes = d['nodes'];
    if (rawNodes is! List) return const [];
    final result = <ServiceApproverNode>[];
    for (final raw in rawNodes.whereType<Map>()) {
      final nodeKey = safeString(raw['node_key']).trim();
      if (nodeKey.isEmpty) continue;
      final rawSub = raw['subprocessIndex'];
      final subprocessIndex =
          rawSub == null || rawSub.toString().isEmpty
              ? null
              : rawSub.toString();
      final rawUsers = raw['users'];
      final users = rawUsers is List
          ? rawUsers
              .map(ServiceApproverUser.tryParse)
              .whereType<ServiceApproverUser>()
              .toList()
          : const <ServiceApproverUser>[];
      result.add(
        ServiceApproverNode(
          nodeKey: nodeKey,
          subprocessIndex: subprocessIndex,
          nodeName: safeString(raw['node_name']).trim(),
          selectable: safeBool(raw['special_approver']),
          users: users,
          limitNumber: safeBool(raw['limitNumber']),
          minNumber: safeInt(raw['minNumber']),
          maxNumber: safeInt(raw['maxNumber']),
          smsPermit: safeInt(raw['sms_permit']),
        ),
      );
    }
    return result;
  }
}

/// 用户选定的节点审批人，提交时序列化为 `data.special_approver`。
class ServiceApproverSelection {
  final String nodeKey;
  final String? subprocessIndex;
  final List<String> uids;
  final int smsSend;

  const ServiceApproverSelection({
    required this.nodeKey,
    this.subprocessIndex,
    required this.uids,
    this.smsSend = 0,
  });

  Map<String, dynamic> toJson() => {
    'node_key': nodeKey,
    if (subprocessIndex != null) 'subprocessIndex': subprocessIndex,
    'uids': uids,
    if (smsSend != 0) 'sms_send': smsSend,
  };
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
