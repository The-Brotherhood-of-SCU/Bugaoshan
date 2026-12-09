import 'package:flutter/material.dart';

import 'package:bugaoshan/injection/injector.dart';
import 'package:bugaoshan/scu_backend/core/auth_coordinator.dart';
import 'package:bugaoshan/scu_backend/core/scu_auth.dart';
import 'package:bugaoshan/widgets/dialog/dialog.dart';

/// 开发者页面：手动把登录态推到「过期」，方便观察提示与补登行为。
///
/// 两个入口对应两条**不同**的真实链路，混用会得出错误结论：
///
/// | 入口 | 本地状态 | 服务端 | 下次请求的结果 |
/// |---|---|---|---|
/// | 伪造失效凭证 | ready / 未过期 | 拒绝旧 token | 401 → 静默补登（含验证码 OCR） |
/// | 仅本地 TTL 到期 | ready / 已过期 | 仍接受旧 token | 只重建 session，不登录 |
///
/// 两者都会顺带清空子系统会话，否则功能页会直接复用现有 ticket，
/// 根本不触发根会话检查。
class AuthExpiryTile extends StatelessWidget {
  const AuthExpiryTile({super.key});

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        ListTile(
          leading: const Icon(Icons.no_encryption_gmailerrorred),
          title: const Text('模拟登录过期'),
          subtitle: const Text('伪造失效凭证并清空子系统会话，进入功能时触发静默补登'),
          trailing: const Icon(Icons.chevron_right),
          onTap: () => _fakeExpired(context),
        ),
        ListTile(
          leading: const Icon(Icons.timer_off_outlined),
          title: const Text('模拟本地 TTL 到期'),
          subtitle: const Text('只前移登录时间戳，服务端仍认旧凭证；用于对照「到期 ≠ 登录」'),
          trailing: const Icon(Icons.chevron_right),
          onTap: () => _expireLocalTtl(context),
        ),
      ],
    );
  }

  Future<void> _fakeExpired(BuildContext context) async {
    final confirmed = await showYesNoDialog(
      title: '模拟登录过期',
      content:
          '将把当前访问令牌换成无效值，并清空全部子系统会话。\n\n'
          '本地仍视为已登录；下一次进入需要登录态的功能时，服务端会拒绝该凭证，'
          'App 随之尝试静默补登（读取已保存的密码 + 识别验证码）。\n\n'
          '若自动登录已关闭或未保存密码，这次进入会退回未登录状态，需要手动登录。',
    );
    if (confirmed != true) return;

    final auth = getIt<ScuAuth>();
    final coordinator = getIt<AuthCoordinator>();
    final faked = auth.debugFakeExpiredToken();
    coordinator.invalidateAll();

    if (!context.mounted) return;
    _show(
      context,
      faked ? '已伪造失效凭证。进入任一需要登录态的功能即可观察补登过程。' : '当前未登录，无需伪造。请先完成一次登录。',
    );
  }

  Future<void> _expireLocalTtl(BuildContext context) async {
    final confirmed = await showYesNoDialog(
      title: '模拟本地 TTL 到期',
      content:
          '将把登录时间戳整体前移 2 小时（超过 1 小时的会话时长），'
          '并清空全部子系统会话。\n\n'
          '访问令牌本身不变，因此服务端仍可能接受它——此时进入功能只会重建 '
          'session，不会产生登录。这正是「本地到期 ≠ 必须登录」的对照现象。',
    );
    if (confirmed != true) return;

    final auth = getIt<ScuAuth>();
    final coordinator = getIt<AuthCoordinator>();
    await auth.debugExpireLocalTtl();
    coordinator.invalidateAll();

    if (!context.mounted) return;
    _show(context, '本地 TTL 已置为过期。进入任一需要登录态的功能，观察是否只重建会话而不登录。');
  }

  void _show(BuildContext context, String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message), duration: const Duration(seconds: 6)),
    );
  }
}
