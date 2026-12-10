import 'dart:io';

import 'package:bugaoshan/l10n/app_localizations.dart';
import 'package:bugaoshan/services/email/email_html_sanitizer.dart';
import 'package:bugaoshan/utils/app_log.dart';
import 'package:bugaoshan/utils/open_link.dart';
import 'package:bugaoshan/widgets/webview/webview_unsupported_page.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_inappwebview/flutter_inappwebview.dart';
import 'package:url_launcher/url_launcher.dart';

const String _tag = 'EmailHtmlBody';

/// 邮件 HTML 正文渲染。
///
/// - Android / iOS / 桌面：用禁用了 JavaScript 的 [InAppWebView] 渲染清洗后的 HTML；
/// - Web / Linux / 单元测试环境：回退成纯文本，避免依赖不可用的原生 WebView。
class EmailHtmlBody extends StatefulWidget {
  const EmailHtmlBody({
    super.key,
    required this.html,
    this.inlineImages = const {},
    this.height = 420,
  });

  final String html;
  final Map<String, Uint8List> inlineImages;
  final double height;

  @override
  State<EmailHtmlBody> createState() => _EmailHtmlBodyState();
}

class _EmailHtmlBodyState extends State<EmailHtmlBody> {
  String? _sanitizedCache;
  String? _cacheKey;

  String _sanitizedHtml({required bool darkMode}) {
    final key =
        '${darkMode ? 'dark' : 'light'}\u0000${widget.html.hashCode}'
        '\u0000${widget.inlineImages.length}'
        '\u0000${widget.inlineImages.hashCode}';
    final cached = _sanitizedCache;
    if (cached != null && _cacheKey == key) return cached;
    _cacheKey = key;
    _sanitizedCache = _sanitize(darkMode);
    return _sanitizedCache!;
  }

  String _sanitize(bool darkMode) {
    try {
      return sanitizeEmailHtml(
        widget.html,
        inlineImages: widget.inlineImages,
        darkMode: darkMode,
      );
    } catch (error, stackTrace) {
      AppLog.e(_tag, '清洗邮件 HTML 失败', error: error, stackTrace: stackTrace);
      return '';
    }
  }

  @override
  Widget build(BuildContext context) {
    if (!_canUseWebView) {
      final plain = htmlToPlainText(widget.html);
      return SelectableText(
        plain.isEmpty ? AppLocalizations.of(context)!.emailReadFailed : plain,
      );
    }
    final darkMode = Theme.of(context).brightness == Brightness.dark;
    final sanitized = _sanitizedHtml(darkMode: darkMode);
    if (sanitized.trim().isEmpty) {
      return SelectableText(htmlToPlainText(widget.html));
    }
    return SizedBox(
      height: widget.height,
      child: InAppWebView(
        key: ValueKey<int>(sanitized.hashCode),
        initialData: InAppWebViewInitialData(data: sanitized),
        initialSettings: InAppWebViewSettings(
          javaScriptEnabled: false,
          javaScriptCanOpenWindowsAutomatically: false,
          disableContextMenu: true,
          transparentBackground: true,
          useWideViewPort: false,
          supportZoom: false,
          cacheEnabled: false,
          allowFileAccess: false,
          allowContentAccess: false,
          supportMultipleWindows: false,
          disableDefaultErrorPage: true,
          mediaPlaybackRequiresUserGesture: true,
          verticalScrollBarEnabled: false,
        ),
        shouldOverrideUrlLoading: (controller, navigationAction) async {
          final target = navigationAction.request.url;
          if (target == null) return NavigationActionPolicy.CANCEL;
          await _confirmOpenLink(target);
          return NavigationActionPolicy.CANCEL;
        },
      ),
    );
  }

  Future<void> _confirmOpenLink(WebUri target) async {
    Uri? uri;
    try {
      uri = Uri.parse(target.toString());
    } catch (_) {
      return;
    }
    if (!const {'http', 'https', 'mailto', 'tel'}.contains(uri.scheme)) {
      AppLog.w(_tag, '忽略不支持的外部链接');
      return;
    }
    if (!mounted) return;
    final l10n = AppLocalizations.of(context)!;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('打开外部链接'),
        content: Text(uri.toString()),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: Text(l10n.cancel),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('打开'),
          ),
        ],
      ),
    );
    if (confirmed == true) {
      try {
        await openUri(uri, mode: LaunchMode.externalApplication);
      } catch (error, stackTrace) {
        AppLog.e(_tag, '打开外部链接失败', error: error, stackTrace: stackTrace);
      }
    }
  }
}

bool get _canUseWebView {
  if (kIsWeb) return false;
  if (hasNoWebViewBackend) return false;
  // 单元测试环境里没有原生平台视图，统一走纯文本回退。
  if (Platform.environment.containsKey('FLUTTER_TEST')) return false;
  return true;
}
