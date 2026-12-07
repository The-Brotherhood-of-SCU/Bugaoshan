import 'package:bugaoshan/services/email/email_store.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

EmailCachedMessage _message({
  String folder = 'inbox',
  int uid = 1,
  String subject = '主题',
  String fromName = '发件人',
  String fromAddr = 'sender@example.com',
  int? date,
  bool seen = false,
  bool hasAttachments = false,
}) => EmailCachedMessage(
  folder: folder,
  uid: uid,
  subject: subject,
  fromName: fromName,
  fromAddr: fromAddr,
  date: date,
  seen: seen,
  hasAttachments: hasAttachments,
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  sqfliteFfiInit();
  databaseFactory = databaseFactoryFfiNoIsolate;

  late Database database;
  late EmailStore store;

  setUp(() async {
    database = await databaseFactory.openDatabase(inMemoryDatabasePath);
    store = EmailStore(database: database);
    await store.init();
  });

  tearDown(() async {
    await store.close();
  });

  group('EmailCachedMessage', () {
    test('fromRow 宽松解析脏数据', () {
      final message = EmailCachedMessage.fromRow({
        'folder': 'inbox',
        'uid': '42',
        'subject': null,
        'from_name': 123,
        'from_addr': 'a@b.com',
        'date': '1700000000000',
        'seen': 1,
        'has_attachments': 'true',
        'snippet': null,
      });
      expect(message.folder, 'inbox');
      expect(message.uid, 42);
      expect(message.subject, '');
      expect(message.fromName, '123');
      expect(message.date, 1700000000000);
      expect(message.seen, isTrue);
      expect(message.hasAttachments, isTrue);
      expect(message.bodyText, '');
      expect(message.hasBody, isFalse);
    });

    test('displaySender 优先昵称，其次地址', () {
      expect(_message(fromName: '张三').displaySender, '张三');
      expect(_message(fromName: '').displaySender, 'sender@example.com');
    });

    test('toRow/fromRow 往返保持字段', () {
      final original = _message(
        uid: 7,
        date: 1700000000000,
        seen: true,
        hasAttachments: true,
      );
      final restored = EmailCachedMessage.fromRow(original.toRow());
      expect(restored.folder, original.folder);
      expect(restored.uid, original.uid);
      expect(restored.subject, original.subject);
      expect(restored.fromName, original.fromName);
      expect(restored.date, original.date);
      expect(restored.seen, original.seen);
      expect(restored.hasAttachments, original.hasAttachments);
    });
  });

  group('EmailDraft', () {
    test('fromRow 宽松解析', () {
      final draft = EmailDraft.fromRow({
        'id': '3',
        'recipient': 'a@b.com',
        'subject': null,
        'body': '正文',
        'attachments_json': '',
        'updated_at': null,
      });
      expect(draft.id, 3);
      expect(draft.recipient, 'a@b.com');
      expect(draft.subject, '');
      expect(draft.body, '正文');
      expect(draft.updatedAt, isNull);
      expect(draft.isEmpty, isFalse);
    });

    test('isEmpty 判定空草稿', () {
      expect(const EmailDraft().isEmpty, isTrue);
      expect(const EmailDraft(subject: 'x').isEmpty, isFalse);
      expect(const EmailDraft(recipient: 'a@b.com').isEmpty, isFalse);
    });
  });

  group('likeContainsPattern', () {
    test('转义 LIKE 通配符', () {
      expect(likeContainsPattern('100%'), r'%100\%%');
      expect(likeContainsPattern('a_b'), r'%a\_b%');
      expect(likeContainsPattern('c\\d'), r'%c\\d%');
      expect(likeContainsPattern(' 账单 '), '%账单%');
    });
  });

  group('EmailStore', () {
    test('upsertMessages 按时间倒序返回且幂等', () async {
      await store.upsertMessages('inbox', [
        _message(uid: 1, date: 1000),
        _message(uid: 2, date: 2000),
      ]);
      await store.upsertMessages('inbox', [
        _message(uid: 1, date: 1000, seen: true),
      ]);

      final messages = await store.messages('inbox');
      expect(messages.map((m) => m.uid), [2, 1]);
      expect(messages.last.seen, isTrue);
    });

    test('刷新信封不会覆盖已缓存正文', () async {
      await store.upsertMessages('inbox', [_message(uid: 1)]);
      await store.saveMessageBody(
        'inbox',
        1,
        text: '完整正文内容',
        html: '<p>完整正文内容</p>',
        attachmentsJson: '[]',
      );
      await store.upsertMessages('inbox', [_message(uid: 1, subject: '新主题')]);

      final messages = await store.messages('inbox');
      expect(messages.single.subject, '新主题');
      expect(messages.single.bodyText, '完整正文内容');
      expect(messages.single.bodyHtml, '<p>完整正文内容</p>');
    });

    test('saveMessageBody 同步写入摘要', () async {
      await store.upsertMessages('inbox', [_message(uid: 1)]);
      await store.saveMessageBody('inbox', 1, text: '  第一行\n\n第二行  ');
      final messages = await store.messages('inbox');
      expect(messages.single.snippet, '第一行 第二行');
    });

    test('markSeen 与 unreadCount', () async {
      await store.upsertMessages('inbox', [
        _message(uid: 1),
        _message(uid: 2),
        _message(uid: 3, seen: true),
      ]);
      expect(await store.unreadCount('inbox'), 2);

      await store.markSeen('inbox', 1);
      expect(await store.unreadCount('inbox'), 1);
      final messages = await store.messages('inbox');
      expect(messages.firstWhere((m) => m.uid == 1).seen, isTrue);
    });

    test('search 覆盖主题/发件人/正文并转义通配符', () async {
      await store.upsertMessages('inbox', [
        _message(uid: 1, subject: '奖学金通知', fromAddr: 'a@example.com'),
        _message(uid: 2, subject: '普通邮件', fromName: '教务老师'),
      ]);
      await store.saveMessageBody('inbox', 2, text: '关于 100% 出勤的说明');

      expect((await store.search('奖学金')).single.uid, 1);
      expect((await store.search('教务')).single.uid, 2);
      expect((await store.search('100%')).single.uid, 2);
      expect(await store.search('不存在的关键词'), isEmpty);
      expect(await store.search('   '), isEmpty);
    });

    test('search 最多返回 100 条', () async {
      await store.upsertMessages('inbox', [
        for (var i = 0; i < 120; i++) _message(uid: i + 1, subject: '批量通知'),
      ]);
      expect((await store.search('批量')).length, 100);
    });

    test('草稿保存/更新/删除', () async {
      final id = await store.saveDraft(
        const EmailDraft(recipient: 'a@b.com', subject: '草稿', body: '正文'),
      );
      expect((await store.drafts()).single.subject, '草稿');

      await store.saveDraft(
        EmailDraft(id: id, recipient: 'a@b.com', subject: '改名', body: '正文'),
      );
      final drafts = await store.drafts();
      expect(drafts, hasLength(1));
      expect(drafts.single.subject, '改名');

      await store.deleteDraft(id);
      expect(await store.drafts(), isEmpty);
    });

    test('clear 清空邮件与草稿', () async {
      await store.upsertMessages('inbox', [_message(uid: 1)]);
      await store.saveDraft(const EmailDraft(subject: '草稿'));

      await store.clear();

      expect(await store.messages('inbox'), isEmpty);
      expect(await store.drafts(), isEmpty);
    });

    test('messages 支持 limit/offset 分页', () async {
      await store.upsertMessages('inbox', [
        for (var i = 0; i < 5; i++) _message(uid: i + 1, date: i * 1000),
      ]);
      final page = await store.messages('inbox', limit: 2, offset: 1);
      expect(page.map((m) => m.uid), [4, 3]);
    });

    test('close 后状态复位', () async {
      await store.close();
      expect(store.isInitialized, isFalse);
    });
  });
}
