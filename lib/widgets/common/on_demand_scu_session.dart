import 'dart:async';

import 'package:bugaoshan/injection/injector.dart';
import 'package:bugaoshan/providers/scu_auth_provider.dart';
import 'package:flutter/widgets.dart';

/// 只为已打开的页面加载会话：进入时已登录，或停留期间登录成功。
mixin OnDemandScuSession<T extends StatefulWidget> on State<T> {
  late final _scuAuth = getIt<ScuAuthProvider>();
  late bool _wasLoggedIn;
  bool _loadScheduled = false;

  Future<void> ensureOnDemandSession();

  @override
  void initState() {
    super.initState();
    _wasLoggedIn = _scuAuth.isLoggedIn;
    _scuAuth.addListener(_onScuLoginChanged);
    if (_wasLoggedIn) _scheduleSessionLoad();
  }

  @override
  void dispose() {
    _scuAuth.removeListener(_onScuLoginChanged);
    super.dispose();
  }

  void _onScuLoginChanged() {
    final loggedIn = _scuAuth.isLoggedIn;
    final becameLoggedIn = loggedIn && !_wasLoggedIn;
    _wasLoggedIn = loggedIn;
    if (becameLoggedIn) _scheduleSessionLoad();
  }

  void _scheduleSessionLoad() {
    if (_loadScheduled) return;
    _loadScheduled = true;
    // 等本帧的认证边界重建完成，避免在 build 中通知共享 Provider 的监听者。
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _loadScheduled = false;
      if (!mounted || !_scuAuth.isLoggedIn) return;
      unawaited(ensureOnDemandSession());
    });
  }
}
