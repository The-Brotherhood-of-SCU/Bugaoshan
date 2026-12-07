import 'dart:convert';
import 'dart:typed_data';

import 'package:bugaoshan/services/email/email_html_sanitizer.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('sanitizeEmailHtml', () {
    test('移除脚本/iframe/表单等可执行节点', () {
      final html = sanitizeEmailHtml(
        '<html><body>'
        '<script>alert(1)</script>'
        '<iframe src="https://evil.example"></iframe>'
        '<object data="x"></object><embed src="x">'
        '<form action="https://evil.example"><input name="q"></form>'
        '<p>正文</p>'
        '</body></html>',
      );
      expect(html, contains('正文'));
      expect(html, isNot(contains('<script')));
      expect(html, isNot(contains('alert(1)')));
      expect(html, isNot(contains('<iframe')));
      expect(html, isNot(contains('<object')));
      expect(html, isNot(contains('<embed')));
      expect(html, isNot(contains('<form')));
      expect(html, isNot(contains('<input')));
    });

    test('移除 on* 事件属性与 javascript: 链接', () {
      final html = sanitizeEmailHtml(
        '<html><body>'
        '<a href="javascript:alert(1)" onclick="alert(2)">点我</a>'
        '<img src="x.png" onerror="alert(3)">'
        '</body></html>',
      );
      expect(html, isNot(contains('onclick')));
      expect(html, isNot(contains('onerror')));
      expect(html, isNot(contains('javascript:')));
      expect(html, contains('点我'));
    });

    test('远程图片替换为占位，不残留远程地址', () {
      final html = sanitizeEmailHtml(
        '<html><body><p>图</p><img src="https://tracker.example/pixel.png">'
        '<img src="//cdn.example/a.png"></body></html>',
      );
      expect(html, contains(kRemoteImagePlaceholder));
      expect(html, isNot(contains('tracker.example')));
      expect(html, isNot(contains('cdn.example')));
    });

    test('cid 内联图片转成 data URI', () {
      final pngBytes = Uint8List.fromList([
        0x89,
        0x50,
        0x4e,
        0x47,
        0x0d,
        0x0a,
        0x1a,
        0x0a,
        0x00,
        0x01,
      ]);
      final html = sanitizeEmailHtml(
        '<html><body><img src="cid:image001@example"></body></html>',
        inlineImages: {'image001@example': pngBytes},
      );
      expect(html, contains('data:image/png;base64,'));
      expect(html, isNot(contains('cid:image001')));
      expect(html, contains(base64Encode(pngBytes)));
    });

    test('cid 图片缺失时降级为占位', () {
      final html = sanitizeEmailHtml(
        '<html><body><img src="cid:missing"></body></html>',
      );
      expect(html, contains(kRemoteImagePlaceholder));
      expect(html, isNot(contains('cid:missing')));
    });

    test('样式里的远程 url() 被清除', () {
      final html = sanitizeEmailHtml(
        '<html><head><style>'
        '@import url("https://evil.example/a.css");'
        'body{background:url(https://evil.example/b.png)}'
        '</style></head><body><p>正文</p></body></html>',
      );
      expect(html, isNot(contains('@import')));
      expect(html, isNot(contains('evil.example')));
      expect(html, contains('正文'));
    });

    test('注入可读排版样式且保留原有结构', () {
      final html = sanitizeEmailHtml(
        '<html><body><h1>标题</h1><table><tr><td>单元格</td></tr></table></body></html>',
      );
      expect(html, contains('标题'));
      expect(html, contains('单元格'));
      expect(html, contains('word-wrap'));
      expect(html, contains('name="viewport"'));
    });

    test('空输入返回空串', () {
      expect(sanitizeEmailHtml(''), '');
      expect(sanitizeEmailHtml('   '), '');
    });
  });

  group('htmlToPlainText', () {
    test('保留可读文本并去掉脚本样式', () {
      final text = htmlToPlainText(
        '<html><head><style>p{color:red}</style></head><body>'
        '<script>secret()</script><p>第一段</p><p>第二段</p></body></html>',
      );
      expect(text, contains('第一段'));
      expect(text, contains('第二段'));
      expect(text, isNot(contains('secret()')));
      expect(text, isNot(contains('color:red')));
    });

    test('br 转成换行', () {
      expect(htmlToPlainText('<p>a<br>b</p>'), 'a\nb');
    });
  });

  group('normalizeContentId / guessImageMimeType', () {
    test('归一化 cid', () {
      expect(normalizeContentId('CID:Image001@Example'), 'image001@example');
      expect(normalizeContentId('<abc@def>'), 'abc@def');
      expect(normalizeContentId('  '), isNull);
      expect(normalizeContentId(null), isNull);
    });

    test('按文件头识别图片类型', () {
      expect(
        guessImageMimeType(Uint8List.fromList([0xff, 0xd8, 0xff, 0x00])),
        'image/jpeg',
      );
      expect(
        guessImageMimeType(
          Uint8List.fromList([0x89, 0x50, 0x4e, 0x47, 0x0d, 0x0a, 0x1a, 0x0a]),
        ),
        'image/png',
      );
      expect(guessImageMimeType(Uint8List.fromList([0x00, 0x01])), isNull);
    });
  });
}
