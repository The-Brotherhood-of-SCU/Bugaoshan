part of 'service_form_page.dart';

/// 只有已适配的事项才构建编辑器，预览页不会启动辅助取数、上传或提交。
class _ServiceFormEditor extends StatefulWidget {
  final List<ServiceFormController> controllers;
  final String starterDepartId;

  const _ServiceFormEditor({
    required this.controllers,
    required this.starterDepartId,
  });

  @override
  State<_ServiceFormEditor> createState() => _ServiceFormEditorState();
}

class _ServiceFormEditorState extends State<_ServiceFormEditor> {
  static const String _tag = 'ServiceFormEditor';
  List<ServiceRegionNode> _regions = const [];
  bool _submitting = false;
  bool _prefilling = false;
  int _resetCounter = 0;
  final _sourceVersions = <String, int>{};
  final _pending = <String>{};
  final _failed = <ServiceFormPlugin, ServiceFormController>{};

  @override
  void initState() {
    super.initState();
    unawaited(_prefill());
    if (widget.controllers
        .expand((c) => c.schema.editablePlugins)
        .any((p) => p.type == ServiceFieldType.region)) {
      unawaited(_loadRegions());
    }
  }

  Future<void> _prefill() async {
    if (widget.controllers.every((c) => c.schema.dataSourcePlugins.isEmpty)) {
      return;
    }
    _prefilling = true;
    try {
      for (final controller in widget.controllers) {
        for (final source in controller.schema.dataSourcePlugins) {
          if (!mounted) return;
          await _loadSource(controller, source);
        }
      }
    } finally {
      if (mounted) setState(() => _prefilling = false);
    }
  }

  void _change(ServiceFormController controller, String key, Object? value) {
    setState(() => controller.setValue(key, value));
    for (final source in controller.invalidateDependents(key)) {
      unawaited(_loadSource(controller, source));
    }
  }

  /// 版本号按数据源独立递增，快速切换上级选项时丢弃旧请求的结果。
  Future<void> _loadSource(
    ServiceFormController controller,
    ServiceFormPlugin source,
  ) async {
    final key = '${controller.schema.formId}:${source.key}';
    final version = _sourceVersions[key] = (_sourceVersions[key] ?? 0) + 1;
    _pending.remove(key);
    _failed.remove(source);
    final args = controller.sourceArguments(source);
    if (args == null) return;
    _pending.add(key);
    try {
      final response = await getIt<ServiceApiService>().fetchDataSourceValue(
        appId: controller.schema.appId,
        ref: source.dataSource!,
        arguments: args,
        starterDepartId: widget.starterDepartId,
      );
      if (!mounted || version != _sourceVersions[key]) return;
      if (response == null) {
        _failed[source] = controller;
      } else {
        controller.applyDataSourceValue(source, response['list']);
      }
    } catch (e, stack) {
      AppLog.e(_tag, '表单数据源加载失败', error: e, stackTrace: stack);
      if (mounted && version == _sourceVersions[key]) {
        _failed[source] = controller;
      }
    } finally {
      if (mounted && version == _sourceVersions[key]) {
        setState(() => _pending.remove(key));
      }
    }
  }

  void _retrySources() {
    for (final entry in _failed.entries.toList()) {
      unawaited(_loadSource(entry.value, entry.key));
    }
    setState(() {});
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
    if (_submitting || _prefilling || _pending.isNotEmpty) return;
    final l10n = AppLocalizations.of(context)!;
    for (final controller in widget.controllers) {
      final issue = controller.validate();
      if (issue != null) {
        final plugin = controller.schema.pluginByKey(issue.fieldKey);
        final label = plugin == null
            ? issue.fieldKey
            : controller.labelOf(plugin);
        final message = switch (issue.kind) {
          ServiceValidationKind.required => l10n.serviceFormRequired(label),
          ServiceValidationKind.dateRange => l10n.serviceFormDateRange(label),
          ServiceValidationKind.invalid =>
            issue.message ?? l10n.serviceFormInvalid(label),
          ServiceValidationKind.custom =>
            issue.message ?? l10n.leaveEndAfterStart,
        };
        _showSnack(message, isError: true);
        return;
      }
    }
    setState(() => _submitting = true);
    try {
      final api = getIt<ServiceApiService>();
      final appId = widget.controllers.first.schema.appId;
      final formData = <String, Map<String, dynamic>>{};
      for (final controller in widget.controllers) {
        // 临时上传结果与本地选择隔离，某个附件上传失败后仍能继续编辑。
        final uploads = <String, List<ServiceAttachment>>{};
        for (final p in _editableFilePlugins(controller)) {
          final files = controller.values[p.key];
          if (files is! List) continue;
          for (final file in files.whereType<File>()) {
            final attachment = await api.uploadAttachment(
              file,
              appId: appId,
              imageOnly: p.isImageUpload,
            );
            if (!mounted) return;
            (uploads[p.key] ??= []).add(attachment);
          }
        }
        formData[controller.schema.formId] = controller.buildFormFields(
          uploads: uploads,
        );
      }
      AppLog.i(_tag, 'submit appId=$appId formCount=${formData.length}');
      await api.submitMatter(
        appId,
        formData,
        starterDepartId: widget.starterDepartId,
      );
      if (!mounted) return;
      _showSnack(l10n.leaveSubmitSuccess);
      setState(() {
        for (final controller in widget.controllers) {
          controller.resetToPrefill();
        }
        _resetCounter++;
      });
      unawaited(_prefill());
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
  Iterable<ServiceFormPlugin> _editableFilePlugins(
    ServiceFormController controller,
  ) {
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
    if (_prefilling) return const Center(child: CircularProgressIndicator());
    return AbsorbPointer(
      absorbing: _submitting,
      child: ListView(
        padding: withSystemBottomInset(context, const EdgeInsets.all(16)),
        children: [
          if (_pending.isNotEmpty) const LinearProgressIndicator(),
          if (_failed.isNotEmpty)
            ListTile(
              title: Text(l10n.serviceFormSourceFailed),
              trailing: TextButton(
                onPressed: _retrySources,
                child: Text(l10n.retry),
              ),
            ),
          for (final controller in widget.controllers) ...[
            if (widget.controllers.length > 1 &&
                controller.schema.name.isNotEmpty)
              Text(
                controller.schema.name,
                style: Theme.of(context).textTheme.titleLarge,
              ),
            for (final notice in controller.schema.notices)
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: Text(notice),
              ),
            _ServiceInfoCard(controller: controller),
            const SizedBox(height: 12),
            for (final p in controller.displayPlugins) ...[
              if (controller.isFieldVisible(p)) ...[
                _ServiceFormField(
                  key: ValueKey(
                    '${controller.schema.formId}:${p.key}#$_resetCounter',
                  ),
                  plugin: p,
                  controller: controller,
                  regions: _regions,
                  onChanged: (value) => _change(controller, p.key, value),
                ),
                const SizedBox(height: 12),
              ],
            ],
          ],
          const SizedBox(height: 12),
          FilledButton.icon(
            onPressed: _submitting || _pending.isNotEmpty ? null : _submit,
            icon: _submitting
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.send),
            label: Text(l10n.leaveSubmit),
            style: FilledButton.styleFrom(
              minimumSize: const Size.fromHeight(48),
            ),
          ),
        ],
      ),
    );
  }
}
