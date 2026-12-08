import 'dart:async';

import 'package:bugaoshan/injection/injector.dart';
import 'package:bugaoshan/l10n/app_localizations.dart';
import 'package:bugaoshan/pages/campus/email/email_compose_page.dart';
import 'package:bugaoshan/pages/campus/email/email_detail_page.dart';
import 'package:bugaoshan/services/email/email_account.dart';
import 'package:bugaoshan/services/email/email_service.dart';
import 'package:bugaoshan/services/email/email_store.dart';
import 'package:bugaoshan/utils/app_log.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';

class EmailPage extends StatefulWidget {
  const EmailPage({super.key});

  @override
  State<EmailPage> createState() => _EmailPageState();
}

class _EmailPageState extends State<EmailPage> {
  static const String _tag = 'EmailPage';

  /// 邮箱服务是 DI 共享单例：页面退出时不主动断连，避免打断后台缓存刷新。
  /// 尚未装配 DI 的场景（部分 Widget 测试）退化为页面自持实例。
  late final EmailService _service = getIt.isRegistered<EmailService>()
      ? getIt<EmailService>()
      : EmailService();

  bool get _ownsService => !getIt.isRegistered<EmailService>();

  final _formKey = GlobalKey<FormState>();
  final _serverSettingsController = ExpansibleController();
  final _address = TextEditingController();
  final _password = TextEditingController();
  final _imapHost = TextEditingController(text: EmailAccount.defaultHost);
  final _imapPort = TextEditingController(text: '993');
  final _smtpHost = TextEditingController(text: EmailAccount.defaultHost);
  final _smtpPort = TextEditingController(text: '465');
  final _searchController = TextEditingController();
  final _searchFocus = FocusNode();

  List<EmailCachedMessage> _messages = const [];
  List<EmailCachedMessage> _searchResults = const [];
  List<EmailDraft> _drafts = const [];
  EmailFolder _folder = EmailFolder.inbox;
  bool _busy = true;
  bool _refreshing = false;
  bool _connected = false;
  bool _offline = false;
  bool _searchVisible = false;
  bool _searching = false;
  String _query = '';
  int _unreadInbox = 0;
  bool _obscurePassword = true;
  String? _error;

  bool get _searchActive => _searchVisible && _query.isNotEmpty;

  @override
  void initState() {
    super.initState();
    unawaited(_restore());
  }

  Future<void> _restore() async {
    try {
      final saved = await _service.loadSavedAccount();
      if (saved == null) {
        if (mounted) setState(() => _busy = false);
        return;
      }
      if (!mounted) return;
      _fill(saved);
      await _openMailbox(saved);
    } catch (error, stackTrace) {
      AppLog.e(_tag, '恢复邮箱账号失败', error: error, stackTrace: stackTrace);
      if (mounted) {
        setState(() {
          _busy = false;
          _error = AppLocalizations.of(context)!.emailConnectFailed;
        });
      }
    }
  }

  /// 先展示缓存（离线可用），再在后台连接并刷新。
  Future<void> _openMailbox(EmailAccount account) async {
    final cached = await _service.loadCachedFolder(EmailFolder.inbox);
    final unread = await _service.unreadCount(EmailFolder.inbox);
    if (!mounted) return;
    setState(() {
      _messages = cached;
      _unreadInbox = unread;
      _connected = true;
      _busy = false;
    });
    if (_service.account != null) {
      await _refreshCurrentFolder(silent: true);
      return;
    }
    await _connect(account, persist: false);
  }

  void _fill(EmailAccount account) {
    _address.text = EmailAccount.usernameFromAddress(account.address);
    _password.text = account.password;
    _imapHost.text = account.imapHost;
    _imapPort.text = account.imapPort.toString();
    _smtpHost.text = account.smtpHost;
    _smtpPort.text = account.smtpPort.toString();
  }

  Future<void> _connect(EmailAccount account, {required bool persist}) async {
    setState(() {
      _busy = _messages.isEmpty && !_connected;
      _error = null;
    });
    try {
      await _service.connect(account);
      if (persist) await _service.saveAccount(account);
      if (!mounted) return;
      setState(() {
        _connected = true;
        _offline = false;
        _busy = false;
        _error = null;
      });
      await _refreshCurrentFolder(silent: true);
    } catch (error, stackTrace) {
      AppLog.w(_tag, '连接邮箱失败', error: error, stackTrace: stackTrace);
      if (!mounted) return;
      setState(() {
        _busy = false;
        _offline = _connected;
        _error = _connectionError(AppLocalizations.of(context)!, error);
      });
    }
  }

  String _connectionError(AppLocalizations l10n, Object error) {
    if (error is EmailConnectionException) {
      return switch (error.stage) {
        EmailConnectionStage.imapLogin => l10n.emailImapConnectionFailed,
        EmailConnectionStage.inbox => l10n.emailInboxConnectionFailed,
        EmailConnectionStage.smtpLogin => l10n.emailSmtpConnectionFailed,
      };
    }
    return l10n.emailConnectFailed;
  }

  Future<void> _openWebmail() async {
    try {
      final opened = await launchUrl(
        Uri.parse('https://mail.stu.scu.edu.cn/'),
        mode: LaunchMode.externalApplication,
      );
      if (opened || !mounted) return;
    } catch (_) {
      if (!mounted) return;
    }
    _showSnack(AppLocalizations.of(context)!.emailOpenWebmailFailed);
  }

  void _showSnack(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  void _submit() {
    if (!_formKey.currentState!.validate()) {
      if (_imapHost.text.trim().isEmpty ||
          !_validPort(_imapPort.text) ||
          _smtpHost.text.trim().isEmpty ||
          !_validPort(_smtpPort.text)) {
        _serverSettingsController.expand();
      }
      return;
    }
    unawaited(_submitWithConsent());
  }

  /// 首次连接前要求用户同意「校园邮箱使用须知」；已同意则直接继续。
  Future<void> _submitWithConsent() async {
    if (!await _ensureConsent()) return;
    final account = EmailAccount(
      address: EmailAccount.addressForUsername(_address.text),
      password: _password.text,
      imapHost: _imapHost.text.trim(),
      imapPort: int.parse(_imapPort.text.trim()),
      smtpHost: _smtpHost.text.trim(),
      smtpPort: int.parse(_smtpPort.text.trim()),
    );
    unawaited(_connect(account, persist: true));
  }

  static const String _emailConsentKey = 'email_consent_v1';

  Future<bool> _ensureConsent() async {
    final prefs = await SharedPreferences.getInstance();
    if (prefs.getBool(_emailConsentKey) ?? false) return true;
    if (!mounted) return false;
    final l10n = AppLocalizations.of(context)!;
    final agreed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(l10n.campusEmail),
        content: const Text(
          '本功能通过 IMAP/SMTP 连接四川大学学生邮箱服务器'
          '（@stu.scu.edu.cn）收发邮件。连接时填写的「客户端专用密码」将加密保存'
          '在本机系统安全存储中，仅用于登录邮箱服务器，不会上传到其他任何服务器；'
          '邮件收发也只在你操作时进行。\n\n'
          '邮件信封与正文会暂存在本机，用于离线查看与搜索。\n\n'
          '点击「同意并连接」即表示你已阅读并同意上述内容。',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: Text(l10n.cancel),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('同意并连接'),
          ),
        ],
      ),
    );
    if (agreed != true) return false;
    await prefs.setBool(_emailConsentKey, true);
    return true;
  }

  Future<void> _refreshCurrentFolder({bool silent = false}) async {
    if (_refreshing) return;
    if (_folder == EmailFolder.drafts) {
      await _loadDrafts();
      return;
    }
    setState(() => _refreshing = true);
    try {
      final messages = await _service.refreshFolder(_folder);
      final unread = await _service.unreadCount(EmailFolder.inbox);
      if (!mounted) return;
      setState(() {
        _messages = messages;
        _unreadInbox = unread;
        _offline = false;
        _error = null;
      });
    } catch (error, stackTrace) {
      AppLog.w(_tag, '刷新邮件文件夹失败', error: error, stackTrace: stackTrace);
      if (!mounted) return;
      setState(() => _offline = _connected);
      if (!silent) _showSnack(AppLocalizations.of(context)!.emailLoadFailed);
    } finally {
      if (mounted) setState(() => _refreshing = false);
    }
  }

  Future<void> _loadCachedFolder(EmailFolder folder) async {
    if (folder == EmailFolder.drafts) {
      await _loadDrafts();
      return;
    }
    final cached = await _service.loadCachedFolder(folder);
    final unread = await _service.unreadCount(EmailFolder.inbox);
    if (!mounted) return;
    setState(() {
      _messages = cached;
      _unreadInbox = unread;
    });
  }

  Future<void> _loadDrafts() async {
    final drafts = await _service.drafts();
    if (!mounted) return;
    setState(() => _drafts = drafts);
  }

  Future<void> _selectFolder(EmailFolder folder) async {
    setState(() {
      _folder = folder;
      _busy = true;
      _searchVisible = false;
      _query = '';
      _searchController.clear();
    });
    await _loadCachedFolder(folder);
    if (!mounted) return;
    setState(() => _busy = false);
    await _refreshCurrentFolder(silent: true);
  }

  void _toggleSearch() {
    setState(() {
      _searchVisible = !_searchVisible;
      if (!_searchVisible) {
        _query = '';
        _searchResults = const [];
        _searchController.clear();
      }
    });
    if (_searchVisible) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _searchFocus.requestFocus();
      });
    }
  }

  void _clearSearch() {
    setState(() {
      _query = '';
      _searchResults = const [];
    });
    _searchController.clear();
  }

  Future<void> _runSearch(String keyword) async {
    final query = keyword.trim();
    if (query.isEmpty) {
      _clearSearch();
      return;
    }
    setState(() {
      _query = query;
      _searching = true;
    });
    try {
      final results = await _service.search(query);
      if (!mounted) return;
      setState(() => _searchResults = results);
      if (results.isEmpty) {
        _showSnack('未找到匹配的邮件：本地搜索只覆盖已缓存的邮件');
      }
    } catch (error, stackTrace) {
      AppLog.e(_tag, '搜索邮件失败', error: error, stackTrace: stackTrace);
      _showSnack(AppLocalizations.of(context)!.emailLoadFailed);
    } finally {
      if (mounted) setState(() => _searching = false);
    }
  }

  Future<void> _openMessage(EmailCachedMessage message) async {
    if (_service.account != null) {
      try {
        await _service.selectFolder(emailFolderFromName(message.folder));
      } catch (error, stackTrace) {
        AppLog.w(_tag, '切换邮箱文件夹失败', error: error, stackTrace: stackTrace);
      }
    }
    final mime = await _service.prepareMessage(message);
    if (!mounted) return;
    await Navigator.push(
      context,
      MaterialPageRoute<void>(
        builder: (_) => EmailDetailPage(
          service: _service,
          message: mime,
          subject: message.subject,
          cached: message,
        ),
      ),
    );
    if (!mounted) return;
    if (_searchActive) {
      // 已读状态/正文缓存可能变化，回到搜索结果时重跑一次本地搜索。
      await _runSearch(_query);
    } else {
      await _loadCachedFolder(_folder);
    }
  }

  Future<void> _openCompose({EmailDraft? draft}) async {
    await Navigator.push(
      context,
      MaterialPageRoute<void>(
        builder: (_) => EmailComposePage(service: _service, draft: draft),
      ),
    );
    if (!mounted) return;
    if (_folder == EmailFolder.drafts) {
      await _loadDrafts();
    } else {
      await _loadCachedFolder(_folder);
    }
  }

  Future<void> _deleteDraft(EmailDraft draft) async {
    final id = draft.id;
    if (id == null) return;
    await _service.deleteDraft(id);
    if (!mounted) return;
    await _loadDrafts();
  }

  Future<void> _unlink() async {
    final l10n = AppLocalizations.of(context)!;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(l10n.emailUnlink),
        content: Text(l10n.emailUnlinkConfirm),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: Text(l10n.cancel),
          ),
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: Text(l10n.emailUnlink),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    await _service.forgetAccount();
    if (!mounted) return;
    _password.clear();
    setState(() {
      _messages = const [];
      _searchResults = const [];
      _drafts = const [];
      _connected = false;
      _offline = false;
      _unreadInbox = 0;
      _error = null;
      _searchVisible = false;
      _query = '';
    });
  }

  @override
  void dispose() {
    // 共享单例不在这里 disconnect：其他入口（Agent 工具等）可能仍在使用连接。
    if (_ownsService) unawaited(_service.disconnect());
    _address.dispose();
    _password.dispose();
    _imapHost.dispose();
    _imapPort.dispose();
    _smtpHost.dispose();
    _smtpPort.dispose();
    _searchController.dispose();
    _searchFocus.dispose();
    _serverSettingsController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.campusEmail),
        actions: _connected
            ? [
                IconButton(
                  icon: Icon(_searchVisible ? Icons.search_off : Icons.search),
                  tooltip: '搜索邮件',
                  onPressed: _toggleSearch,
                ),
                IconButton(
                  icon: const Icon(Icons.refresh),
                  tooltip: l10n.refresh,
                  onPressed: _refreshing
                      ? null
                      : () => unawaited(_refreshCurrentFolder()),
                ),
                PopupMenuButton<String>(
                  onSelected: (value) {
                    if (value == 'unlink') unawaited(_unlink());
                  },
                  itemBuilder: (_) => [
                    PopupMenuItem(
                      value: 'unlink',
                      child: Text(l10n.emailUnlink),
                    ),
                  ],
                ),
              ]
            : null,
      ),
      floatingActionButton: _connected
          ? FloatingActionButton.extended(
              onPressed: () => unawaited(_openCompose()),
              icon: const Icon(Icons.edit_outlined),
              label: Text(l10n.emailCompose),
            )
          : null,
      body: _busy
          ? const Center(child: CircularProgressIndicator())
          : _connected
          ? _buildMailbox(l10n)
          : _buildSetup(l10n),
    );
  }

  Widget _buildMailbox(AppLocalizations l10n) => LayoutBuilder(
    builder: (context, constraints) {
      final navigation = _buildFolderNavigation(l10n, horizontal: false);
      final list = _buildListArea(l10n);
      if (constraints.maxWidth >= 700) {
        return Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SizedBox(width: 190, child: navigation),
            const VerticalDivider(width: 1),
            Expanded(child: list),
          ],
        );
      }
      return Column(
        children: [
          _buildFolderNavigation(l10n, horizontal: true),
          const Divider(height: 1),
          Expanded(child: list),
        ],
      );
    },
  );

  Widget _buildListArea(AppLocalizations l10n) => Column(
    children: [
      if (_searchVisible) _buildSearchField(),
      if (_offline) _buildOfflineBanner(),
      Expanded(
        child: RefreshIndicator(
          onRefresh: () => _refreshCurrentFolder(),
          child: _buildContent(l10n),
        ),
      ),
    ],
  );

  Widget _buildSearchField() => Padding(
    padding: const EdgeInsets.fromLTRB(12, 8, 12, 4),
    child: TextField(
      controller: _searchController,
      focusNode: _searchFocus,
      textInputAction: TextInputAction.search,
      decoration: InputDecoration(
        isDense: true,
        prefixIcon: const Icon(Icons.search),
        hintText: '搜索主题 / 发件人 / 正文（仅本机缓存）',
        border: const OutlineInputBorder(),
        suffixIcon: IconButton(
          icon: const Icon(Icons.close),
          tooltip: '清除搜索',
          onPressed: _clearSearch,
        ),
      ),
      onChanged: (value) {
        if (value.isEmpty && _query.isNotEmpty) _clearSearch();
      },
      onSubmitted: (value) => unawaited(_runSearch(value)),
    ),
  );

  Widget _buildOfflineBanner() {
    final colors = Theme.of(context).colorScheme;
    return Container(
      width: double.infinity,
      color: colors.errorContainer.withValues(alpha: 0.45),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: Row(
        children: [
          Icon(Icons.cloud_off, size: 18, color: colors.onErrorContainer),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              _error ?? '离线模式：正在显示本机缓存，联网后下拉刷新',
              style: Theme.of(context).textTheme.bodySmall
                  ?.copyWith(color: colors.onErrorContainer),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildContent(AppLocalizations l10n) {
    if (_searchActive) {
      if (_searching) return const Center(child: CircularProgressIndicator());
      if (_searchResults.isEmpty) {
        return _buildEmptyState('未找到匹配的邮件（仅搜索本机已缓存的邮件）');
      }
      return _buildMessageList(_searchResults);
    }
    if (_folder == EmailFolder.drafts) {
      if (_drafts.isEmpty) return _buildEmptyState('没有草稿');
      return _buildDraftList(l10n);
    }
    if (_messages.isEmpty) {
      return _buildEmptyState(
        _folder == EmailFolder.inbox ? l10n.emailInboxEmpty : '该文件夹暂无邮件，下拉可刷新',
      );
    }
    return _buildMessageList(_messages);
  }

  Widget _buildEmptyState(String text) => ListView(
    physics: const AlwaysScrollableScrollPhysics(),
    children: [
      SizedBox(
        height: 320,
        child: Center(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24),
            child: Text(text, textAlign: TextAlign.center),
          ),
        ),
      ),
    ],
  );

  Widget _buildMessageList(List<EmailCachedMessage> messages) =>
      ListView.builder(
        physics: const AlwaysScrollableScrollPhysics(),
        itemCount: messages.length,
        itemBuilder: (context, index) {
          final message = messages[index];
          final date = message.dateTime;
          final subject = message.subject.trim();
          return ListTile(
            leading: Icon(
              message.seen
                  ? Icons.mark_email_read_outlined
                  : Icons.mark_email_unread,
            ),
            title: Text(
              message.displaySender.isEmpty
                  ? AppLocalizations.of(context)!.emailAddress
                  : message.displaySender,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: message.seen
                  ? null
                  : const TextStyle(fontWeight: FontWeight.bold),
            ),
            subtitle: Text(
              subject.isNotEmpty
                  ? subject
                  : AppLocalizations.of(context)!.emailSubject,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            trailing: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (message.hasAttachments)
                  const Padding(
                    padding: EdgeInsets.only(right: 4),
                    child: Icon(Icons.attach_file, size: 16),
                  ),
                if (date != null) Text(DateFormat('M/d').format(date)),
              ],
            ),
            onTap: () => unawaited(_openMessage(message)),
          );
        },
      );

  Widget _buildDraftList(AppLocalizations l10n) => ListView.builder(
    physics: const AlwaysScrollableScrollPhysics(),
    itemCount: _drafts.length,
    itemBuilder: (context, index) {
      final draft = _drafts[index];
      final recipient = draft.recipient.trim();
      final subject = draft.subject.trim();
      return ListTile(
        leading: const Icon(Icons.edit_note),
        title: Text(
          recipient.isNotEmpty ? recipient : '（未填写收件人）',
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
        subtitle: Text(
          subject.isNotEmpty ? subject : '（无主题）',
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
        trailing: IconButton(
          icon: const Icon(Icons.delete_outline),
          tooltip: l10n.delete,
          onPressed: () => unawaited(_deleteDraft(draft)),
        ),
        onTap: () => unawaited(_openCompose(draft: draft)),
      );
    },
  );

  Widget _buildFolderNavigation(
    AppLocalizations l10n, {
    required bool horizontal,
  }) {
    final folders = [
      (EmailFolder.inbox, Icons.inbox_outlined, l10n.emailInboxFolder),
      (EmailFolder.junk, Icons.report_outlined, l10n.emailJunkFolder),
      (EmailFolder.drafts, Icons.drafts_outlined, l10n.emailDraftsFolder),
      (EmailFolder.sent, Icons.send_outlined, l10n.emailSentFolder),
      (EmailFolder.trash, Icons.delete_outline, l10n.emailTrashFolder),
    ];
    final children = folders.map((entry) {
      final selected = entry.$1 == _folder && !_searchActive;
      final showUnread = entry.$1 == EmailFolder.inbox && _unreadInbox > 0;
      return Padding(
        padding: horizontal
            ? const EdgeInsets.symmetric(horizontal: 4)
            : const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
        child: SizedBox(
          width: horizontal ? 140 : double.infinity,
          child: ListTile(
            dense: true,
            selected: selected,
            selectedTileColor: Theme.of(context).colorScheme.secondaryContainer
                .withValues(alpha: 0.65),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
            ),
            leading: showUnread
                ? Badge.count(count: _unreadInbox, child: Icon(entry.$2))
                : Icon(entry.$2),
            title: Text(entry.$3),
            onTap: selected ? null : () => unawaited(_selectFolder(entry.$1)),
          ),
        ),
      );
    }).toList();
    if (horizontal) {
      return SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Row(children: children),
      );
    }
    return ListView(
      padding: const EdgeInsets.symmetric(vertical: 12),
      children: children,
    );
  }

  Widget _buildSetup(AppLocalizations l10n) => Form(
    key: _formKey,
    child: ListView(
      padding: const EdgeInsets.all(20),
      children: [
        Text(
          l10n.emailSetupTitle,
          style: Theme.of(context).textTheme.headlineSmall,
        ),
        const SizedBox(height: 8),
        Text(l10n.emailSetupHint),
        const SizedBox(height: 8),
        Text(l10n.emailVerificationHint),
        Align(
          alignment: Alignment.centerLeft,
          child: TextButton.icon(
            onPressed: _openWebmail,
            icon: const Icon(Icons.open_in_new),
            label: Text(l10n.emailOpenWebmail),
          ),
        ),
        const SizedBox(height: 24),
        if (_error != null) ...[
          Text(
            _error!,
            style: TextStyle(color: Theme.of(context).colorScheme.error),
          ),
          const SizedBox(height: 16),
        ],
        TextFormField(
          controller: _address,
          keyboardType: TextInputType.text,
          autofillHints: const [AutofillHints.username],
          decoration: InputDecoration(
            labelText: l10n.emailAddress,
            suffixText: '@${EmailAccount.studentDomain}',
          ),
          validator: (value) =>
              RegExp(r'^[^@\s]+$').hasMatch(value?.trim() ?? '')
              ? null
              : l10n.emailInvalidAddress,
        ),
        const SizedBox(height: 12),
        TextFormField(
          controller: _password,
          obscureText: _obscurePassword,
          autofillHints: const [AutofillHints.password],
          decoration: InputDecoration(
            labelText: l10n.emailPassword,
            suffixIcon: IconButton(
              onPressed: () =>
                  setState(() => _obscurePassword = !_obscurePassword),
              icon: Icon(
                _obscurePassword ? Icons.visibility : Icons.visibility_off,
              ),
            ),
          ),
          validator: (value) =>
              value == null || value.isEmpty ? l10n.emailRequired : null,
        ),
        const SizedBox(height: 12),
        ExpansionTile(
          controller: _serverSettingsController,
          title: Text(l10n.emailAdvancedSettings),
          tilePadding: EdgeInsets.zero,
          maintainState: true,
          children: [
            TextFormField(
              controller: _imapHost,
              decoration: InputDecoration(labelText: l10n.emailImapHost),
              validator: (value) => value == null || value.trim().isEmpty
                  ? l10n.emailRequired
                  : null,
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _imapPort,
              keyboardType: TextInputType.number,
              decoration: InputDecoration(labelText: l10n.emailImapPort),
              validator: (value) =>
                  _validPort(value) ? null : l10n.emailInvalidPort,
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _smtpHost,
              decoration: InputDecoration(labelText: l10n.emailSmtpHost),
              validator: (value) => value == null || value.trim().isEmpty
                  ? l10n.emailRequired
                  : null,
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _smtpPort,
              keyboardType: TextInputType.number,
              decoration: InputDecoration(labelText: l10n.emailSmtpPort),
              validator: (value) =>
                  _validPort(value) ? null : l10n.emailInvalidPort,
            ),
          ],
        ),
        const SizedBox(height: 24),
        FilledButton(onPressed: _submit, child: Text(l10n.emailConnect)),
      ],
    ),
  );

  bool _validPort(String? value) {
    final port = int.tryParse(value?.trim() ?? '');
    return port != null && port >= 1 && port <= 65535;
  }
}
