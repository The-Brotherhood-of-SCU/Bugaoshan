import 'dart:async';
import 'dart:typed_data';

import 'package:bugaoshan/l10n/app_localizations.dart';
import 'package:bugaoshan/pages/campus/email/email_html_body.dart';
import 'package:bugaoshan/services/email/email_service.dart';
import 'package:bugaoshan/services/email/email_store.dart';
import 'package:bugaoshan/utils/app_log.dart';
import 'package:enough_mail/enough_mail.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:open_filex/open_filex.dart';
import 'package:share_plus/share_plus.dart';

class EmailDetailPage extends StatefulWidget {
  const EmailDetailPage({
    super.key,
    required this.service,
    required this.message,
    required this.subject,
    this.cached,
  });

  final EmailService service;
  final MimeMessage message;

  /// The decoded IMAP envelope subject, before full-message header parsing.
  final String subject;

  /// 列表里的缓存记录：有正文时先离线展示，加载成功后回写缓存。
  final EmailCachedMessage? cached;

  @override
  State<EmailDetailPage> createState() => _EmailDetailPageState();
}

class _EmailDetailPageState extends State<EmailDetailPage> {
  static const String _tag = 'EmailDetailPage';

  MimeMessage? _loaded;
  EmailCachedMessage? _cached;
  bool _busy = true;
  bool _failed = false;
  String? _downloading;
  String? _sharing;
  Map<String, Uint8List> _inlineImages = const {};

  @override
  void initState() {
    super.initState();
    _cached = widget.cached;
    // 有缓存正文时先渲染，网络请求不阻塞阅读。
    _busy = !(_cached?.hasBody ?? false);
    unawaited(_load(initial: true));
  }

  Future<void> _load({bool initial = false}) async {
    if (!initial) {
      setState(() {
        _busy = _loaded == null && !(_cached?.hasBody ?? false);
        _failed = false;
      });
    }
    try {
      final message = await widget.service.readMessage(widget.message);
      Map<String, Uint8List> inlineImages = const {};
      try {
        inlineImages = await widget.service.fetchInlineImages(message);
      } catch (error, stackTrace) {
        AppLog.w(_tag, '加载内联图片失败', error: error, stackTrace: stackTrace);
      }
      final cached = _cached;
      if (cached != null) {
        try {
          _cached = await widget.service.persistMessageBody(cached, message);
        } catch (error, stackTrace) {
          AppLog.w(_tag, '回写邮件正文缓存失败', error: error, stackTrace: stackTrace);
        }
      }
      if (!mounted) return;
      setState(() {
        _loaded = message;
        _inlineImages = inlineImages;
      });
    } catch (error, stackTrace) {
      AppLog.w(_tag, '加载邮件详情失败', error: error, stackTrace: stackTrace);
      if (!mounted) return;
      setState(() => _failed = !(_cached?.hasBody ?? false));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _openAttachment(ContentInfo info) async {
    if (_downloading != null) return;
    setState(() => _downloading = info.fetchId);
    final l10n = AppLocalizations.of(context)!;
    try {
      final file = await widget.service.downloadAttachment(_loaded!, info);
      final result = await OpenFilex.open(file.path);
      if (!mounted) return;
      if (result.type != ResultType.done) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(l10n.emailOpenFailed)));
      }
    } catch (error, stackTrace) {
      AppLog.e(_tag, '打开附件失败', error: error, stackTrace: stackTrace);
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(l10n.emailAttachmentFailed)));
    } finally {
      if (mounted) setState(() => _downloading = null);
    }
  }

  Future<void> _shareAttachment(ContentInfo info) async {
    if (_sharing != null || _downloading != null) return;
    setState(() => _sharing = info.fetchId);
    final l10n = AppLocalizations.of(context)!;
    try {
      final file = await widget.service.downloadAttachment(_loaded!, info);
      await SharePlus.instance.share(
        ShareParams(files: [XFile(file.path)], subject: widget.subject),
      );
    } catch (error, stackTrace) {
      AppLog.e(_tag, '分享附件失败', error: error, stackTrace: stackTrace);
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(l10n.emailAttachmentFailed)));
    } finally {
      if (mounted) setState(() => _sharing = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final message = _loaded;
    final cached = _cached;
    return Scaffold(
      appBar: AppBar(title: Text(l10n.campusEmail)),
      body: _busy
          ? const Center(child: CircularProgressIndicator())
          : message != null
          ? _buildMessage(message, l10n)
          : cached != null && cached.hasBody
          ? _buildCachedMessage(cached, l10n)
          : Center(
              child: _failed
                  ? FilledButton(
                      onPressed: _load,
                      child: Text(l10n.emailReadFailed),
                    )
                  : const SizedBox.shrink(),
            ),
    );
  }

  Widget _buildMessage(MimeMessage message, AppLocalizations l10n) {
    final sender = message.from?.firstOrNull;
    final senderText = sender == null
        ? ''
        : sender.personalName?.isNotEmpty == true
        ? '${sender.personalName} <${sender.email}>'
        : sender.email;
    final date = message.decodeDate();
    final attachments = message.findContentInfo();
    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        Text(widget.subject, style: Theme.of(context).textTheme.headlineSmall),
        const SizedBox(height: 16),
        Text(senderText, style: Theme.of(context).textTheme.titleSmall),
        if (date != null) ...[
          const SizedBox(height: 4),
          Text(
            DateFormat('yyyy-MM-dd HH:mm').format(date),
            style: Theme.of(context).textTheme.bodySmall,
          ),
        ],
        const Divider(height: 32),
        _buildBody(message),
        if (attachments.isNotEmpty) ...[
          const Divider(height: 32),
          Text(
            l10n.emailAttachment,
            style: Theme.of(context).textTheme.titleMedium,
          ),
          for (final info in attachments) _buildAttachmentTile(info, l10n),
        ],
      ],
    );
  }

  Widget _buildAttachmentTile(ContentInfo info, AppLocalizations l10n) {
    final busy = _downloading == info.fetchId || _sharing == info.fetchId;
    return ListTile(
      contentPadding: EdgeInsets.zero,
      leading: const Icon(Icons.attach_file),
      title: Text(info.fileName ?? l10n.emailAttachment),
      subtitle: info.size == null ? null : Text('${info.size} B'),
      trailing: busy
          ? const SizedBox(
              width: 20,
              height: 20,
              child: CircularProgressIndicator(strokeWidth: 2),
            )
          : Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                IconButton(
                  icon: const Icon(Icons.share_outlined),
                  tooltip: '分享',
                  onPressed: () => _shareAttachment(info),
                ),
                IconButton(
                  icon: const Icon(Icons.open_in_new),
                  tooltip: '打开',
                  onPressed: () => _openAttachment(info),
                ),
              ],
            ),
      onTap: () => _openAttachment(info),
    );
  }

  Widget _buildCachedMessage(EmailCachedMessage cached, AppLocalizations l10n) {
    final date = cached.dateTime;
    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        Text(widget.subject, style: Theme.of(context).textTheme.headlineSmall),
        const SizedBox(height: 16),
        Text(
          cached.displaySender,
          style: Theme.of(context).textTheme.titleSmall,
        ),
        if (date != null) ...[
          const SizedBox(height: 4),
          Text(
            DateFormat('yyyy-MM-dd HH:mm').format(date),
            style: Theme.of(context).textTheme.bodySmall,
          ),
        ],
        const Divider(height: 32),
        _buildCachedBody(cached),
        const SizedBox(height: 24),
        Text(
          '当前显示本机缓存的邮件内容，联网后可加载完整正文与附件。',
          style: Theme.of(context).textTheme.bodySmall,
        ),
        const SizedBox(height: 8),
        FilledButton.icon(
          onPressed: _load,
          icon: const Icon(Icons.refresh),
          label: Text(l10n.refresh),
        ),
      ],
    );
  }

  Widget _buildCachedBody(EmailCachedMessage cached) {
    if (cached.bodyHtml.trim().isNotEmpty) {
      return EmailHtmlBody(
        html: cached.bodyHtml,
        height: _htmlBodyHeight(context),
      );
    }
    return SelectableText(cached.bodyText);
  }

  Widget _buildBody(MimeMessage message) {
    final html = message.decodeTextHtmlPart();
    if (html != null && html.trim().isNotEmpty) {
      return EmailHtmlBody(
        html: html,
        inlineImages: _inlineImages,
        height: _htmlBodyHeight(context),
      );
    }
    return _PlainEmailBody(
      text: EmailService.plainText(message),
      images: _inlineImages,
    );
  }

  static double _htmlBodyHeight(BuildContext context) =>
      (MediaQuery.sizeOf(context).height * 0.55).clamp(260.0, 620.0);
}

class _PlainEmailBody extends StatelessWidget {
  const _PlainEmailBody({required this.text, required this.images});

  final String text;
  final Map<String, Uint8List> images;

  @override
  Widget build(BuildContext context) {
    final cidPattern = RegExp(r'\[cid:([^\]]+)\]', caseSensitive: false);
    final matches = cidPattern.allMatches(text).toList();
    if (matches.isEmpty) return SelectableText(text);

    final children = <Widget>[];
    var offset = 0;
    for (final match in matches) {
      final before = text.substring(offset, match.start).trim();
      if (before.isNotEmpty) children.add(SelectableText(before));
      final cid = match.group(1)!.trim().toLowerCase();
      final image = images[cid];
      if (image != null) {
        children.add(
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Image.memory(image, fit: BoxFit.contain),
          ),
        );
      } else {
        children.add(SelectableText(match.group(0)!));
      }
      offset = match.end;
    }
    final after = text.substring(offset).trim();
    if (after.isNotEmpty) children.add(SelectableText(after));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: children,
    );
  }
}
