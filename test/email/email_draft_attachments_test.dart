import 'dart:convert';
import 'dart:typed_data';

import 'package:bugaoshan/services/email/email_service.dart';
import 'package:flutter_test/flutter_test.dart';

EmailAttachment _attachment(String name, List<int> bytes) =>
    EmailAttachment(name: name, bytes: Uint8List.fromList(bytes));

void main() {
  group('encodeAttachmentsJson / decodeAttachmentsJson', () {
    test('空附件返回空串', () {
      expect(EmailService.encodeAttachmentsJson(const []), '');
      expect(EmailService.decodeAttachmentsJson(''), isEmpty);
      expect(EmailService.decodeAttachmentsJson(null), isEmpty);
    });

    test('往返保持文件名与字节', () {
      final attachments = [
        _attachment('a.pdf', [1, 2, 3]),
        _attachment('图片.png', [0xff, 0xd8, 0xff]),
      ];
      final restored = EmailService.decodeAttachmentsJson(
        EmailService.encodeAttachmentsJson(attachments),
      );
      expect(restored, hasLength(2));
      expect(restored[0].name, 'a.pdf');
      expect(restored[0].bytes, attachments[0].bytes);
      expect(restored[1].name, '图片.png');
      expect(restored[1].bytes, attachments[1].bytes);
    });

    test('损坏的 JSON 与条目被宽松跳过', () {
      expect(EmailService.decodeAttachmentsJson('不是 JSON'), isEmpty);

      final bad = jsonEncode([
        {
          'name': 'ok.txt',
          'data': base64Encode([1, 2]),
        },
        {'name': 'missing-data'},
        {
          'data': base64Encode([3]),
        },
        'not-a-map',
        {'name': 'bad-base64', 'data': '***'},
      ]);
      final restored = EmailService.decodeAttachmentsJson(bad);
      expect(restored, hasLength(1));
      expect(restored.single.name, 'ok.txt');
      expect(restored.single.bytes, [1, 2]);
    });
  });

  group('emailFolderFromName', () {
    test('已知名称解析为对应文件夹', () {
      expect(emailFolderFromName('inbox'), EmailFolder.inbox);
      expect(emailFolderFromName('sent'), EmailFolder.sent);
      expect(emailFolderFromName('trash'), EmailFolder.trash);
    });

    test('未知名称回退收件箱', () {
      expect(emailFolderFromName('unknown'), EmailFolder.inbox);
      expect(emailFolderFromName(''), EmailFolder.inbox);
    });
  });
}
