import 'package:bugaoshan/widgets/route/router_utils.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('宽屏弹层折叠为全屏页并保留二级页面，展开后恢复弹层', (tester) async {
    tester.view.devicePixelRatio = 1.0;
    tester.view.physicalSize = const Size(1000, 1400);
    // 模拟带状态栏 / 导航栏安全区的真机；折叠后的全屏页应覆盖整个屏幕，
    // 不能被 DialogRoute 的 SafeArea 缩在安全区内留下可点穿关闭的遮罩边。
    tester.view.padding = const FakeViewPadding(top: 80, bottom: 60);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPadding);

    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) {
            return Scaffold(
              body: Center(
                child: ElevatedButton(
                  key: const ValueKey('open-settings'),
                  onPressed: () =>
                      popupOrNavigate(context, const _SettingsPage()),
                  child: const Text('打开设置'),
                ),
              ),
            );
          },
        ),
      ),
    );

    await tester.tap(find.byKey(const ValueKey('open-settings')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('settings-page')), findsOneWidget);
    expect(
      tester.getSize(find.byKey(const ValueKey('settings-page'))).width,
      closeTo(1000 * 2 / 3, 0.1),
    );

    await tester.tap(find.byKey(const ValueKey('open-sub-page')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('sub-page')), findsOneWidget);
    expect(
      tester.getSize(find.byKey(const ValueKey('sub-page'))).width,
      closeTo(1000 * 2 / 3, 0.1),
    );

    await tester.tap(find.byKey(const ValueKey('increment-sub-page')));
    await tester.pump();
    expect(find.text('计数：1'), findsOneWidget);

    // 折叠到直板屏尺寸：弹层应热切换为全屏页，并仍停留在二级页。
    tester.view.physicalSize = const Size(500, 1400);
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('sub-page')), findsOneWidget);
    expect(find.text('计数：1'), findsOneWidget);
    expect(
      tester.getTopLeft(find.byKey(const ValueKey('sub-page'))),
      Offset.zero,
    );
    expect(
      tester.getSize(find.byKey(const ValueKey('sub-page'))).width,
      closeTo(500, 0.1),
    );
    expect(
      tester.getSize(find.byKey(const ValueKey('sub-page'))).height,
      closeTo(1400, 0.1),
    );

    // 再展开：恢复悬浮弹层，二级页状态保持。
    tester.view.physicalSize = const Size(1000, 1400);
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('sub-page')), findsOneWidget);
    expect(find.text('计数：1'), findsOneWidget);
    expect(
      tester.getSize(find.byKey(const ValueKey('sub-page'))).width,
      closeTo(1000 * 2 / 3, 0.1),
    );
  });
}

class _SettingsPage extends StatelessWidget {
  const _SettingsPage();

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      key: const ValueKey('settings-page'),
      appBar: AppBar(title: const Text('设置')),
      body: Center(
        child: ElevatedButton(
          key: const ValueKey('open-sub-page'),
          onPressed: () => popupOrNavigate(context, const _SubPage()),
          child: const Text('二级菜单'),
        ),
      ),
    );
  }
}

class _SubPage extends StatefulWidget {
  const _SubPage();

  @override
  State<_SubPage> createState() => _SubPageState();
}

class _SubPageState extends State<_SubPage> {
  int _count = 0;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      key: const ValueKey('sub-page'),
      appBar: AppBar(title: const Text('二级页')),
      body: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text('计数：$_count'),
            ElevatedButton(
              key: const ValueKey('increment-sub-page'),
              onPressed: () => setState(() => _count++),
              child: const Text('增加'),
            ),
          ],
        ),
      ),
    );
  }
}
