import 'dart:async';
import 'dart:io';

import 'package:bugaoshan/utils/app_log.dart';
import 'package:bugaoshan/utils/json_utils.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:sqflite/sqflite.dart';

const String _tag = 'EmailStore';

/// 本地缓存的邮件信封 + 正文。
///
/// 与 IMAP 的 `MimeMessage` 解耦：只保留列表/搜索/离线正文需要的字段，
/// 所有字段都做宽松解析，脏数据回退默认值而不是抛异常。
class EmailCachedMessage {
  const EmailCachedMessage({
    required this.folder,
    required this.uid,
    this.subject = '',
    this.fromName = '',
    this.fromAddr = '',
    this.date,
    this.seen = false,
    this.hasAttachments = false,
    this.snippet = '',
    this.bodyText = '',
    this.bodyHtml = '',
    this.attachmentsJson = '',
  });

  /// 邮箱文件夹的稳定标识（`EmailFolder.name`，如 `inbox`）。
  final String folder;
  final int uid;
  final String subject;
  final String fromName;
  final String fromAddr;

  /// Unix 毫秒时间戳；服务端的 Date 头可能缺失，此时为 null。
  final int? date;
  final bool seen;
  final bool hasAttachments;
  final String snippet;
  final String bodyText;
  final String bodyHtml;
  final String attachmentsJson;

  bool get hasBody => bodyText.trim().isNotEmpty || bodyHtml.trim().isNotEmpty;

  String get displaySender => fromName.trim().isNotEmpty ? fromName : fromAddr;

  DateTime? get dateTime =>
      date == null ? null : DateTime.fromMillisecondsSinceEpoch(date!);

  factory EmailCachedMessage.fromRow(Map<String, Object?> row) =>
      EmailCachedMessage(
        folder: safeString(row['folder']),
        uid: safeInt(row['uid']),
        subject: safeString(row['subject']),
        fromName: safeString(row['from_name']),
        fromAddr: safeString(row['from_addr']),
        date: row['date'] == null ? null : safeInt(row['date']),
        seen: safeBool(row['seen']),
        hasAttachments: safeBool(row['has_attachments']),
        snippet: safeString(row['snippet']),
        bodyText: safeString(row['body_text']),
        bodyHtml: safeString(row['body_html']),
        attachmentsJson: safeString(row['attachments_json']),
      );

  Map<String, Object?> toRow() => {
    'folder': folder,
    'uid': uid,
    'subject': subject,
    'from_name': fromName,
    'from_addr': fromAddr,
    'date': date,
    'seen': seen ? 1 : 0,
    'has_attachments': hasAttachments ? 1 : 0,
    'snippet': snippet,
    'body_text': bodyText,
    'body_html': bodyHtml,
    'attachments_json': attachmentsJson,
  };

  EmailCachedMessage copyWith({
    String? subject,
    String? fromName,
    String? fromAddr,
    int? date,
    bool? seen,
    bool? hasAttachments,
    String? snippet,
    String? bodyText,
    String? bodyHtml,
    String? attachmentsJson,
  }) => EmailCachedMessage(
    folder: folder,
    uid: uid,
    subject: subject ?? this.subject,
    fromName: fromName ?? this.fromName,
    fromAddr: fromAddr ?? this.fromAddr,
    date: date ?? this.date,
    seen: seen ?? this.seen,
    hasAttachments: hasAttachments ?? this.hasAttachments,
    snippet: snippet ?? this.snippet,
    bodyText: bodyText ?? this.bodyText,
    bodyHtml: bodyHtml ?? this.bodyHtml,
    attachmentsJson: attachmentsJson ?? this.attachmentsJson,
  );
}

/// 本地草稿。附件以 JSON 字符串保存（见 `EmailService.encodeAttachmentsJson`）。
class EmailDraft {
  const EmailDraft({
    this.id,
    this.recipient = '',
    this.subject = '',
    this.body = '',
    this.attachmentsJson = '',
    this.updatedAt,
  });

  final int? id;
  final String recipient;
  final String subject;
  final String body;
  final String attachmentsJson;
  final int? updatedAt;

  bool get isEmpty =>
      recipient.trim().isEmpty &&
      subject.trim().isEmpty &&
      body.trim().isEmpty &&
      attachmentsJson.trim().isEmpty;

  DateTime? get updatedAtTime => updatedAt == null
      ? null
      : DateTime.fromMillisecondsSinceEpoch(updatedAt!);

  factory EmailDraft.fromRow(Map<String, Object?> row) => EmailDraft(
    id: row['id'] == null ? null : safeInt(row['id']),
    recipient: safeString(row['recipient']),
    subject: safeString(row['subject']),
    body: safeString(row['body']),
    attachmentsJson: safeString(row['attachments_json']),
    updatedAt: row['updated_at'] == null ? null : safeInt(row['updated_at']),
  );

  Map<String, Object?> toRow() => {
    'recipient': recipient,
    'subject': subject,
    'body': body,
    'attachments_json': attachmentsJson,
    'updated_at': updatedAt ?? DateTime.now().millisecondsSinceEpoch,
  };

  EmailDraft copyWith({
    int? id,
    String? recipient,
    String? subject,
    String? body,
    String? attachmentsJson,
    int? updatedAt,
  }) => EmailDraft(
    id: id ?? this.id,
    recipient: recipient ?? this.recipient,
    subject: subject ?? this.subject,
    body: body ?? this.body,
    attachmentsJson: attachmentsJson ?? this.attachmentsJson,
    updatedAt: updatedAt ?? this.updatedAt,
  );
}

/// 把关键词转成 SQL `LIKE` 的「包含」模式，并转义 `%` / `_` / `\`。
///
/// 抽成纯函数便于单测，避免用户输入 `100%` 时被当成通配符。
String likeContainsPattern(String keyword) {
  final escaped = keyword
      .trim()
      .replaceAll(r'\', r'\\')
      .replaceAll('%', r'\%')
      .replaceAll('_', r'\_');
  return '%$escaped%';
}

/// 校园邮箱的本地 SQLite 缓存（独立数据库 `bugaoshan_mail.db`）。
///
/// 惰性打开：构造时不接触磁盘，[init] 才建库建表，避免应用启动时打开第二个库。
class EmailStore {
  EmailStore({Database? database}) : _injected = database;

  static const String databaseName = 'bugaoshan_mail.db';
  static const int _schemaVersion = 1;

  final Database? _injected;
  Database? _db;
  Future<void>? _initFuture;

  bool get isInitialized => _db != null;

  /// 建库建表；重复调用安全（幂等）。
  Future<void> init() {
    final pending = _initFuture;
    if (pending != null) return _guardInit(pending);
    final future = _open();
    _initFuture = future;
    return _guardInit(future);
  }

  Future<void> _guardInit(Future<void> future) async {
    try {
      await future;
    } catch (error, stackTrace) {
      AppLog.e(_tag, '初始化邮件缓存数据库失败', error: error, stackTrace: stackTrace);
      _initFuture = null;
      rethrow;
    }
  }

  Future<void> _open() async {
    final db = _injected ?? await _openDefaultDatabase();
    await _createTables(db);
    _db = db;
  }

  Future<Database> _openDefaultDatabase() async {
    final directory = await getApplicationSupportDirectory();
    final directoryPath = p.join(directory.path, 'Bugaoshan');
    await Directory(directoryPath).create(recursive: true);
    return openDatabase(
      p.join(directoryPath, databaseName),
      version: _schemaVersion,
      onCreate: (db, version) => _createTables(db),
    );
  }

  static Future<void> _createTables(DatabaseExecutor db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS messages (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        folder TEXT NOT NULL,
        uid INTEGER NOT NULL,
        subject TEXT,
        from_name TEXT,
        from_addr TEXT,
        date INTEGER,
        seen INTEGER,
        has_attachments INTEGER,
        snippet TEXT,
        body_text TEXT,
        body_html TEXT,
        attachments_json TEXT,
        UNIQUE(folder, uid)
      )
    ''');
    await db.execute('''
      CREATE TABLE IF NOT EXISTS drafts (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        recipient TEXT,
        subject TEXT,
        body TEXT,
        attachments_json TEXT,
        updated_at INTEGER
      )
    ''');
  }

  Future<Database> _requireDb() async {
    await init();
    final db = _db;
    if (db == null) throw StateError('EmailStore is not initialized');
    return db;
  }

  /// 写入/更新最近一次从服务器拉取的信封。
  ///
  /// 已缓存的正文字段不会被覆盖：只用 [ConflictAlgorithm.ignore] 插入新行，
  /// 再对已存在的行补齐信封字段，避免刷新列表后离线正文丢失。
  Future<void> upsertMessages(
    String folder,
    List<EmailCachedMessage> messages,
  ) async {
    if (messages.isEmpty) return;
    final db = await _requireDb();
    final batch = db.batch();
    for (final message in messages) {
      batch.insert(
        'messages',
        message.toRow(),
        conflictAlgorithm: ConflictAlgorithm.ignore,
      );
      batch.update(
        'messages',
        {
          'subject': message.subject,
          'from_name': message.fromName,
          'from_addr': message.fromAddr,
          'date': message.date,
          'seen': message.seen ? 1 : 0,
          'has_attachments': message.hasAttachments ? 1 : 0,
        },
        where: 'folder = ? AND uid = ?',
        whereArgs: [folder, message.uid],
      );
    }
    await batch.commit(noResult: true);
  }

  Future<List<EmailCachedMessage>> messages(
    String folder, {
    int limit = 50,
    int offset = 0,
  }) async {
    final db = await _requireDb();
    final rows = await db.query(
      'messages',
      where: 'folder = ?',
      whereArgs: [folder],
      orderBy: 'COALESCE(date, 0) DESC, uid DESC',
      limit: limit,
      offset: offset,
    );
    return rows.map(EmailCachedMessage.fromRow).toList(growable: false);
  }

  /// 本地全文检索：主题 / 发件人 / 摘要 / 正文纯文本，最多返回 100 条。
  Future<List<EmailCachedMessage>> search(String keyword) async {
    if (keyword.trim().isEmpty) return const [];
    final pattern = likeContainsPattern(keyword);
    final db = await _requireDb();
    final rows = await db.query(
      'messages',
      where:
          "subject LIKE ? ESCAPE '\\' "
          "OR from_name LIKE ? ESCAPE '\\' "
          "OR from_addr LIKE ? ESCAPE '\\' "
          "OR snippet LIKE ? ESCAPE '\\' "
          "OR body_text LIKE ? ESCAPE '\\'",
      whereArgs: [pattern, pattern, pattern, pattern, pattern],
      orderBy: 'COALESCE(date, 0) DESC, uid DESC',
      limit: 100,
    );
    return rows.map(EmailCachedMessage.fromRow).toList(growable: false);
  }

  Future<void> markSeen(String folder, int uid) async {
    final db = await _requireDb();
    await db.update(
      'messages',
      {'seen': 1},
      where: 'folder = ? AND uid = ?',
      whereArgs: [folder, uid],
    );
  }

  /// 保存已下载的信封正文；正文纯文本同时写入摘要，供搜索与列表预览。
  Future<void> saveMessageBody(
    String folder,
    int uid, {
    String? text,
    String? html,
    String? attachmentsJson,
  }) async {
    final values = <String, Object?>{};
    if (text != null) {
      values['body_text'] = text;
      final snippet = text.replaceAll(RegExp(r'\s+'), ' ').trim();
      values['snippet'] = snippet.length > 120
          ? snippet.substring(0, 120)
          : snippet;
    }
    if (html != null) values['body_html'] = html;
    if (attachmentsJson != null) values['attachments_json'] = attachmentsJson;
    if (values.isEmpty) return;
    final db = await _requireDb();
    await db.update(
      'messages',
      values,
      where: 'folder = ? AND uid = ?',
      whereArgs: [folder, uid],
    );
  }

  Future<int> unreadCount(String folder) async {
    final db = await _requireDb();
    final rows = await db.rawQuery(
      'SELECT COUNT(*) AS total FROM messages WHERE folder = ? AND seen = 0',
      [folder],
    );
    return rows.isEmpty ? 0 : safeInt(rows.first['total']);
  }

  Future<List<EmailDraft>> drafts() async {
    final db = await _requireDb();
    final rows = await db.query(
      'drafts',
      orderBy: 'COALESCE(updated_at, 0) DESC',
    );
    return rows.map(EmailDraft.fromRow).toList(growable: false);
  }

  /// 保存草稿并返回其 id；[EmailDraft.id] 非空时原地更新。
  Future<int> saveDraft(EmailDraft draft) async {
    final db = await _requireDb();
    final values = draft.toRow();
    final id = draft.id;
    if (id != null) {
      await db.update('drafts', values, where: 'id = ?', whereArgs: [id]);
      return id;
    }
    return db.insert('drafts', values);
  }

  Future<void> deleteDraft(int id) async {
    final db = await _requireDb();
    await db.delete('drafts', where: 'id = ?', whereArgs: [id]);
  }

  /// 解绑账号时清空缓存（保留数据库文件）。
  Future<void> clear() async {
    final db = await _requireDb();
    await db.delete('messages');
    await db.delete('drafts');
  }

  /// 丢弃数据库连接；下次调用 [init] 会重新打开。
  Future<void> close() async {
    final db = _db;
    _db = null;
    _initFuture = null;
    if (db == null) return;
    try {
      await db.close();
    } catch (error, stackTrace) {
      AppLog.w(_tag, '关闭邮件缓存数据库失败', error: error, stackTrace: stackTrace);
    }
  }
}
