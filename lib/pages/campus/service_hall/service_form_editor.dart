part of 'service_form_page.dart';

/// 只有已适配的事项才构建编辑器，预览页不会启动辅助取数、上传或提交。
class _ServiceFormEditor extends StatefulWidget {
  final ServiceFormController controller;
  final String starterDepartId;

  const _ServiceFormEditor({
    required this.controller,
    required this.starterDepartId,
  });

  @override
  State<_ServiceFormEditor> createState() => _ServiceFormEditorState();
}

class _ServiceFormEditorState extends State<_ServiceFormEditor> {
  static const String _tag = 'ServiceFormEditor';
  List<ServiceRegionNode> _regions = const [];
  bool _submitting = false;
  int _resetCounter = 0;

  @override
  void initState() {
    super.initState();
    unawaited(_loadDataSources());
    if (widget.controller.schema.editablePlugins.any(
      (p) => p.type == ServiceFieldType.region,
    )) {
      unawaited(_loadRegions());
    }
  }

  /// 逐个 DataSource 字段取数（如辅导员），经
  /// [ServiceFormController.applyDataSourceValue] 分发：
  /// 单值 → 本字段 + resultKey 配对字段；setplugin → mapConfig 多列分发。
  /// 失败不阻塞（提交时整字段省略，350 已验证行为）。
  Future<void> _loadDataSources() async {
    final controller = widget.controller;
    for (final p in controller.schema.dataSourcePlugins) {
      if (!mounted) return;
      try {
        final d = await getIt<ServiceApiService>().fetchDataSourceValue(
          appId: controller.schema.appId,
          ref: p.dataSource!,
          starterDepartId: widget.starterDepartId,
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
    }
  }

  Future<void> _submit() async {
    if (_submitting) return;
    final l10n = AppLocalizations.of(context)!;
    final controller = widget.controller;

    // 校验：动态必填 + 服务端 Validate 规则 + 每事项附加校验
    final issue = controller.validate();
    if (issue != null) {
      if (issue.kind == ServiceValidationKind.required) {
        final p = controller.schema.pluginByKey(issue.fieldKey);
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
      final appId = controller.schema.appId;

      // 逐 File 字段上传附件，本地 File 列表临时替换为已上传附件列表；
      // 提交失败时恢复本地列表（否则附件缩略图会从 UI 消失）
      final fileBackups = <String, Object?>{};
      for (final p in _editableFilePlugins()) {
        final files = controller.values[p.key];
        fileBackups[p.key] = files;
        final uploaded = <ServiceAttachment>[];
        if (files is List) {
          for (final f in files) {
            if (f is File) {
              uploaded.add(await api.uploadAttachment(f, appId: appId));
              if (!mounted) return;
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
          starterDepartId: widget.starterDepartId,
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
  Iterable<ServiceFormPlugin> _editableFilePlugins() {
    final controller = widget.controller;
    return controller.schema.editablePlugins.where(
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

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final controller = widget.controller;
    return ListView(
      padding: withSystemBottomInset(context, const EdgeInsets.all(16)),
      children: [
        _ServiceInfoCard(controller: controller),
        const SizedBox(height: 12),
        for (final p in controller.displayPlugins) ...[
          if (controller.isFieldVisible(p)) ...[
            _ServiceFormField(
              key: ValueKey('${p.key}#$_resetCounter'),
              plugin: p,
              controller: controller,
              regions: _regions,
              onChanged: (value) =>
                  setState(() => controller.values[p.key] = value),
            ),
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
}
