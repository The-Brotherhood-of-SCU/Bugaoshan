part of 'service_api_service.dart';

/// 合并发起节点、权限及各张表单的插件，校验编号后再交给页面。
extension ServiceFormLoader on ServiceApiService {
  /// 预填、插件和取数请求使用同一发起人部门。
  Future<List<ServiceFormSchema>> fetchActiveForms(
    String appId, {
    required String starterDepartId,
  }) async {
    // start-info 若先失败，或 start-data 失败提前退出，也要立即接住异常。
    // ignore 不改变原 Future 的结果，下面的 await 仍会拿到异常。
    final startInfoFuture = fetchStartInfo(appId)..ignore();
    final startData = await fetchFormSchema(
      appId,
      starterDepartId: starterDepartId,
    );

    final startInfo = await startInfoFuture;
    final bpmnId = startInfo['bpmn_id']?.toString() ?? '';
    if (startData.currform.isEmpty) throw UnsupportedError('没有可办理表单');
    final definitions = [startData, ...startData.additionalForms];
    if (definitions.length != startData.currform.length ||
        startData.currform.map((id) => id.toString()).toSet().length !=
            definitions.length) {
      throw const FormatException('表单编号重复或缺少定义');
    }
    return Future.wait(
      definitions.map((definition) async {
        final formId = definition.currform.first.toString();
        if (bpmnId.isEmpty || formId.isEmpty || definition.auth.isEmpty) {
          throw const FormatException('缺少流程、表单编号或字段权限');
        }
        final formvD = await fetchFormPlugins(
          bpmnId: bpmnId,
          formId: formId,
          starterDepartId: starterDepartId,
        );
        final schema = ServiceFormSchema.build(
          appId: appId,
          formvD: formvD,
          startData: definition,
        );
        if (schema.formId != formId) throw const FormatException('表单编号不匹配');
        return schema;
      }),
    );
  }
}
