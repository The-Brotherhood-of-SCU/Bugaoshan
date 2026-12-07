import 'dart:convert';
import 'dart:typed_data';

import 'package:html/dom.dart' as dom;
import 'package:html/parser.dart' as html_parser;

/// 远程图片被替换成占位文字，避免打开邮件时向外部服务器泄漏阅读行为。
const String kRemoteImagePlaceholder = '[远程图片未加载]';

/// 邮件正文里唯一允许直接保留的来源就是内联图片（cid: / data:）。
const String _remoteImageSchemePattern = r'^(?:https?:)?//';

const Set<String> _blockedTags = {
  'script',
  'iframe',
  'frame',
  'frameset',
  'object',
  'embed',
  'applet',
  'form',
  'input',
  'textarea',
  'button',
  'select',
  'option',
  'link',
  'meta',
  'base',
  'noscript',
  'svg',
  'math',
  'audio',
  'video',
  'source',
  'track',
  'template',
};

const Set<String> _urlAttributes = {
  'href',
  'src',
  'action',
  'formaction',
  'background',
  'poster',
  'xlink:href',
  'data',
};

const Set<String> _unsafeSchemes = {
  'javascript:',
  'vbscript:',
  'data:text/html',
  'livescript:',
};

/// 清洗邮件 HTML，使其可以在禁用 JS 的 WebView 中安全渲染。
///
/// - 删除脚本/iframe/表单等可执行或可提交内容的节点；
/// - 删除 `on*` 事件属性与 `javascript:` 等危险链接；
/// - 远程图片替换为 [kRemoteImagePlaceholder]，`cid:` 内联图片转成 `data:`；
/// - 注入基础排版样式（最大宽度、换行、字号、亮暗色文字），提高可读性。
///
/// 纯函数，不依赖平台能力，便于单元测试。
String sanitizeEmailHtml(
  String source, {
  Map<String, Uint8List> inlineImages = const {},
  bool darkMode = false,
}) {
  if (source.trim().isEmpty) return '';
  final document = html_parser.parse(source);

  for (final node in document.querySelectorAll(_blockedTags.join(','))) {
    node.remove();
  }

  for (final element in document.querySelectorAll('*')) {
    _sanitizeAttributes(element);
  }

  for (final image in document.querySelectorAll('img')) {
    _sanitizeImage(image, inlineImages);
  }

  _sanitizeStyleElements(document);
  _injectReadableLayout(document, darkMode: darkMode);
  return document.outerHtml;
}

/// 把 HTML 压缩成可读纯文本（无 WebView 平台的回退渲染）。
String htmlToPlainText(String source) {
  if (source.trim().isEmpty) return '';
  final document = html_parser.parse(source);
  for (final node in document.querySelectorAll(
    'script, style, noscript, head, title',
  )) {
    node.remove();
  }
  final body = document.body;
  if (body == null) return '';
  for (final element in body.querySelectorAll('br')) {
    element.replaceWith(dom.Text('\n'));
  }
  for (final element in body.querySelectorAll(
    'p, div, li, tr, h1, h2, h3, h4, h5, h6',
  )) {
    element.append(dom.Text('\n'));
  }
  final text = body.text.replaceAll(RegExp(r'[ \t]+\n'), '\n');
  return text.replaceAll(RegExp(r'\n{3,}'), '\n\n').trim();
}

/// 归一化 MIME Content-ID：去掉 `cid:` 前缀与尖括号并转小写。
String? normalizeContentId(String? value) {
  if (value == null) return null;
  var normalized = value.trim().toLowerCase();
  if (normalized.startsWith('cid:')) normalized = normalized.substring(4);
  if (normalized.startsWith('<') && normalized.endsWith('>')) {
    normalized = normalized.substring(1, normalized.length - 1);
  }
  return normalized.isEmpty ? null : normalized;
}

/// 依据文件头猜测图片 MIME，用于把内联图片转成 `data:` URI。
String? guessImageMimeType(Uint8List bytes) {
  bool startsWith(List<int> signature) {
    if (bytes.length < signature.length) return false;
    for (var i = 0; i < signature.length; i++) {
      if (bytes[i] != signature[i]) return false;
    }
    return true;
  }

  if (startsWith(const [0xff, 0xd8, 0xff])) return 'image/jpeg';
  if (startsWith(const [0x89, 0x50, 0x4e, 0x47])) return 'image/png';
  if (startsWith(const [0x47, 0x49, 0x46, 0x38])) return 'image/gif';
  if (startsWith(const [0x52, 0x49, 0x46, 0x46]) &&
      bytes.length >= 12 &&
      bytes[8] == 0x57 &&
      bytes[9] == 0x45 &&
      bytes[10] == 0x42 &&
      bytes[11] == 0x50) {
    return 'image/webp';
  }
  if (startsWith(const [0x42, 0x4d])) return 'image/bmp';
  return null;
}

void _sanitizeAttributes(dom.Element element) {
  final attributes = Map<String, String>.from(element.attributes);
  for (final entry in attributes.entries) {
    final name = entry.key.toLowerCase();
    final value = entry.value.trim();
    if (name.startsWith('on') || name == 'srcdoc' || name == 'srcset') {
      element.attributes.remove(entry.key);
      continue;
    }
    if (name == 'style' && value.toLowerCase().contains('url(')) {
      // 样式里的 url() 会触发远程资源加载，直接丢弃该样式。
      element.attributes.remove(entry.key);
      continue;
    }
    if (_urlAttributes.contains(name)) {
      final lower = value.toLowerCase().replaceAll(RegExp(r'\s+'), '');
      if (_unsafeSchemes.any(lower.startsWith)) {
        element.attributes.remove(entry.key);
      }
    }
  }
}

void _sanitizeImage(dom.Element image, Map<String, Uint8List> inlineImages) {
  final source = image.attributes['src'];
  final contentId = normalizeContentId(source);
  if (contentId != null) {
    final bytes = inlineImages[contentId];
    final mime = bytes == null ? null : guessImageMimeType(bytes);
    if (bytes != null && mime != null) {
      image.attributes['src'] = 'data:$mime;base64,${base64Encode(bytes)}';
      return;
    }
    // 拿不到内联图片内容时也不让 WebView 去请求 cid: 资源。
    image.replaceWith(_placeholderNode(kRemoteImagePlaceholder));
    return;
  }

  if (source == null || source.trim().isEmpty) {
    image.remove();
    return;
  }

  final trimmed = source.trim();
  if (trimmed.toLowerCase().startsWith('data:image/')) return;
  if (RegExp(
    _remoteImageSchemePattern,
    caseSensitive: false,
  ).hasMatch(trimmed)) {
    image.replaceWith(_placeholderNode(kRemoteImagePlaceholder));
    return;
  }
  if (_unsafeSchemes.any(trimmed.toLowerCase().startsWith)) {
    image.remove();
  }
}

dom.Element _placeholderNode(String text) {
  final placeholder = dom.Element.tag('span');
  placeholder.attributes['data-email-remote-image'] = 'true';
  placeholder.append(dom.Text(text));
  return placeholder;
}

void _sanitizeStyleElements(dom.Document document) {
  for (final style in document.querySelectorAll('style')) {
    var css = style.text;
    css = css.replaceAll(RegExp(r'@import[^;]+;', caseSensitive: false), '');
    css = css.replaceAll(
      RegExp(r'url\(\s*(?:https?:)?//[^)]*\)', caseSensitive: false),
      'none',
    );
    style.nodes
      ..clear()
      ..add(dom.Text(css));
  }
}

void _injectReadableLayout(dom.Document document, {required bool darkMode}) {
  final textColor = darkMode ? '#e6e6e6' : '#1f1f1f';
  final linkColor = darkMode ? '#8ab4f8' : '#0b57d0';
  final head = document.head ?? dom.Element.tag('head');
  if (document.head == null) {
    document.documentElement?.insertBefore(
      head,
      document.documentElement?.firstChild,
    );
  }
  head.append(
    dom.Element.tag('style')..append(
      dom.Text(
        'html,body{margin:0;padding:0;background:transparent;'
        'font-family:-apple-system,BlinkMacSystemFont,"Segoe UI",'
        'Roboto,"Helvetica Neue",Arial,sans-serif;'
        'font-size:15px;line-height:1.55;color:$textColor;'
        'word-wrap:break-word;overflow-wrap:anywhere;}'
        'body{padding:12px;}'
        'img{max-width:100%!important;height:auto!important;}'
        'table{max-width:100%!important;}'
        'pre{white-space:pre-wrap;word-break:break-word;}'
        'a{color:$linkColor;}',
      ),
    ),
  );
  head.append(
    dom.Element.tag('meta')
      ..attributes['name'] = 'viewport'
      ..attributes['content'] =
          'width=device-width, initial-scale=1.0, maximum-scale=1.0',
  );
}
