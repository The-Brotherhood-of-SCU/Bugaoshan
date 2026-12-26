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
import 'package:bugaoshan/pages/campus/service_hall/service_app_catalog.dart';
import 'package:bugaoshan/pages/campus/service_hall/service_field_widgets.dart';
import 'package:bugaoshan/pages/campus/service_hall/service_form_controller.dart';
import 'package:bugaoshan/utils/system_insets.dart';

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
/// 4. 未启用的事项直接提示。仅 350 在 start-data 成功、插件不可用时
///    允许使用备用定义。未适配的事项只展示学校预填信息。
///
/// 提交流程：校验（[ServiceFormController.validate]）→ 逐 File 字段上传
/// 附件 → 组装 `form_data`（[ServiceFormController.buildFormData]，日志仅记录
/// 字段数量）→ `POST /site/apps/launch`。
class ServiceFormPage extends StatelessWidget {
  final ServiceAppInfo app;

  const ServiceFormPage({super.key, required this.app});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final auth = getIt<ScuAuthProvider>();
    return Scaffold(
      appBar: AppBar(title: Text(app.title(l10n))),
      body: ListenableBuilder(
        listenable: auth,
        builder: (context, _) => auth.isLoggedIn
            ? _SignedInForm(key: ValueKey(app.appId), app: app)
            : const LoginRequiredWidget(),
      ),
    );
  }
}

/// 登出时销毁整张表单，预填信息和在途响应不能跨账号复用。
class _SignedInForm extends StatefulWidget {
  final ServiceAppInfo app;
  const _SignedInForm({super.key, required this.app});

  @override
  State<_SignedInForm> createState() => _ServiceFormPageState();
}

class _ServiceFormPageState extends State<_SignedInForm> {
  static const String _tag = 'ServiceFormPage';

  bool _disabled = false;
  ServiceFormController? _controller;
  bool _schemaLoading = false;
  String _starterDepartId = ServiceApiService.kDefaultStarterDepartId;

  @override
  void initState() {
    super.initState();
    unawaited(_loadSchema());
  }

  /// 加载表单 schema（start-data + start-info → build → fallback 链）。
  Future<void> _loadSchema() async {
    if (_schemaLoading) return;
    final appId = widget.app.appId;
    setState(() {
      _schemaLoading = true;
      _disabled = false;
    });
    try {
      _starterDepartId =
          await _loadStarterDepartId() ??
          ServiceApiService.kDefaultStarterDepartId;
      if (!mounted) return;
      final schema = await _fetchSchema();
      if (!mounted) return;
      _controller = ServiceFormController(
        schema,
        overrides: widget.app.overrides,
      );
    } on ServiceMatterDisabledException catch (e) {
      AppLog.w(_tag, 'appId=$appId 事项未开放', error: e);
      _disabled = true;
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
  Future<ServiceFormSchema> _fetchSchema() async {
    final api = getIt<ServiceApiService>();
    final appId = widget.app.appId;
    final fallback = widget.app.fallbackSchema;
    // start-info 若先失败，或 start-data 失败提前退出，也要立即接住异常。
    // ignore 不改变原 Future 的结果，下面的 await 仍会拿到异常。
    final startInfoFuture = api.fetchStartInfo(appId)..ignore();
    final startData = await api.fetchFormSchema(
      appId,
      starterDepartId: _starterDepartId,
    );

    try {
      final startInfoD = await startInfoFuture;
      final bpmnId = startInfoD['bpmn_id']?.toString() ?? '';
      // currform 指定当前生效表单（如 337 为 1396 而非 1397）
      final formId = startData.currform.isNotEmpty
          ? startData.currform.first.toString()
          : '';
      if (bpmnId.isEmpty || formId.isEmpty) {
        throw StateError('start-info 缺少 bpmn_id 或 currform');
      }
      final formvD = await api.fetchFormPlugins(
        bpmnId: bpmnId,
        formId: formId,
        starterDepartId: _starterDepartId,
      );
      return ServiceFormSchema.build(
        appId: appId,
        formvD: formvD,
        startData: startData,
      );
    } on ServiceMatterDisabledException {
      rethrow;
    } on UnauthenticatedException {
      rethrow;
    } catch (e, logStackTrace) {
      AppLog.e(_tag, '_fetchSchema 失败', error: e, stackTrace: logStackTrace);
    }
    if (fallback != null &&
        startData.currform.firstOrNull?.toString() == '1419') {
      AppLog.w(_tag, 'appId=$appId 实时表单定义不可用，使用硬编码 fallback schema');
      return fallback(startData);
    }
    throw StateError('appId=$appId 无可用表单定义');
  }

  Future<String?> _loadStarterDepartId() async {
    try {
      return await getIt<ServiceApiService>().fetchStarterDepartId(
        widget.app.appId,
      );
    } on ServiceMatterDisabledException {
      rethrow;
    } on UnauthenticatedException {
      rethrow;
    } catch (e, logStackTrace) {
      AppLog.e(
        _tag,
        '_loadStarterDepartId 失败',
        error: e,
        stackTrace: logStackTrace,
      );
      return null;
    }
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
    final controller = _controller;
    if (_schemaLoading) {
      return const Center(child: CircularProgressIndicator());
    }
    if (controller == null) {
      return _errorState(l10n);
    }
    if (widget.app.previewOnly) {
      return ListView(
        padding: withSystemBottomInset(context, const EdgeInsets.all(16)),
        children: [
          _ServiceInfoCard(controller: controller, previewOnly: true),
          const SizedBox(height: 16),
          Text(l10n.serviceHallPreviewHint),
          const SizedBox(height: 16),
          _officialButton(l10n),
        ],
      );
    }
    return _ServiceFormEditor(
      controller: controller,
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
              if (widget.app.previewOnly) _officialButton(l10n),
            ],
          ],
        ),
      ),
    );
  }
}
