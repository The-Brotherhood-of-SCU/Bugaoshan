import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import 'package:bugaoshan/injection/injector.dart';
import 'package:bugaoshan/l10n/app_localizations.dart';
import 'package:bugaoshan/providers/scu_auth_provider.dart';
import 'package:bugaoshan/scu_backend/service_hall/service_api_service.dart';
import 'package:bugaoshan/scu_backend/service_hall/form/models/service_plugin_models.dart';
import 'package:bugaoshan/utils/app_log.dart';
import 'package:bugaoshan/utils/open_link.dart';
import 'package:bugaoshan/widgets/common/login_required_widget.dart';
import 'package:bugaoshan/widgets/common/service_region_picker.dart';
import 'package:bugaoshan/widgets/common/styled_card.dart';
import 'package:bugaoshan/pages/campus/service_hall/service_approver_dialog.dart';
import 'package:bugaoshan/pages/campus/service_hall/service_field_widgets.dart';
import 'package:bugaoshan/scu_backend/service_hall/form/engine/service_form_controller.dart';
import 'package:bugaoshan/pages/campus/service_hall/service_form_session.dart';
import 'package:bugaoshan/utils/system_insets.dart';

part 'service_country_field.dart';
part 'service_form_editor.dart';
part 'service_form_content.dart';

/// 办事大厅通用动态表单页。
///
/// [ServiceFormLoader] 合并发起权限与各张表单定义。所有表单均支持时才创建
/// 编辑会话 [ServiceFormSession]，其余事项可预览已识别内容并打开学校网页。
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

  @override
  void dispose() {
    for (final form in _controllers) {
      form.dispose();
    }
    super.dispose();
  }

  void _ruleError(Object error, StackTrace stack) {
    // JS 异常可能包含字段值或规则原文，日志只记录错误类型。
    AppLog.e(
      _tag,
      '表单规则无法执行，切换为只读预览',
      error: error.runtimeType,
      stackTrace: stack,
    );
    if (mounted) setState(() => _unsupported = true);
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
      final api = getIt<ServiceApiService>();
      _starterDepartId = await api.fetchStarterDepartId(appId) ?? '';
      if (!mounted) return;
      final schemas = await api.fetchActiveForms(
        appId,
        starterDepartId: _starterDepartId,
      );
      if (!mounted) return;
      final forms = <ServiceFormController>[];
      try {
        for (final schema in schemas) {
          forms.add(ServiceFormController(schema, onRuleError: _ruleError));
        }
      } catch (_) {
        for (final form in forms) {
          form.dispose();
        }
        rethrow;
      }
      _controllers = forms;
      _unsupported = forms.any((form) => !form.canEdit);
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
