import 'dart:async';

import 'package:bugaoshan/l10n/app_localizations.dart';
import 'package:bugaoshan/services/email/email_service.dart';
import 'package:bugaoshan/services/email/email_store.dart';
import 'package:bugaoshan/utils/app_log.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';

class EmailComposePage extends StatefulWidget {
  const EmailComposePage({super.key, required this.service, this.draft});

  final EmailService service;

  /// 编辑已有草稿时传入；发送成功后会被删除。
  final EmailDraft? draft;

  @override
  State<EmailComposePage> createState() => _EmailComposePageState();
}

class _EmailComposePageState extends State<EmailComposePage> {
  static const String _tag = 'EmailComposePage';

  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _recipient;
  late final TextEditingController _subject;
  late final TextEditingController _body;
  final _attachments = <EmailAttachment>[];
  int? _draftId;
  bool _sending = false;
  bool _savingDraft = false;

  /// 已在退出流程（发送成功或返回时保存草稿），避免重复保存。
  bool _closing = false;

  @override
  void initState() {
    super.initState();
    final draft = widget.draft;
    _draftId = draft?.id;
    _recipient = TextEditingController(text: draft?.recipient ?? '');
    _subject = TextEditingController(text: draft?.subject ?? '');
    _body = TextEditingController(text: draft?.body ?? '');
    _attachments.addAll(
      EmailService.decodeAttachmentsJson(draft?.attachmentsJson),
    );
  }

  Future<void> _pickAttachments() async {
    final l10n = AppLocalizations.of(context)!;
    // file_picker 13 的 pickFiles 默认多选，直接返回 List<PlatformFile>。
    final files = await FilePicker.pickFiles();
    if (!mounted) return;
    final selected = <EmailAttachment>[];
    for (final file in files) {
      try {
        selected.add(
          EmailAttachment(name: file.name, bytes: await file.readAsBytes()),
        );
      } catch (error, stackTrace) {
        // Keep files that can be read and report the failed ones below.
        AppLog.w(_tag, '读取附件失败', error: error, stackTrace: stackTrace);
      }
    }
    if (selected.length != files.length) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(l10n.emailAttachmentFailed)));
    }
    if (selected.isNotEmpty) setState(() => _attachments.addAll(selected));
  }

  Future<void> _send() async {
    if (!_formKey.currentState!.validate() || _sending) return;
    setState(() => _sending = true);
    final l10n = AppLocalizations.of(context)!;
    try {
      await widget.service.send(
        recipient: _recipient.text.trim(),
        subject: _subject.text.trim(),
        body: _body.text,
        attachments: _attachments,
        draftId: _draftId,
      );
      _closing = true;
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(l10n.emailSent)));
      Navigator.pop(context);
    } catch (error, stackTrace) {
      AppLog.e(_tag, '发送邮件失败', error: error, stackTrace: stackTrace);
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(l10n.emailSendFailed)));
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  /// 把当前输入写成本地草稿；空草稿会删除已有草稿。
  Future<void> _saveDraft({required bool exitAfterSave}) async {
    if (_closing || _sending || _savingDraft) return;
    if (exitAfterSave) _closing = true;
    final l10n = AppLocalizations.of(context)!;
    final draft = EmailDraft(
      id: _draftId,
      recipient: _recipient.text.trim(),
      subject: _subject.text.trim(),
      body: _body.text,
      attachmentsJson: EmailService.encodeAttachmentsJson(_attachments),
    );
    setState(() => _savingDraft = true);
    try {
      if (draft.isEmpty) {
        final id = _draftId;
        if (id != null) await widget.service.deleteDraft(id);
      } else {
        _draftId = await widget.service.saveDraft(draft);
      }
      if (!mounted) return;
      if (exitAfterSave) {
        Navigator.pop(context);
        return;
      }
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('草稿已保存')));
    } catch (error, stackTrace) {
      AppLog.e(_tag, '保存草稿失败', error: error, stackTrace: stackTrace);
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(l10n.emailSendFailed)));
      if (exitAfterSave) Navigator.pop(context);
    } finally {
      if (mounted) setState(() => _savingDraft = false);
    }
  }

  @override
  void dispose() {
    _recipient.dispose();
    _subject.dispose();
    _body.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final busy = _sending || _savingDraft;
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) return;
        unawaited(_saveDraft(exitAfterSave: true));
      },
      child: Scaffold(
        appBar: AppBar(
          title: Text(l10n.emailCompose),
          actions: [
            IconButton(
              icon: const Icon(Icons.save_outlined),
              tooltip: '保存草稿',
              onPressed: busy
                  ? null
                  : () => unawaited(_saveDraft(exitAfterSave: false)),
            ),
          ],
        ),
        body: Form(
          key: _formKey,
          child: ListView(
            padding: const EdgeInsets.all(20),
            children: [
              TextFormField(
                controller: _recipient,
                enabled: !busy,
                keyboardType: TextInputType.emailAddress,
                decoration: InputDecoration(labelText: l10n.emailRecipient),
                validator: (value) =>
                    RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$')
                        .hasMatch(value?.trim() ?? '')
                    ? null
                    : l10n.emailRequired,
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _subject,
                enabled: !busy,
                decoration: InputDecoration(labelText: l10n.emailSubject),
                validator: (value) => value == null || value.trim().isEmpty
                    ? l10n.emailRequired
                    : null,
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _body,
                enabled: !busy,
                minLines: 10,
                maxLines: null,
                keyboardType: TextInputType.multiline,
                decoration: InputDecoration(labelText: l10n.emailBody),
                validator: (value) => value == null || value.trim().isEmpty
                    ? l10n.emailRequired
                    : null,
              ),
              const SizedBox(height: 16),
              OutlinedButton.icon(
                onPressed: busy ? null : _pickAttachments,
                icon: const Icon(Icons.attach_file),
                label: Text(l10n.emailAddAttachment),
              ),
              if (_attachments.isNotEmpty) ...[
                const SizedBox(height: 8),
                for (var i = 0; i < _attachments.length; i++)
                  ListTile(
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    leading: const Icon(Icons.insert_drive_file_outlined),
                    title: Text(
                      _attachments[i].name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    subtitle: Text(_formatBytes(_attachments[i].size)),
                    trailing: IconButton(
                      tooltip: l10n.emailRemoveAttachment,
                      onPressed: busy
                          ? null
                          : () => setState(() => _attachments.removeAt(i)),
                      icon: const Icon(Icons.close),
                    ),
                  ),
              ],
              const SizedBox(height: 24),
              FilledButton.icon(
                onPressed: busy ? null : _send,
                icon: _sending
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.send),
                label: Text(l10n.emailSend),
              ),
            ],
          ),
        ),
      ),
    );
  }

  String _formatBytes(int bytes) {
    if (bytes < 1024) return '$bytes B';
    if (bytes < 1024 * 1024) return '${(bytes / 1024).toStringAsFixed(1)} KB';
    return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
  }
}
