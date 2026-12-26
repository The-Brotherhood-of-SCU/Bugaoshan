import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart' show rootBundle;
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import 'package:bugaoshan/injection/injector.dart';
import 'package:bugaoshan/l10n/app_localizations.dart';
import 'package:bugaoshan/providers/scu_auth_provider.dart';
import 'package:bugaoshan/scu_backend/service_hall/service_api_service.dart';
import 'package:bugaoshan/scu_backend/service_hall/service_plugin_models.dart';
import 'package:bugaoshan/scu_backend/core/scu_exceptions.dart';
import 'package:bugaoshan/utils/app_log.dart';
import 'package:bugaoshan/utils/open_link.dart';
import 'package:bugaoshan/widgets/common/login_required_widget.dart';
import 'package:bugaoshan/widgets/common/service_region_picker.dart';
import 'package:bugaoshan/widgets/common/styled_card.dart';
import 'package:bugaoshan/pages/campus/service_hall/service_field_widgets.dart';
import 'package:bugaoshan/pages/campus/service_hall/service_form_controller.dart';
import 'package:bugaoshan/utils/system_insets.dart';

part 'service_country_field.dart';
part 'service_form_editor.dart';
part 'service_form_content.dart';

/// 办事大厅通用动态表单页。
///
/// 字段结构由服务端驱动（与前端发起页加载顺序一致，被动抓包确认；
/// 其中 1、2 互不依赖，本实现并行发起）：
/// 1. `start-data` 提供字段权限（require/writable/readable/front_readonly/
///    hidden/forbidden）与预填值；
/// 2. `start-info` 提供 bpmn_id 与 form 列表（form_id/version_id，不含插件）；
/// 3. `get-formv?bpmn_id&id=<currform>` 提供字段插件定义（标签/类型/选项/
///    排序/DataSource 配置/ShowHide 显隐规则/Validate 校验规则）；
/// 4. 根据实际组件与规则判断能否原生编辑，不按事项编号套用旧表单。
///
/// 提交流程：校验（[ServiceFormController.validate]）→ 逐 File 字段上传
/// 附件 → 组装 `form_data`（[ServiceFormController.buildFormData]，日志仅记录
/// 字段数量）→ `POST /site/apps/launch`。
class ServiceFormPage extends StatelessWidget {
  final ServiceAppInfo app;
  final VoidCallback? onDisabled;

  const ServiceFormPage({super.key, required this.app, this.onDisabled});

  @override
  Widget build(BuildContext context) {
    final auth = getIt<ScuAuthProvider>();
    return Scaffold(
      appBar: AppBar(title: Text(app.title)),
      body: ListenableBuilder(
        listenable: auth,
        builder: (context, _) => auth.isLoggedIn
            ? _SignedInForm(
                key: ValueKey(app.appId),
                app: app,
                onDisabled: onDisabled,
              )
            : const LoginRequiredWidget(),
      ),
    );
  }
}

/// 登出时销毁整张表单，预填信息和在途响应不能跨账号复用。
class _SignedInForm extends StatefulWidget {
  final ServiceAppInfo app;
  final VoidCallback? onDisabled;
  const _SignedInForm({super.key, required this.app, this.onDisabled});

  @override
  State<_SignedInForm> createState() => _ServiceFormPageState();
}

class _ServiceFormPageState extends State<_SignedInForm> {
  static const String _tag = 'ServiceFormPage';

  bool _disabled = false;
  bool _unsupported = false;
  List<ServiceFormController> _controllers = const [];
  bool _schemaLoading = false;
  String _starterDepartId = ServiceApiService.kDefaultStarterDepartId;

  @override
  void initState() {
    super.initState();
    unawaited(_loadSchema());
  }

  /// 按部门获取发起权限和本次生效的表单定义。
  Future<void> _loadSchema() async {
    if (_schemaLoading) return;
    final appId = widget.app.appId;
    setState(() {
      _schemaLoading = true;
      _disabled = false;
      _unsupported = false;
    });
    try {
      _starterDepartId =
          await getIt<ServiceApiService>().fetchStarterDepartId(appId) ?? '';
      if (!mounted) return;
      final schemas = await _fetchSchemas();
      if (!mounted) return;
      _unsupported = schemas.any((schema) => !schema.supportsNativeForm);
      _controllers = schemas.map(ServiceFormController.new).toList();
    } on UnsupportedError catch (e) {
      AppLog.w(_tag, 'appId=$appId 无法完整渲染表单', error: e);
      _unsupported = true;
    } on ServiceMatterDisabledException catch (e) {
      AppLog.w(_tag, 'appId=$appId 事项未开放', error: e);
      if (!mounted) return;
      _disabled = true;
      widget.onDisabled?.call();
    } catch (e, logStackTrace) {
      AppLog.e(
        _tag,
        'appId=$appId 加载表单失败',
        error: e,
        stackTrace: logStackTrace,
      );
    } finally {
      if (mounted) setState(() => _schemaLoading = false);
    }
  }

  /// 预填、插件和取数请求使用同一发起人部门。
  Future<List<ServiceFormSchema>> _fetchSchemas() async {
    final api = getIt<ServiceApiService>();
    final appId = widget.app.appId;
    // start-info 若先失败，或 start-data 失败提前退出，也要立即接住异常。
    // ignore 不改变原 Future 的结果，下面的 await 仍会拿到异常。
    final startInfoFuture = api.fetchStartInfo(appId)..ignore();
    final startData = await api.fetchFormSchema(
      appId,
      starterDepartId: _starterDepartId,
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
        final formvD = await api.fetchFormPlugins(
          bpmnId: bpmnId,
          formId: formId,
          starterDepartId: _starterDepartId,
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

  Future<void> _openOfficial() async {
    final uri = Uri.https('service.scu.edu.cn', '/v2/matter/start', {
      'id': widget.app.appId,
    });
    try {
      if (await openUri(uri)) return;
    } catch (e, stackTrace) {
      AppLog.e(_tag, '打开学校办事大厅失败', error: e, stackTrace: stackTrace);
    }
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(AppLocalizations.of(context)!.operationFailed)),
      );
    }
  }

  Widget _officialButton(AppLocalizations l10n) => FilledButton.icon(
    onPressed: _openOfficial,
    icon: const Icon(Icons.open_in_new),
    label: Text(l10n.serviceHallOpenOfficial),
  );

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    if (_schemaLoading) {
      return const Center(child: CircularProgressIndicator());
    }
    if (_unsupported) {
      return ListView(
        padding: withSystemBottomInset(context, const EdgeInsets.all(16)),
        children: [
          Text(l10n.serviceHallPreviewHint),
          const SizedBox(height: 12),
          _officialButton(l10n),
          for (final controller in _controllers) ...[
            const SizedBox(height: 16),
            _ServiceFormPreview(controller: controller),
          ],
        ],
      );
    }
    if (_controllers.isEmpty) return _errorState(l10n);
    return _ServiceFormEditor(
      controllers: _controllers,
      starterDepartId: _starterDepartId,
    );
  }

  Widget _errorState(AppLocalizations l10n) {
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.error_outline,
              size: 64,
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
            const SizedBox(height: 12),
            Text(
              _disabled
                  ? l10n.serviceFormDisabled
                  : l10n.serviceFormSchemaFailed,
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 12),
            if (_disabled)
              FilledButton.tonal(
                onPressed: () => Navigator.maybePop(context),
                child: Text(l10n.back),
              )
            else ...[
              FilledButton.tonal(
                onPressed: _loadSchema,
                child: Text(l10n.retry),
              ),
              _officialButton(l10n),
            ],
          ],
        ),
      ),
    );
  }
}
