import 'dart:async';

import 'package:bugaoshan/injection/injector.dart';
import 'package:bugaoshan/providers/scu_auth_provider.dart';
import 'package:bugaoshan/widgets/route/popup_context.dart';
import 'package:flutter/widgets.dart';

/// 每次登录后，页面首次位于前台时加载会话。被其他路由覆盖时等返回再加载。
mixin OnDemandScuSession<T extends StatefulWidget> on State<T> {
  late final _scuAuth = getIt<ScuAuthProvider>();
  bool _isCurrent = false;
  bool _requestedForLogin = false;
  bool _loadScheduled = false;

  Future<void> ensureOnDemandSession();

  @override
  void initState() {
    super.initState();
    _scuAuth.addListener(_maybeLoadSession);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // 宽屏下功能页在弹窗的嵌套导航器中，登录页则由根导航器打开。
    _isCurrent =
        ModalRoute.isCurrentOf(context) != false &&
        PopupContext.of(context)?.isCurrent != false;
    _maybeLoadSession();
  }

  @override
  void dispose() {
    _scuAuth.removeListener(_maybeLoadSession);
    super.dispose();
  }

  void _maybeLoadSession() {
    if (!_scuAuth.isLoggedIn) {
      _requestedForLogin = false;
      return;
    }
    if (!_isCurrent || _requestedForLogin || _loadScheduled) return;
    _loadScheduled = true;
    // 等本帧的认证边界重建完成，避免在 build 中通知共享 Provider 的监听者。
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _loadScheduled = false;
      if (!mounted || !_isCurrent || !_scuAuth.isLoggedIn) return;
      _requestedForLogin = true;
      unawaited(ensureOnDemandSession());
    });
  }
}
