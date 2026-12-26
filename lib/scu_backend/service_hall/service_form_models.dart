import 'dart:convert';

/// 办事大厅动态表单定义（`/site/form/start-data` 响应）
///
/// 权限和预填值按表单编号隔离。组件定义由 get-formv 返回。
class ServiceFormDefinition {
  /// 当前生效的表单 id 列表（如 [1419]）。
  final List<dynamic> currform;

  /// 字段 key → 权限。权限值如 `require` / `writable` / `readable` /
  /// `front_readonly`。
  final Map<String, String> auth;

  /// 字段 key → 已填值（如用户自动带出的学号、姓名等）。
  final Map<String, dynamic> data;

  /// 同一发起节点还需填写的其他表单，各自拥有独立字段命名空间。
  final List<ServiceFormDefinition> additionalForms;

  ServiceFormDefinition({
    required this.currform,
    this.additionalForms = const [],
    required this.auth,
    required this.data,
  });

  /// 解析 start-data 的 `d` 字段。
  factory ServiceFormDefinition.fromJson(Map<String, dynamic> json) {
    final raw = json['currform'];
    final forms = raw is List
        ? raw.whereType<Object>().toList()
        : const <Object>[];
    final auth = json['auth'];
    final data = json['data'];
    Map<String, dynamic> fields(Object? source, Object? id) {
      final inner = source is Map ? source[id.toString()] : null;
      if (inner is! Map) return {};
      return inner.map((k, v) => MapEntry(k.toString(), v));
    }

    ServiceFormDefinition read(Object? id, {bool first = false}) =>
        ServiceFormDefinition(
          currform: first ? forms : [id],
          auth: fields(auth, id).map((k, v) => MapEntry(k, v.toString())),
          data: fields(data, id),
          additionalForms: first
              ? [for (final other in forms.skip(1)) read(other)]
              : const [],
        );
    return read(forms.firstOrNull, first: true);
  }

  /// 字段是否必填。
  bool isRequired(String fieldKey) => auth[fieldKey] == 'require';

  /// 字段是否只读（前端不可改）。
  bool isReadOnly(String fieldKey) {
    final a = auth[fieldKey];
    return a == 'readable' || a == 'front_readonly' || a == 'readonly';
  }

  /// 需要用户填写的字段（非只读）。
  List<String> get editableFields => auth.keys
      .where((k) => !isReadOnly(k) && !(data[k] != null && data[k] != ''))
      .toList();

  /// 已由服务端带出、用户不可改的字段（如学号、姓名）。
  List<String> get prefilledFields => auth.keys
      .where((k) => isReadOnly(k) && data[k] != null && data[k] != '')
      .toList();

  @override
  String toString() =>
      'ServiceFormDefinition(currform=$currform, fields=${auth.length})';
}

/// 便捷：从原始 JSON 字符串解析。
ServiceFormDefinition parseServiceFormDefinition(String body) {
  final json = jsonDecode(body) as Map<String, dynamic>;
  if (json['e'] != 0 || json['d'] == null) {
    throw FormatException('form/start-data 响应异常: ${json['m']}');
  }
  return ServiceFormDefinition.fromJson(json['d'] as Map<String, dynamic>);
}
