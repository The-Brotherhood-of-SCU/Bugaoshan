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
  late final ServiceFormSession _session;

  @override
  void initState() {
    super.initState();
    _session = ServiceFormSession(
      api: getIt<ServiceApiService>(),
      forms: widget.controllers,
      starterDepartId: widget.starterDepartId,
    )..prefill();
    unawaited(_session.loadRegions());
  }

  @override
  void dispose() {
    _session.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    var result = await _session.submit();
    // 最多处理一次服务端审批人选择回调，避免异常循环重放。
    if (result is ServiceApproverRequired && mounted) {
      final selections =
          autoSelectServiceApprovers(result.nodes) ??
          await showServiceApproverDialog(context, result.nodes);
      if (!mounted || selections == null) return;
      result = await _session.submit(
        specialApprovers: selections,
        preparedFormData: result.formData,
      );
    }
    if (!mounted) return;
    final l10n = AppLocalizations.of(context)!;
    switch (result) {
      case ServiceInvalidField(:final issue, :final label):
        final message = switch (issue.kind) {
          ServiceValidationKind.required => l10n.serviceFormRequired(label),
          ServiceValidationKind.dateRange => l10n.serviceFormDateRange(label),
          ServiceValidationKind.invalid =>
            issue.message ?? l10n.serviceFormInvalid(label),
          ServiceValidationKind.custom =>
            issue.message ?? l10n.leaveEndAfterStart,
        };
        _showSnack(message, isError: true);
      case ServiceSubmissionStatus.ignored:
        return;
      case ServiceApproverRequired(:final serverMessage):
        // 已经让用户选过一次审批人仍被要求选择时，给出失败反馈而不是静默返回。
        _showSnack(serverMessage ?? l10n.leaveSubmitFailed, isError: true);
        return;
      case ServiceSubmissionStatus.success:
        _showSnack(l10n.leaveSubmitSuccess);
        Navigator.of(context).maybePop(true);
      case ServiceSubmissionStatus.loginRequired:
        _showSnack(l10n.loginRequired, isError: true);
      case ServiceSubmitFailed(:final message):
        _showSnack(message, isError: true);
      case ServiceSubmissionStatus.failed:
        _showSnack(l10n.leaveSubmitFailed, isError: true);
    }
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
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: _session,
    builder: (context, _) => _buildEditor(context),
  );

  Widget _buildEditor(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    if (_session.prefilling) {
      return const Center(child: CircularProgressIndicator());
    }
    return AbsorbPointer(
      absorbing: _session.submitting,
      child: ListView(
        padding: withSystemBottomInset(context, const EdgeInsets.all(16)),
        children: [
          if (_session.pending) const LinearProgressIndicator(),
          if (_session.failed)
            ListTile(
              title: Text(l10n.serviceFormSourceFailed),
              trailing: TextButton(
                onPressed: _session.retrySources,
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
            for (final group in _fieldGroups(
              controller.displayPlugins.where(controller.isFieldVisible),
            ))
              _ServiceFieldPane(
                key: ValueKey((controller.schema.formId, group.first.key)),
                children: [
                  for (final p in group)
                    _ServiceFormField(
                      key: ValueKey((p.key, _session.revision)),
                      plugin: p,
                      controller: controller,
                      regions: _session.regions,
                      onChanged: (value) =>
                          _session.change(controller, p.key, value),
                    ),
                ],
              ),
          ],
          const SizedBox(height: 12),
          FilledButton.icon(
            onPressed: _session.canSubmit ? _submit : null,
            icon: _session.submitting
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
