import 'package:flutter/material.dart';
import 'package:bugaoshan/injection/injector.dart';
import 'package:bugaoshan/l10n/app_localizations.dart';
import 'package:bugaoshan/pages/campus/passpoint/passpoint_page.dart';
import 'package:bugaoshan/pages/campus_page/list_card.dart';
import 'package:bugaoshan/providers/app_config_provider.dart';
import 'package:bugaoshan/providers/network_device_provider.dart';
import 'package:bugaoshan/providers/scu_auth_provider.dart';
import 'package:bugaoshan/providers/user_info_provider.dart';
import 'package:bugaoshan/theme_shape.dart';
import 'package:bugaoshan/widgets/common/info_row.dart';
import 'package:bugaoshan/widgets/common/loading_widgets.dart';
import 'package:bugaoshan/widgets/common/login_required_widget.dart';
import 'package:bugaoshan/widgets/common/on_demand_scu_session.dart';
import 'package:bugaoshan/widgets/common/retryable_error_widget.dart';
import 'package:bugaoshan/widgets/common/styled_card.dart';
import 'package:bugaoshan/widgets/route/router_utils.dart';
import 'package:bugaoshan/utils/system_insets.dart';

class NetworkDevicePage extends StatefulWidget {
  const NetworkDevicePage({super.key});

  @override
  State<NetworkDevicePage> createState() => _NetworkDevicePageState();
}

class _NetworkDevicePageState extends State<NetworkDevicePage>
    with OnDemandScuSession<NetworkDevicePage> {
  bool _privacyHidden = true;

  @override
  Future<void> ensureOnDemandSession() async {
    await Future.wait<void>([
      getIt<NetworkDeviceProvider>().ensureSession(),
      getIt<UserInfoProvider>().ensureLoaded(),
    ]);
  }

  @override
  Widget build(BuildContext context) {
    final auth = getIt<ScuAuthProvider>();
    final userInfo = getIt<UserInfoProvider>();
    final devices = getIt<NetworkDeviceProvider>();
    final appConfig = getIt<AppConfigProvider>();
    final l10n = AppLocalizations.of(context)!;

    return ListenableBuilder(
      listenable: Listenable.merge([auth, userInfo, devices]),
      builder: (context, _) => Scaffold(
        appBar: AppBar(
          title: Text(l10n.networkDeviceQuery),
          actions: [
            IconButton(
              icon: const Icon(Icons.refresh),
              onPressed: devices.isOfflining ? null : devices.refresh,
              tooltip: l10n.refresh,
            ),
          ],
        ),
        body: _buildBody(l10n, auth, userInfo, devices, appConfig),
      ),
    );
  }

  Widget _buildBody(
    AppLocalizations l10n,
    ScuAuthProvider auth,
    UserInfoProvider userInfo,
    NetworkDeviceProvider devices,
    AppConfigProvider appConfig,
  ) {
    // 无感认证走独立的 NewServiceAuth，与 wfw 登录/在线设备查询互不影响。
    // 因此这个入口始终置顶渲染，wfw 认证挂起、设备列表加载或失败时仍可进入。
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
          child: _buildPasspointEntry(l10n),
        ),
        Expanded(
          child: _buildNetworkDeviceContent(
            l10n,
            auth,
            userInfo,
            devices,
            appConfig,
          ),
        ),
      ],
    );
  }

  Widget _buildNetworkDeviceContent(
    AppLocalizations l10n,
    ScuAuthProvider auth,
    UserInfoProvider userInfo,
    NetworkDeviceProvider devices,
    AppConfigProvider appConfig,
  ) {
    if (!auth.isLoggedIn) {
      return auth.isAutoLoggingIn
          ? const AutoLoginLoadingWidget()
          : const LoginRequiredWidget();
    }

    final hasDevices = devices.devices.isNotEmpty;
    if (devices.state == NetworkDeviceLoadState.idle ||
        (devices.state == NetworkDeviceLoadState.loading && !hasDevices)) {
      return const Center(child: CircularProgressIndicator());
    }
    if (devices.state == NetworkDeviceLoadState.error && !hasDevices) {
      return RetryableErrorWidget(
        errorType: devices.error ?? LoadErrorType.networkError,
        onRetry: devices.refresh,
      );
    }

    return RefreshIndicator(
      onRefresh: devices.refresh,
      child: ListView(
        padding: withSystemBottomInset(context, EdgeInsets.all(16)),
        children: [
          // 已有列表但刷新失败时，保留旧数据并给出可见的错误提示。
          if (devices.state == NetworkDeviceLoadState.error &&
              devices.error != null) ...[
            _buildRefreshErrorBanner(l10n, devices.error!, devices.refresh),
            const SizedBox(height: 16),
          ],
          _buildUserInfoCard(l10n, userInfo.profile),
          const SizedBox(height: 16),
          _buildDeviceListCard(l10n, devices, appConfig),
        ],
      ),
    );
  }

  /// 无感认证入口：作为校园网的子功能，不再单独占用校园页 / dock 入口。
  Widget _buildPasspointEntry(AppLocalizations l10n) {
    return CampusListCard(
      icon: Icons.wifi_password_outlined,
      title: l10n.passpointTitle,
      desc: l10n.passpointDesc,
      trailing: Icon(
        Icons.chevron_right,
        color: Theme.of(context).colorScheme.onSurfaceVariant,
      ),
      onTap: () => popupOrNavigate(context, const PasspointPage()),
    );
  }

  Widget _buildRefreshErrorBanner(
    AppLocalizations l10n,
    LoadErrorType error,
    Future<void> Function() onRetry,
  ) {
    final scheme = Theme.of(context).colorScheme;
    final message = refreshFailureMessage(
      error,
      l10n,
      fallback: l10n.loadFailed,
    );
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 4, 4, 4),
      decoration: BoxDecoration(
        color: scheme.errorContainer,
        borderRadius: BorderRadius.circular(AppShapes.small),
      ),
      child: Row(
        children: [
          Icon(Icons.error_outline, size: 18, color: scheme.onErrorContainer),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              message,
              style: Theme.of(context).textTheme.bodySmall
                  ?.copyWith(color: scheme.onErrorContainer),
            ),
          ),
          TextButton(onPressed: onRetry, child: Text(l10n.retry)),
        ],
      ),
    );
  }

  String _maskText(String text, {int visibleStart = 1, int visibleEnd = 0}) {
    if (text.length <= visibleStart + visibleEnd) return '*' * text.length;
    final start = text.substring(0, visibleStart);
    final end = visibleEnd > 0 ? text.substring(text.length - visibleEnd) : '';
    final masked = '*' * (text.length - visibleStart - visibleEnd);
    return '$start$masked$end';
  }

  /// 隐私字段行：显隐由卡片内的唯一开关（姓名行行尾）统一控制，
  /// 行内只负责按 `_privacyHidden` 渲染掩码文本。
  Widget _buildPrivacyRow(
    String label,
    String value, {
    int visibleStart = 1,
    int visibleEnd = 0,
    bool showToggle = false,
  }) {
    return _infoRow(
      label,
      _privacyHidden
          ? _maskText(value, visibleStart: visibleStart, visibleEnd: visibleEnd)
          : value,
      trailing: showToggle ? _buildPrivacyToggle() : null,
    );
  }

  /// 全卡片唯一的隐私信息开关，放在姓名行行尾。
  ///
  /// 命中的是整卡所有隐私字段，所以不再在学号/邮箱/手机号行重复出现——
  /// 多个入口共用一个状态会让用户以为是四个独立控制。
  Widget _buildPrivacyToggle() {
    final l10n = AppLocalizations.of(context)!;
    return IconButton(
      icon: Icon(
        _privacyHidden
            ? Icons.visibility_off_outlined
            : Icons.visibility_outlined,
      ),
      iconSize: 18,
      padding: EdgeInsets.zero,
      visualDensity: VisualDensity.compact,
      constraints: const BoxConstraints(minWidth: 24, minHeight: 24),
      color: Theme.of(context).colorScheme.onSurfaceVariant,
      tooltip: _privacyHidden ? l10n.showPrivacyInfo : l10n.hidePrivacyInfo,
      onPressed: () => setState(() => _privacyHidden = !_privacyHidden),
    );
  }

  Widget _buildUserInfoCard(AppLocalizations l10n, Map<String, dynamic>? user) {
    final role = user?['role'] as Map<String, dynamic>?;
    final departs = user?['departs'] as Map<String, dynamic>?;

    return CardWithTitle(
      title: l10n.networkDeviceUserInfo,
      icon: const Icon(Icons.person_outline),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _buildPrivacyRow(
              l10n.nameLabel,
              _valueOf(user?['realname']),
              showToggle: true,
            ),
            _infoRow(l10n.sexLabel, _valueOf(user?['sex'])),
            _buildPrivacyRow(
              l10n.studentIdLabel,
              _valueOf(role?['number']),
              visibleStart: 2,
              visibleEnd: 2,
            ),
            _infoRow(l10n.identityLabel, _valueOf(role?['identity'])),
            _buildPrivacyRow(l10n.emailLabel, _valueOf(user?['email'])),
            _buildPrivacyRow(
              l10n.phoneLabel,
              _valueOf(user?['mobile']),
              visibleStart: 3,
              visibleEnd: 2,
            ),
            _infoRow(
              l10n.collegeLabel,
              departs == null ? '-' : departs.values.join(', '),
            ),
          ],
        ),
      ),
    );
  }

  String _valueOf(Object? value) => value?.toString() ?? '-';

  Widget _infoRow(String label, String value, {Widget? trailing}) {
    return InfoRow(label: label, value: value, trailing: trailing);
  }

  Widget _buildDeviceListCard(
    AppLocalizations l10n,
    NetworkDeviceProvider provider,
    AppConfigProvider appConfig,
  ) {
    final duration = appConfig.cardSizeAnimationDuration.value;
    // 下线设备后会重新拉取列表，用设备签名作为 key 触发淡入淡出，
    // 让列表替换不是瞬间跳变。
    final deviceSignature = provider.devices
        .map((device) => '${device['device_id']}:${device['ip']}')
        .join(',');

    return AnimatedSize(
      duration: duration,
      curve: appCurve,
      alignment: Alignment.topCenter,
      child: CardWithTitle(
        title: l10n.networkDeviceOnlineDevices,
        icon: const Icon(Icons.devices_outlined),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: AnimatedSwitcher(
            duration: duration,
            switchInCurve: appCurve,
            switchOutCurve: appCurve,
            // 默认居中 Stack 在行数变化时会让新旧内容上下错位，
            // 这里统一顶部对齐后交叉淡入淡出。
            // 退场内容仍在树中，需屏蔽点击，避免淡出期间误触上一版的行。
            layoutBuilder: (currentChild, previousChildren) => Stack(
              alignment: Alignment.topLeft,
              children: [
                ...previousChildren.map((child) => IgnorePointer(child: child)),
                ?currentChild,
              ],
            ),
            child: provider.devices.isEmpty
                ? _buildEmptyDevices(l10n)
                : Column(
                    key: ValueKey(deviceSignature),
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      ...provider.devices.map(
                        (device) =>
                            _buildDeviceItem(device, l10n, provider, duration),
                      ),
                    ],
                  ),
          ),
        ),
      ),
    );
  }

  Widget _buildEmptyDevices(AppLocalizations l10n) {
    return Center(
      key: const ValueKey('empty_devices'),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Text(
          l10n.noData,
          style: Theme.of(context).textTheme.bodyMedium
              ?.copyWith(color: Theme.of(context).colorScheme.onSurfaceVariant),
        ),
      ),
    );
  }

  Widget _buildDeviceItem(
    Map<String, dynamic> device,
    AppLocalizations l10n,
    NetworkDeviceProvider provider,
    Duration duration,
  ) {
    final deviceId = device['device_id']?.toString();
    final isThisDevice =
        provider.isOfflining && provider.offliningDeviceId == deviceId;
    final scheme = Theme.of(context).colorScheme;
    return AnimatedContainer(
      duration: duration,
      curve: appCurve,
      padding: const EdgeInsets.symmetric(vertical: 8),
      decoration: BoxDecoration(
        // 下线请求期间高亮该行，完成/失败后颜色平滑淡出。
        color: isThisDevice
            ? scheme.errorContainer.withValues(alpha: 0.3)
            : Colors.transparent,
        borderRadius: BorderRadius.circular(AppShapes.small),
        border: Border(
          bottom: BorderSide(color: Theme.of(context).dividerColor),
        ),
      ),
      child: Row(
        children: [
          const Icon(Icons.router_outlined, size: 20),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${l10n.networkDeviceDeviceId}: ${_valueOf(deviceId)}',
                  style: Theme.of(context).textTheme.bodyMedium
                      ?.copyWith(fontFamily: 'monospace'),
                ),
                const SizedBox(height: 2),
                Text(
                  '${l10n.networkDeviceIp}: ${_valueOf(device['ip'])}',
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
          IconButton(
            icon: isThisDevice
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.power_settings_new_outlined),
            onPressed: provider.isOfflining
                ? null
                : () => _confirmForceOffline(device, l10n, provider),
            tooltip: l10n.networkDeviceForceOffline,
          ),
        ],
      ),
    );
  }

  Future<void> _confirmForceOffline(
    Map<String, dynamic> device,
    AppLocalizations l10n,
    NetworkDeviceProvider provider,
  ) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(l10n.networkDeviceForceOffline),
        content: Text(
          '${l10n.networkDeviceConfirmOffline}\n'
          'ID: ${_valueOf(device['device_id'])}\n'
          'IP: ${_valueOf(device['ip'])}',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: Text(l10n.cancel),
          ),
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: Text(l10n.confirm),
          ),
        ],
      ),
    );
    if (confirm != true || !mounted) return;

    final success = await provider.forceOffline(device);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          success
              ? l10n.networkDeviceOperationSuccess
              : l10n.networkOfflineFailed,
        ),
        backgroundColor: success
            ? Theme.of(context).colorScheme.primary
            : Theme.of(context).colorScheme.error,
      ),
    );
  }
}
