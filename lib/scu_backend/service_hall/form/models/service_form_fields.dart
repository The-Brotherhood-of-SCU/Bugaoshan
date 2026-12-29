/// 单选/下拉选项。
class ServiceFieldOption {
  final String value;
  final String label;
  const ServiceFieldOption(this.value, this.label);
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
