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
            ? _SignedInForm(app: app)
            : const LoginRequiredWidget(),
      ),
    );
  }
}

/// 登出时销毁整张表单，预填信息和在途响应不能跨账号复用。
class _SignedInForm extends StatefulWidget {
  final ServiceAppInfo app;
  const _SignedInForm({required this.app});

  @override
  State<_SignedInForm> createState() => _ServiceFormPageState();
}

class _ServiceFormPageState extends State<_SignedInForm> {
  static const String _tag = 'ServiceFormPage';

  bool _disabled = false;
  ServiceFormSchema? _schema;
  ServiceFormController? _controller;
  bool _schemaLoading = false;

  /// 省市区数据（在线加载，失败回退本地 asset）。
  List<ServiceRegionNode> _regions = const [];
  bool _regionsLoading = false;

  bool _submitting = false;

  /// 发起人部门 id（select-department 接口；失败回退默认值）。
  String? _starterDepartId;

  /// 提交成功后自增，强制字段组件重建（清空内部 controller）。
  int _resetCounter = 0;

  @override
  void initState() {
    super.initState();
    unawaited(_loadSchema());
  }

  /// 加载表单 schema（start-data + start-info → build → fallback 链）。
  Future<void> _loadSchema() async {
    if (!getIt<ScuAuthProvider>().isLoggedIn) return;
    if (_schemaLoading) return;
    setState(() {
      _schemaLoading = true;
      _disabled = false;
    });
    try {
      _starterDepartId = await _loadStarterDepartId();
      if (!mounted) return;
      final schema = await _fetchSchema();
      if (!mounted) return;
      setState(() {
        _schema = schema;
        _controller = ServiceFormController(
          schema,
          overrides: widget.app.overrides,
        );
      });
      if (!widget.app.previewOnly) {
        unawaited(_loadDataSources());
        if (schema.editablePlugins.any(
          (p) => p.type == ServiceFieldType.region,
        )) {
          unawaited(_loadRegions());
        }
      }
    } on ServiceMatterDisabledException catch (e) {
      AppLog.w(_tag, 'appId=${widget.app.appId} 事项未开放', error: e);
      _disabled = true;
    } catch (e, logStackTrace) {
      AppLog.e(
        _tag,
        'appId=${widget.app.appId} 加载表单失败',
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
    final dept = _starterDepartId ?? ServiceApiService.kDefaultStarterDepartId;
    // start-info 若先失败，或 start-data 失败提前退出，也要立即接住异常。
    // ignore 不改变原 Future 的结果，下面的 await 仍会拿到异常。
    final startInfoFuture = api.fetchStartInfo(appId)..ignore();
    final startData = await api.fetchFormSchema(appId, starterDepartId: dept);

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
        starterDepartId: dept,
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
    final fallback = widget.app.fallbackSchema;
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

  /// 逐个 DataSource 字段取数（如辅导员），经
  /// [ServiceFormController.applyDataSourceValue] 分发：
  /// 单值 → 本字段 + resultKey 配对字段；setplugin → mapConfig 多列分发。
  /// 失败不阻塞（提交时整字段省略，350 已验证行为）。
  Future<void> _loadDataSources() async {
    final schema = _schema;
    final controller = _controller;
    if (schema == null || controller == null) return;
    for (final p in schema.dataSourcePlugins) {
      try {
        final d = await getIt<ServiceApiService>().fetchDataSourceValue(
          appId: widget.app.appId,
          ref: p.dataSource!,
          starterDepartId:
              _starterDepartId ?? ServiceApiService.kDefaultStarterDepartId,
        );
        if (!mounted) return;
        if (d == null) continue;
        setState(() => controller.applyDataSourceValue(p, d['list']));
      } catch (e, logStackTrace) {
        AppLog.e(
          _tag,
          '_loadDataSources 失败',
          error: e,
          stackTrace: logStackTrace,
        );
      }
    }
  }

  /// 从本地 asset 加载省市区数据（在线接口优先，失败回退）。
  Future<void> _loadRegions() async {
    if (_regions.isNotEmpty || _regionsLoading) return;
    setState(() => _regionsLoading = true);
    try {
      List<dynamic> data;
      try {
        if (!getIt<ScuAuthProvider>().isLoggedIn) {
          throw StateError('not logged in');
        }
        data = await getIt<ServiceApiService>().fetchProvinces();
        if (data.isEmpty) throw StateError('empty provinces');
      } catch (e) {
        AppLog.w(_tag, '在线地区数据不可用，使用本地数据', error: e);

        final raw = await rootBundle.loadString('assets/region_data.json');
        data = jsonDecode(raw) as List;
      }
      if (mounted) {
        setState(() {
          _regions = data
              .map((e) => ServiceRegionNode.fromJson(e as Map<String, dynamic>))
              .toList(growable: false);
        });
      }
    } catch (e, logStackTrace) {
      AppLog.e(_tag, '_loadRegions 失败', error: e, stackTrace: logStackTrace);
    } finally {
      if (mounted) setState(() => _regionsLoading = false);
    }
  }

  Future<void> _submit() async {
    final l10n = AppLocalizations.of(context)!;
    final controller = _controller;
    if (controller == null || widget.app.previewOnly) return;

    // 校验：动态必填 + 服务端 Validate 规则 + 每事项附加校验
    final issue = controller.validate();
    if (issue != null) {
      if (issue.kind == ServiceValidationKind.required) {
        final p = _schema?.pluginByKey(issue.fieldKey);
        _showSnack(
          l10n.serviceFormRequired(
            p == null ? issue.fieldKey : controller.labelOf(p),
          ),
          isError: true,
        );
      } else {
        // Validate 插件的服务端 alert 原文优先（如 356/357 的日期提示），
        // 缺省回退 350 的日期顺序文案
        _showSnack(issue.message ?? l10n.leaveEndAfterStart, isError: true);
      }
      return;
    }

    setState(() => _submitting = true);
    try {
      final api = getIt<ServiceApiService>();
      final appId = widget.app.appId;

      // 逐 File 字段上传附件，本地 File 列表临时替换为已上传附件列表；
      // 提交失败时恢复本地列表（否则附件缩略图会从 UI 消失）
      final fileBackups = <String, Object?>{};
      for (final p in schemaEditableFilePlugins()) {
        final files = controller.values[p.key];
        fileBackups[p.key] = files;
        final uploaded = <ServiceAttachment>[];
        if (files is List) {
          for (final f in files) {
            if (f is File) {
              uploaded.add(await api.uploadAttachment(f, appId: appId));
            }
          }
        }
        controller.values[p.key] = uploaded;
      }

      final formData = controller.buildFormData();
      // 仅记录字段数量，避免导出日志包含表单个人数据。
      AppLog.i(_tag, 'submit appId=$appId fieldCount=${formData.length}');
      try {
        await api.submitMatter(
          appId,
          formData,
          starterDepartId:
              _starterDepartId ?? ServiceApiService.kDefaultStarterDepartId,
        );
      } catch (logError, logStackTrace) {
        AppLog.e(
          _tag,
          '_submit 失败',
          error: logError,
          stackTrace: logStackTrace,
        );
        // 恢复本地 File 列表，保持附件 UI 不变
        fileBackups.forEach((k, v) => controller.values[k] = v);
        rethrow;
      }
      if (!mounted) return;
      _showSnack(l10n.leaveSubmitSuccess);
      setState(() {
        controller.resetToPrefill();
        _resetCounter++;
      });
    } on UnauthenticatedException catch (logError, logStackTrace) {
      AppLog.e(_tag, '_submit 失败', error: logError, stackTrace: logStackTrace);
      if (mounted) _showSnack(l10n.loginRequired, isError: true);
    } catch (e, logStackTrace) {
      AppLog.e(_tag, '_submit 失败', error: e, stackTrace: logStackTrace);

      if (mounted) _showSnack(l10n.leaveSubmitFailed, isError: true);
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  /// 当前可见的 File 类型可编辑字段。
  Iterable<ServiceFormPlugin> schemaEditableFilePlugins() {
    final schema = _schema;
    final controller = _controller;
    if (schema == null || controller == null) return const [];
    return schema.editablePlugins.where(
      (p) => p.type == ServiceFieldType.file && controller.isFieldVisible(p),
    );
  }

  void _showSnack(String message, {bool isError = false}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: isError
            ? Theme.of(context).colorScheme.error
            : Theme.of(context).colorScheme.primary,
      ),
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
      _showSnack(AppLocalizations.of(context)!.operationFailed, isError: true);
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
    final schema = _schema;
    final controller = _controller;
    if (_schemaLoading && schema == null) {
      return const Center(child: CircularProgressIndicator());
    }
    if (schema == null || controller == null) {
      return _errorState(l10n);
    }
    if (widget.app.previewOnly) {
      return ListView(
        padding: withSystemBottomInset(context, const EdgeInsets.all(16)),
        children: [
          _buildInfoCard(l10n),
          const SizedBox(height: 16),
          Text(l10n.serviceHallPreviewHint),
          const SizedBox(height: 16),
          _officialButton(l10n),
        ],
      );
    }
    return ListView(
      padding: withSystemBottomInset(context, EdgeInsets.all(16)),
      children: [
        _buildInfoCard(l10n),
        const SizedBox(height: 12),
        for (final p in controller.displayPlugins) ...[
          if (p.type != ServiceFieldType.dataSource &&
              controller.isFieldVisible(p)) ...[
            _buildField(p, l10n),
            const SizedBox(height: 12),
          ],
        ],
        const SizedBox(height: 12),
        FilledButton.icon(
          onPressed: _submitting ? null : _submit,
          icon: _submitting
              ? const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Icon(Icons.send),
          label: Text(l10n.leaveSubmit),
          style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(48)),
        ),
      ],
    );
  }

  Widget _errorState(AppLocalizations l10n) {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            Icons.error_outline,
            size: 64,
            color: Theme.of(context).colorScheme.onSurfaceVariant,
          ),
          const SizedBox(height: 12),
          Text(
            _disabled ? l10n.serviceFormDisabled : l10n.serviceFormSchemaFailed,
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
            FilledButton.tonal(onPressed: _loadSchema, child: Text(l10n.retry)),
            if (widget.app.previewOnly) _officialButton(l10n),
          ],
        ],
      ),
    );
  }

  /// 服务端带出的只读信息（User 身份字段）+ DataSource 取数（如辅导员）。
  /// DataSource 行的标签优先取 resultKey 配对字段的标签
  /// （'辅导员'，而非 '数据源-审批辅导员'）。
  Widget _buildInfoCard(AppLocalizations l10n) {
    final schema = _schema!;
    final controller = _controller!;
    final infoPlugins = schema.plugins.where(
      (p) =>
          p.type == ServiceFieldType.user &&
          !schema.isSuppressed(p.key) &&
          ((controller.values[p.key] ?? schema.data[p.key])
                  ?.toString()
                  .isNotEmpty ??
              false),
    );
    // setplugin 分发型 DataSource 不在信息卡展示（其效果经目标字段呈现，
    // 如 337 的年级）；单值型（辅导员）正常展示
    final dsPlugins = schema.dataSourcePlugins.where(
      (p) => !widget.app.previewOnly && p.dataSource?.isSetPlugin != true,
    );
    if (infoPlugins.isEmpty && dsPlugins.isEmpty) {
      return const SizedBox.shrink();
    }
    String dsLabel(ServiceFormPlugin p) {
      final ref = p.dataSource;
      if (ref != null && ref.resultKey.isNotEmpty && !ref.isSetPlugin) {
        final target = schema.pluginByKey(ref.resultKey);
        if (target != null && target.label.isNotEmpty) return target.label;
      }
      return controller.labelOf(p);
    }

    return CardWithTitle(
      title: l10n.leaveInfo,
      icon: const Icon(Icons.badge_outlined),
      child: Column(
        children: [
          for (final p in infoPlugins)
            _readonlyRow(
              controller.labelOf(p),
              controller.values[p.key]?.toString() ??
                  schema.data[p.key]?.toString() ??
                  '',
              iconForServiceFieldType(p.type),
            ),
          for (final p in dsPlugins)
            _readonlyRow(
              dsLabel(p),
              controller.values[p.key]?.toString() ?? '',
              iconForServiceFieldType(p.type),
            ),
        ],
      ),
    );
  }

  Widget _readonlyRow(String label, String value, IconData icon) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          Icon(icon, size: 18, color: Theme.of(context).colorScheme.primary),
          const SizedBox(width: 8),
          SizedBox(
            width: 64,
            child: Text(
              label,
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
            ),
          ),
          Expanded(
            child: Text(
              value.isEmpty ? '—' : value,
              style: Theme.of(context).textTheme.bodyMedium,
            ),
          ),
        ],
      ),
    );
  }

  /// 按字段类型分发渲染。
  Widget _buildField(ServiceFormPlugin p, AppLocalizations l10n) {
    final controller = _controller!;
    final required = controller.isFieldRequired(p.key);
    // 标签：服务端 label > override > key（labelOf 结果回填，卡片直接展示）
    final display = ServiceFormPlugin(
      key: p.key,
      type: p.type,
      label: controller.labelOf(p),
      sort: p.sort,
      options: p.options,
      hint: p.hint,
      maxCount: p.maxCount,
      dataSource: p.dataSource,
      raw: p.raw,
    );
    final resetKey = ValueKey('${p.key}#$_resetCounter');
    void setValue(Object? v) => setState(() => controller.values[p.key] = v);

    return switch (p.type) {
      ServiceFieldType.radio => ServiceRadioField(
        key: resetKey,
        plugin: display,
        value: controller.values[p.key]?.toString(),
        isRequired: required,
        onChanged: setValue,
      ),
      ServiceFieldType.select ||
      ServiceFieldType.selectV2 => ServiceSelectField(
        key: resetKey,
        plugin: display,
        value: controller.values[p.key]?.toString(),
        isRequired: required,
        hint: l10n.serviceFormSelectHint,
        onChanged: setValue,
      ),
      ServiceFieldType.checkbox => ServiceCheckboxField(
        key: resetKey,
        plugin: display,
        values: (controller.values[p.key] as Set<String>?) ?? const <String>{},
        isRequired: required,
        onChanged: setValue,
      ),
      ServiceFieldType.calendar => ServiceCalendarField(
        key: resetKey,
        plugin: display,
        value: controller.values[p.key] as DateTime?,
        isRequired: required,
        format: (d) => DateFormat('yyyy-MM-dd').format(d),
        onChanged: setValue,
      ),
      ServiceFieldType.region => ServiceRegionField(
        key: resetKey,
        plugin: display,
        value: controller.values[p.key] as ServiceRegionSelection?,
        isRequired: required,
        provinces: _regions,
        labels: ServiceRegionLabels(
          province: l10n.regionProvince,
          city: l10n.regionCity,
          area: l10n.regionArea,
          selectHint: l10n.regionSelectHint,
          detailHint: l10n.regionDetailHint,
          pickProvince: l10n.regionPickProvince,
          pickCity: l10n.regionPickCity,
          pickArea: l10n.regionPickArea,
        ),
        onChanged: setValue,
      ),
      ServiceFieldType.file => ServiceFileField(
        key: resetKey,
        plugin: display,
        files:
            (controller.values[p.key] as List?)?.whereType<File>().toList() ??
            const [],
        isRequired: required,
        hint: l10n.leaveAttachmentHint,
        addLabel: l10n.leaveAttachmentAdd,
        onChanged: setValue,
      ),
      ServiceFieldType.multiInput => ServiceMultiInputField(
        key: resetKey,
        plugin: display,
        initialValue: controller.values[p.key]?.toString() ?? '',
        isRequired: required,
        onChanged: setValue,
      ),
      _ => ServiceInputField(
        key: resetKey,
        plugin: display,
        initialValue: controller.values[p.key]?.toString() ?? '',
        isRequired: required,
        onChanged: setValue,
      ),
    };
  }
}
