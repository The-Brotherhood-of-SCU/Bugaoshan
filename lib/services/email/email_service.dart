import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:bugaoshan/services/email/email_account.dart';
import 'package:bugaoshan/services/email/email_store.dart';
import 'package:bugaoshan/utils/app_log.dart';
import 'package:bugaoshan/utils/secure_storage.dart';
import 'package:enough_mail/enough_mail.dart';
import 'package:html/parser.dart' as html_parser;
import 'package:path/path.dart' as path;
import 'package:path_provider/path_provider.dart';

enum EmailConnectionStage { imapLogin, inbox, smtpLogin }

enum EmailFolder { inbox, junk, drafts, sent, trash }

extension EmailFolderFlag on EmailFolder {
  MailboxFlag get mailboxFlag => switch (this) {
    EmailFolder.inbox => MailboxFlag.inbox,
    EmailFolder.junk => MailboxFlag.junk,
    EmailFolder.drafts => MailboxFlag.drafts,
    EmailFolder.sent => MailboxFlag.sent,
    EmailFolder.trash => MailboxFlag.trash,
  };
}

/// 缓存里用 [EmailFolder.name] 作为稳定标识，解析时宽松回退收件箱。
EmailFolder emailFolderFromName(String name) => EmailFolder.values.firstWhere(
  (folder) => folder.name == name,
  orElse: () => EmailFolder.inbox,
);

/// Identifies the failed step without exposing server responses or credentials.
class EmailConnectionException implements Exception {
  const EmailConnectionException(this.stage);

  final EmailConnectionStage stage;
}

class EmailAttachment {
  const EmailAttachment({required this.name, required this.bytes});

  final String name;
  final Uint8List bytes;

  int get size => bytes.length;
}

/// Email has its own credentials and is deliberately outside ScuAuth.
class EmailService {
  EmailService({EmailStore? store}) : _store = store ?? EmailStore();

  static const String _tag = 'EmailService';
  static const _accountKey = 'campus_email_account_v1';

  /// 每次刷新从 IMAP 拉取的信封数量（缓存展示上限）。
  static const int _refreshCount = 50;
  MailClient? _client;
  EmailAccount? _account;
  final EmailStore _store;

  /// 最近一次刷新得到的信封对象：查看详情时复用，避免重复拉信封。
  /// 仅内存缓存，进程重启后由缓存列表重建 stub。
  final Map<String, MimeMessage> _mimeCache = {};

  EmailStore get store => _store;

  EmailAccount? get account => _account;

  Future<EmailAccount?> loadSavedAccount() async {
    final saved = await SecureStorageProvider.instance.read(key: _accountKey);
    if (saved == null) return null;
    try {
      return EmailAccount.fromJson(jsonDecode(saved) as Map<String, dynamic>);
    } on FormatException {
      return null;
    } on TypeError {
      return null;
    }
  }

  Future<List<MimeMessage>> connect(EmailAccount account) async {
    final mailAccount = MailAccount.fromManualSettings(
      name: 'SCU student mail',
      email: account.address,
      password: account.password,
      incomingHost: account.imapHost,
      incomingPort: account.imapPort,
      outgoingHost: account.smtpHost,
      outgoingPort: account.smtpPort,
      outgoingClientDomain: 'stu.scu.edu.cn',
    );
    final next = MailClient(mailAccount, isLogEnabled: false);
    try {
      try {
        await next.connect(timeout: const Duration(seconds: 15));
      } catch (_) {
        throw const EmailConnectionException(EmailConnectionStage.imapLogin);
      }
      late final List<MimeMessage> messages;
      try {
        await next.selectInbox();
        messages = await next.fetchMessages(
          count: 30,
          fetchPreference: FetchPreference.envelope,
        );
      } catch (_) {
        throw const EmailConnectionException(EmailConnectionStage.inbox);
      }
      // Authenticate SMTP before saving credentials, without sending a message.
      try {
        await next.supports8BitEncoding();
      } catch (_) {
        throw const EmailConnectionException(EmailConnectionStage.smtpLogin);
      }
      try {
        await next.lowLevelOutgoingMailClient.disconnect();
      } catch (_) {
        // SMTP authentication succeeded; keep the verified IMAP connection.
      }
      final previous = _client;
      _client = next;
      _account = account;
      if (previous != null) {
        try {
          await previous.disconnect();
        } catch (_) {
          // The new authenticated connection is ready even if cleanup fails.
        }
      }
      final ordered = messages.reversed.toList();
      // 连接成功后惰性打开邮件缓存库；失败只降级为「无缓存」，不影响收发。
      try {
        await _store.init();
      } catch (error, stackTrace) {
        AppLog.w(_tag, '打开邮件缓存库失败', error: error, stackTrace: stackTrace);
      }
      final cached = _rememberEnvelopes(EmailFolder.inbox, ordered);
      await _persistEnvelopes(EmailFolder.inbox, cached);
      return ordered;
    } catch (_) {
      try {
        await next.disconnect();
      } catch (_) {
        // Keep the original connection failure.
      }
      rethrow;
    }
  }

  Future<void> saveAccount(EmailAccount account) => SecureStorageProvider
      .instance
      .write(key: _accountKey, value: jsonEncode(account.toJson()));

  Future<void> forgetAccount() async {
    await SecureStorageProvider.instance.delete(key: _accountKey);
    _mimeCache.clear();
    try {
      await _store.init();
      await _store.clear();
    } catch (error, stackTrace) {
      AppLog.w(_tag, '清空邮件缓存失败', error: error, stackTrace: stackTrace);
    }
    await disconnect();
  }

  Future<List<MimeMessage>> fetchInbox({int page = 1}) async {
    return fetchFolder(EmailFolder.inbox, page: page);
  }

  Future<List<MimeMessage>> fetchFolder(
    EmailFolder folder, {
    int page = 1,
  }) async {
    final client = _requireClient();
    await client.selectMailboxByFlag(folder.mailboxFlag);
    final messages = await client.fetchMessages(
      count: 30,
      page: page,
      fetchPreference: FetchPreference.envelope,
    );
    return messages.reversed.toList();
  }

  Future<MimeMessage> readMessage(MimeMessage message) async {
    final loaded = await _requireClient().fetchMessageContents(
      message,
      maxSize: 1024 * 1024,
      markAsSeen: true,
    );
    message.isSeen = true;
    return loaded;
  }

  // ── 本地缓存 ──────────────────────────────────────────────────────

  /// 选择服务器邮箱（打开缓存中的邮件前，确保 FETCH 打到正确的文件夹）。
  Future<void> selectFolder(EmailFolder folder) async {
    await _requireClient().selectMailboxByFlag(folder.mailboxFlag);
  }

  /// 先读本地缓存：离线时也能立刻展示列表。
  Future<List<EmailCachedMessage>> loadCachedFolder(
    EmailFolder folder, {
    int limit = _refreshCount,
  }) async {
    try {
      await _store.init();
      return await _store.messages(folder.name, limit: limit);
    } catch (error, stackTrace) {
      AppLog.w(_tag, '读取邮件缓存失败', error: error, stackTrace: stackTrace);
      return const [];
    }
  }

  /// 从 IMAP 拉最近 [_refreshCount] 封信封 → 写入缓存 → 返回缓存记录。
  Future<List<EmailCachedMessage>> refreshFolder(EmailFolder folder) async {
    final client = _requireClient();
    await client.selectMailboxByFlag(folder.mailboxFlag);
    final messages = await client.fetchMessages(
      count: _refreshCount,
      fetchPreference: FetchPreference.envelope,
    );
    final ordered = messages.reversed.toList();
    final cached = _rememberEnvelopes(folder, ordered);
    await _persistEnvelopes(folder, cached);
    return cached;
  }

  /// 缓存内全文检索（主题 / 发件人 / 摘要 / 正文），最多 100 条。
  Future<List<EmailCachedMessage>> search(String keyword) async {
    try {
      await _store.init();
      return await _store.search(keyword);
    } catch (error, stackTrace) {
      AppLog.w(_tag, '搜索邮件缓存失败', error: error, stackTrace: stackTrace);
      return const [];
    }
  }

  Future<int> unreadCount(EmailFolder folder) async {
    try {
      await _store.init();
      return await _store.unreadCount(folder.name);
    } catch (_) {
      return 0;
    }
  }

  /// 为缓存记录准备可交给 [readMessage] 的 [MimeMessage]。
  ///
  /// 优先复用刷新时拿到的信封；没有时构造只带 uid 的 stub（按 UID FETCH）。
  Future<MimeMessage> prepareMessage(EmailCachedMessage message) async {
    final key = _key(emailFolderFromName(message.folder), message.uid);
    final cached = _mimeCache[key];
    if (cached != null) return cached;
    final stub = MimeMessage()..uid = message.uid;
    _mimeCache[key] = stub;
    return stub;
  }

  /// 读取缓存邮件的正文：拉取完整内容 → 写入缓存 → 标记已读。
  Future<EmailCachedMessage> readCachedMessage(
    EmailCachedMessage message,
  ) async {
    await selectFolder(emailFolderFromName(message.folder));
    final mime = await prepareMessage(message);
    final loaded = await readMessage(mime);
    return persistMessageBody(message, loaded);
  }

  /// 把已下载的完整邮件正文/附件元数据写回缓存，并标记已读。
  Future<EmailCachedMessage> persistMessageBody(
    EmailCachedMessage cached,
    MimeMessage loaded,
  ) async {
    final text = plainText(loaded);
    final html = loaded.decodeTextHtmlPart() ?? '';
    final attachmentsJson = encodeContentInfoMetadata(loaded);
    final updated = cached.copyWith(
      bodyText: text,
      bodyHtml: html,
      attachmentsJson: attachmentsJson,
      seen: true,
    );
    _mimeCache[_key(emailFolderFromName(cached.folder), cached.uid)] = loaded;
    try {
      await _store.init();
      await _store.saveMessageBody(
        cached.folder,
        cached.uid,
        text: text,
        html: html,
        attachmentsJson: attachmentsJson,
      );
      await _store.markSeen(cached.folder, cached.uid);
    } catch (error, stackTrace) {
      AppLog.w(_tag, '写入邮件正文缓存失败', error: error, stackTrace: stackTrace);
    }
    return updated;
  }

  // ── 本地草稿 ──────────────────────────────────────────────────────

  Future<List<EmailDraft>> drafts() async {
    try {
      await _store.init();
      return await _store.drafts();
    } catch (error, stackTrace) {
      AppLog.w(_tag, '读取草稿失败', error: error, stackTrace: stackTrace);
      return const [];
    }
  }

  Future<int> saveDraft(EmailDraft draft) async {
    await _store.init();
    return _store.saveDraft(draft);
  }

  Future<void> deleteDraft(int id) async {
    try {
      await _store.init();
      await _store.deleteDraft(id);
    } catch (error, stackTrace) {
      AppLog.w(_tag, '删除草稿失败', error: error, stackTrace: stackTrace);
    }
  }

  /// 草稿附件持久化格式：`[{"name": "...", "data": "<base64>"}]`。
  static String encodeAttachmentsJson(List<EmailAttachment> attachments) {
    if (attachments.isEmpty) return '';
    return jsonEncode([
      for (final attachment in attachments)
        {'name': attachment.name, 'data': base64Encode(attachment.bytes)},
    ]);
  }

  /// 宽松解析草稿附件，损坏的条目直接跳过。
  static List<EmailAttachment> decodeAttachmentsJson(String? raw) {
    if (raw == null || raw.trim().isEmpty) return const [];
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! List) return const [];
      final result = <EmailAttachment>[];
      for (final item in decoded) {
        if (item is! Map) continue;
        final name = item['name'];
        final data = item['data'];
        if (name is! String || data is! String) continue;
        try {
          result.add(EmailAttachment(name: name, bytes: base64Decode(data)));
        } on FormatException {
          continue;
        }
      }
      return result;
    } on FormatException {
      return const [];
    }
  }

  /// 附件元数据（名称/fetchId/大小），随正文一起写进缓存。
  static String encodeContentInfoMetadata(MimeMessage message) {
    final entries = <Map<String, Object?>>[];
    for (final info in message.findContentInfo()) {
      entries.add({
        'name': info.fileName ?? '',
        'fetchId': info.fetchId,
        'size': info.size ?? 0,
      });
    }
    return entries.isEmpty ? '' : jsonEncode(entries);
  }

  // ── 缓存内部实现 ──────────────────────────────────────────────────

  static String _key(EmailFolder folder, int uid) => '${folder.name}#$uid';

  /// 记录信封供详情页复用，并转成缓存记录（没有 UID 的条目无法稳定标识，跳过）。
  List<EmailCachedMessage> _rememberEnvelopes(
    EmailFolder folder,
    List<MimeMessage> messages,
  ) {
    final result = <EmailCachedMessage>[];
    for (final message in messages) {
      final uid = message.uid;
      if (uid == null) continue;
      _mimeCache[_key(folder, uid)] = message;
      result.add(_cachedFrom(folder, message, uid));
    }
    return result;
  }

  static EmailCachedMessage _cachedFrom(
    EmailFolder folder,
    MimeMessage message,
    int uid,
  ) {
    final sender = message.from?.firstOrNull;
    return EmailCachedMessage(
      folder: folder.name,
      uid: uid,
      subject: message.decodeSubject() ?? '',
      fromName: sender?.personalName ?? '',
      fromAddr: sender?.email ?? '',
      date: message.decodeDate()?.millisecondsSinceEpoch,
      seen: message.isSeen,
      hasAttachments: message.hasAttachments(),
    );
  }

  Future<void> _persistEnvelopes(
    EmailFolder folder,
    List<EmailCachedMessage> messages,
  ) async {
    if (messages.isEmpty) return;
    try {
      await _store.init();
      await _store.upsertMessages(folder.name, messages);
    } catch (error, stackTrace) {
      AppLog.w(_tag, '写入邮件缓存失败', error: error, stackTrace: stackTrace);
    }
  }

  Future<void> send({
    required String recipient,
    required String subject,
    required String body,
    List<EmailAttachment> attachments = const [],
    int? draftId,
  }) async {
    final from = _account?.address;
    if (from == null) throw StateError('Email account is not connected');
    final builder = MessageBuilder.prepareMultipartMixedMessage()
      ..from = [MailAddress(null, from)]
      ..to = [MailAddress(null, recipient)]
      ..subject = subject
      ..addTextPlain(body);
    for (final attachment in attachments) {
      builder.addBinary(
        attachment.bytes,
        MediaType.guessFromFileName(attachment.name),
        filename: attachment.name,
      );
    }
    // sendMessageBuilder 默认 appendToSent: true，发送后会把副本写入 \Sent。
    await _requireClient().sendMessageBuilder(builder);
    if (draftId != null) await deleteDraft(draftId);
  }

  Future<File> downloadAttachment(MimeMessage message, ContentInfo info) async {
    final part = await _requireClient().fetchMessagePart(message, info.fetchId);
    final bytes = decodeAttachmentBytes(part);
    if (bytes == null) throw StateError('Attachment content is unavailable');
    final base = path.basename(info.fileName ?? 'attachment');
    final safeName = base.replaceAll(RegExp(r'[<>:"/\\|?*\x00-\x1F]'), '_');
    final root = await getApplicationDocumentsDirectory();
    final directory = Directory(
      path.join(root.path, 'Bugaoshan', 'email_attachments'),
    );
    await directory.create(recursive: true);
    final file = File(
      path.join(
        directory.path,
        '${DateTime.now().microsecondsSinceEpoch}_$safeName',
      ),
    );
    return file.writeAsBytes(bytes, flush: true);
  }

  /// Loads CID referenced inline images. Large images are fetched separately
  /// because the message body is intentionally capped when it is opened.
  Future<Map<String, Uint8List>> fetchInlineImages(MimeMessage message) async {
    final infos = <ContentInfo>[
      ...message.findContentInfo(disposition: ContentDisposition.inline),
      ...message.findContentInfo(),
    ];
    final result = <String, Uint8List>{};
    final seen = <String>{};
    for (final info in infos) {
      final cid = _normalizeContentId(info.cid);
      if (cid == null || !seen.add(cid)) continue;

      MimePart? part;
      try {
        part = message.getPart(info.fetchId);
      } catch (_) {
        part = null;
      }
      var bytes = part == null ? null : decodeAttachmentBytes(part);
      if (bytes == null || bytes.isEmpty) {
        try {
          part = await _requireClient().fetchMessagePart(message, info.fetchId);
          bytes = decodeAttachmentBytes(part);
        } catch (_) {
          bytes = null;
        }
      }
      if (bytes != null && bytes.isNotEmpty) result[cid] = bytes;
    }
    return result;
  }

  static String? _normalizeContentId(String? value) {
    if (value == null) return null;
    var normalized = value.trim().toLowerCase();
    if (normalized.startsWith('cid:')) normalized = normalized.substring(4);
    if (normalized.startsWith('<') && normalized.endsWith('>')) {
      normalized = normalized.substring(1, normalized.length - 1);
    }
    return normalized.isEmpty ? null : normalized;
  }

  /// Decodes an attachment without passing raw binary data through UTF-8.
  ///
  /// Coremail can store a sent attachment with the `binary` transfer
  /// encoding. enough_mail's binary MIME decoder converts that data to a
  /// string before decoding it, which changes bytes above 0x7f and produces
  /// an unreadable file. Keep the original body for 7bit/8bit/binary parts,
  /// and also recover the occasional double-base64 encoded sent copy.
  static Uint8List? decodeAttachmentBytes(MimePart part) {
    final transferEncoding = part
        .getHeaderValue('content-transfer-encoding')
        ?.trim()
        .toLowerCase();
    final rawBody = _rawMimeBody(part);
    if (rawBody != null &&
        (transferEncoding == '7bit' ||
            transferEncoding == '8bit' ||
            transferEncoding == 'binary')) {
      return _trimMimeLineEnding(rawBody);
    }

    final decoded = part.decodeContentBinary();
    if (decoded == null) return null;

    // Some sent copies contain base64 text after the MIME layer has already
    // been decoded. Decode it once more only when the result has a known file
    // signature, so ordinary text attachments are left untouched.
    final secondPass = _decodeBase64FileBytes(decoded);
    return secondPass ?? decoded;
  }

  static Uint8List? _rawMimeBody(MimePart part) {
    final data = part.mimeData;
    if (data is BinaryMimeData) {
      final bytes = data.data;
      final marker = const <int>[13, 10, 13, 10];
      for (var i = 0; i <= bytes.length - marker.length; i++) {
        var matches = true;
        for (var j = 0; j < marker.length; j++) {
          if (bytes[i + j] != marker[j]) {
            matches = false;
            break;
          }
        }
        if (matches) return Uint8List.sublistView(bytes, i + marker.length);
      }
      return bytes;
    }
    if (data is TextMimeData) {
      return Uint8List.fromList(utf8.encode(data.body));
    }
    return null;
  }

  static Uint8List _trimMimeLineEnding(Uint8List bytes) {
    if (bytes.length >= 2 &&
        bytes[bytes.length - 2] == 13 &&
        bytes[bytes.length - 1] == 10) {
      return Uint8List.sublistView(bytes, 0, bytes.length - 2);
    }
    return bytes;
  }

  static Uint8List? _decodeBase64FileBytes(Uint8List bytes) {
    if (bytes.length < 8) return null;
    final text = String.fromCharCodes(bytes);
    if (!RegExp(r'^[A-Za-z0-9+/=\r\n\t ]+$').hasMatch(text)) {
      return null;
    }
    final compact = text.replaceAll(RegExp(r'\s'), '');
    if (compact.length < 8 || compact.length % 4 != 0) return null;
    try {
      final decoded = Uint8List.fromList(base64.decode(compact));
      return _hasKnownFileSignature(decoded) ? decoded : null;
    } on FormatException {
      return null;
    }
  }

  static bool _hasKnownFileSignature(Uint8List bytes) {
    bool startsWith(List<int> signature) {
      if (bytes.length < signature.length) return false;
      for (var i = 0; i < signature.length; i++) {
        if (bytes[i] != signature[i]) return false;
      }
      return true;
    }

    if (startsWith(const [0xff, 0xd8, 0xff]) ||
        startsWith(const [0x89, 0x50, 0x4e, 0x47, 0x0d, 0x0a, 0x1a, 0x0a]) ||
        startsWith(const [0x47, 0x49, 0x46, 0x38]) ||
        startsWith(const [0x25, 0x50, 0x44, 0x46]) ||
        startsWith(const [0x50, 0x4b, 0x03, 0x04])) {
      return true;
    }
    return bytes.length >= 12 &&
        startsWith(const [0x52, 0x49, 0x46, 0x46]) &&
        bytes[8] == 0x57 &&
        bytes[9] == 0x45 &&
        bytes[10] == 0x42 &&
        bytes[11] == 0x50;
  }

  Future<void> disconnect() async {
    final old = _client;
    _client = null;
    _account = null;
    if (old != null) {
      try {
        await old.disconnect();
      } catch (_) {
        // A dropped connection may already be closed by the server.
      }
    }
  }

  MailClient _requireClient() {
    final client = _client;
    if (client == null) throw StateError('Email account is not connected');
    return client;
  }

  static String plainText(MimeMessage message) {
    final plain = message.decodeTextPlainPart();
    if (plain != null && plain.trim().isNotEmpty) return plain;
    final html = message.decodeTextHtmlPart();
    if (html == null) return '';
    final readableHtml = html
        .replaceAll(RegExp(r'<br\s*/?>', caseSensitive: false), '\n')
        .replaceAll(
          RegExp(r'</(?:p|div|li|tr|h[1-6])\s*>', caseSensitive: false),
          '\n',
        );
    final document = html_parser.parse(readableHtml);
    document.querySelectorAll('script, style, noscript').forEach((node) {
      node.remove();
    });
    return document.body?.text.trim() ?? '';
  }
}
