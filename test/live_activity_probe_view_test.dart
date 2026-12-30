import 'package:bugaoshan/l10n/app_localizations.dart';
import 'package:bugaoshan/pages/dev/live_activity_probe_view.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

/// [LiveActivityProbeView] 的启动参数与异常文案映射测试。
///
/// 探针跳过「当前必须有课」这一业务前提，直接验证原生投递与系统渲染。
/// 对应地，测试只覆盖两点：下发给原生通道的参数是否正确，以及平台异常是否被
/// 转换为可操作的提示文案，而非透出 PlatformException 原文。
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const channelName = 'bugaoshan/live_activity';
  late List<MethodCall> log;

  /// 安装通道桩。[isSupported] 决定 `isSupported` 的返回值，
  /// [startError] 非空时 `start` 抛出该平台异常，[flavor] 决定 Android 平台文案。
  void installChannel({
    bool isSupported = true,
    PlatformException? startError,
    String? flavor,
  }) {
    log = <MethodCall>[];
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(const MethodChannel(channelName), (
          MethodCall call,
        ) async {
          log.add(call);
          switch (call.method) {
            case 'isSupported':
              return isSupported;
            case 'platformFlavor':
              return flavor;
            case 'start':
              if (startError != null) throw startError;
              return 'probe-activity-id';
            case 'end':
              return null;
            default:
              return null;
          }
        });
  }

  /// 以 iOS 平台标识运行 [body]。
  ///
  /// 覆盖值必须在测试体内部复位：`testWidgets` 在测试体结束后、tearDown 之前
  /// 校验 foundation 调试变量，留到 tearDown 复位会直接判失败。
  Future<void> asIos(Future<void> Function() body) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
    try {
      await body();
    } finally {
      debugDefaultTargetPlatformOverride = null;
    }
  }

  /// 以 Android 平台标识运行 [body]，可选模拟原生返回的平台标识。
  Future<void> asAndroid(Future<void> Function() body, {String? flavor}) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    try {
      await body();
    } finally {
      debugDefaultTargetPlatformOverride = null;
    }
  }

  Future<void> pumpView(WidgetTester tester) async {
    // 自定义字段增加了页面高度，放大测试视口避免底部按钮被挤出可点击区域。
    tester.view.physicalSize = const Size(800, 1400);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      MaterialApp(
        // 固定中文断言文案：默认 locale 会随宿主环境变化，断言不能依赖它。
        locale: const Locale('zh'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        // 探针视图本身不含 Scaffold，这里补一个宿主 Scaffold 供 SnackBar 使用。
        home: const Scaffold(body: LiveActivityProbeView()),
      ),
    );
    await tester.pumpAndSettle();
  }

  /// 取与断言相关的通道调用序列。
  ///
  /// `isSupported` 会在启动/结束后各刷新一次（用于同步状态行），`platformFlavor`
  /// 只在 Android 上初始化时查询一次，二者都与启动/结束调用顺序无关，从序列中
  /// 剔除以免断言被这些平台探测噪声干扰。
  List<String> relevantCalls() => log
      .map((c) => c.method)
      .where((m) => m != 'isSupported' && m != 'platformFlavor')
      .toList();

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(const MethodChannel(channelName), null);
  });

  testWidgets('点「立即触发示例」会先结束既有会话再启动示例', (tester) async {
    installChannel();

    await asIos(() async {
      await pumpView(tester);
      await tester.tap(find.text('立即触发示例'));
      await tester.pumpAndSettle();
    });

    // 顺序约束：原生 update 是增量合并语义，不先结束会让新会话继承上一次的课程内容。
    expect(relevantCalls(), ['end', 'start']);

    // 不能取 log.last：启动后的状态行刷新会再补一次 isSupported。
    final startArgs =
        log.firstWhere((c) => c.method == 'start').arguments
            as Map<Object?, Object?>;
    expect(startArgs['courseName'], '示例课程');
    expect(startArgs['location'], '综C407');
    expect(startArgs['nextCourseName'], '线性代数');
    expect(startArgs['startAtMillis'], isA<int>());
    expect(startArgs['endAtMillis'], isA<int>());

    // 默认示例会话时长为 30 分钟，倒计时有可预期的终点。
    final span =
        (startArgs['endAtMillis']! as int) -
        (startArgs['startAtMillis']! as int);
    expect(span, const Duration(minutes: 30).inMilliseconds);
  });

  testWidgets('可以自定义课程名、课程地点与下一节课程名', (tester) async {
    installChannel();

    await asIos(() async {
      await pumpView(tester);
      await tester.enterText(
        find.byKey(LiveActivityProbeView.courseNameFieldKey),
        '高等数学（Ⅰ）',
      );
      await tester.enterText(
        find.byKey(LiveActivityProbeView.locationFieldKey),
        '一教A101',
      );
      await tester.enterText(
        find.byKey(LiveActivityProbeView.nextCourseNameFieldKey),
        '大学物理',
      );
      await tester.pump();
      await tester.tap(find.text('立即触发示例'));
      await tester.pumpAndSettle();
    });

    expect(relevantCalls(), ['end', 'start']);
    final startArgs =
        log.firstWhere((c) => c.method == 'start').arguments
            as Map<Object?, Object?>;
    expect(startArgs['courseName'], '高等数学（Ⅰ）');
    expect(startArgs['location'], '一教A101');
    expect(startArgs['nextCourseName'], '大学物理');
  });

  testWidgets('下一节课程名留空时不传递该字段', (tester) async {
    installChannel();

    await asIos(() async {
      await pumpView(tester);
      await tester.enterText(
        find.byKey(LiveActivityProbeView.nextCourseNameFieldKey),
        '',
      );
      await tester.pump();
      await tester.tap(find.text('立即触发示例'));
      await tester.pumpAndSettle();
    });

    final startArgs =
        log.firstWhere((c) => c.method == 'start').arguments
            as Map<Object?, Object?>;
    expect(startArgs['nextCourseName'], isNull);
    expect(startArgs.containsKey('nextCourseName'), isFalse);
  });

  testWidgets('课程名为空时禁用启动按钮并提示', (tester) async {
    installChannel();

    await asIos(() async {
      await pumpView(tester);
      await tester.enterText(
        find.byKey(LiveActivityProbeView.courseNameFieldKey),
        '',
      );
      await tester.pumpAndSettle();

      expect(find.text('请输入课程名。'), findsOneWidget);
      final button = tester.widget<FilledButton>(find.byType(FilledButton));
      expect(button.onPressed, isNull);
      expect(relevantCalls(), isEmpty);
    });
  });

  testWidgets('可以自定义示例时长，超过 1 小时也能启动', (tester) async {
    installChannel();

    await asIos(() async {
      await pumpView(tester);
      await tester.enterText(
        find.byKey(LiveActivityProbeView.durationFieldKey),
        '90',
      );
      await tester.pump();
      await tester.tap(find.text('立即触发示例'));
      await tester.pumpAndSettle();
    });

    expect(relevantCalls(), ['end', 'start']);
    final startArgs =
        log.firstWhere((c) => c.method == 'start').arguments
            as Map<Object?, Object?>;
    final span =
        (startArgs['endAtMillis']! as int) -
        (startArgs['startAtMillis']! as int);
    expect(span, const Duration(minutes: 90).inMilliseconds);
  });

  testWidgets('时长输入无效或超过上限时禁用启动按钮', (tester) async {
    installChannel();

    await asIos(() async {
      await pumpView(tester);
      await tester.enterText(
        find.byKey(LiveActivityProbeView.durationFieldKey),
        '',
      );
      await tester.pumpAndSettle();

      expect(find.text('请输入 1 到 600 之间的整数分钟。'), findsOneWidget);
      expect(find.textContaining('分钟后下课'), findsNothing);
      var button = tester.widget<FilledButton>(find.byType(FilledButton));
      expect(button.onPressed, isNull);

      await tester.enterText(
        find.byKey(LiveActivityProbeView.durationFieldKey),
        '601',
      );
      await tester.pumpAndSettle();

      expect(find.text('请输入 1 到 600 之间的整数分钟。'), findsOneWidget);
      expect(find.textContaining('分钟后下课'), findsNothing);
      button = tester.widget<FilledButton>(find.byType(FilledButton));
      expect(button.onPressed, isNull);
    });
  });

  testWidgets('「立即结束」会调用 end 通道', (tester) async {
    installChannel();

    await asIos(() async {
      await pumpView(tester);
      await tester.tap(find.text('立即结束'));
      await tester.pumpAndSettle();
    });

    expect(relevantCalls(), ['end']);
  });

  testWidgets('非前台时把 NOT_IN_FOREGROUND 翻译成可操作提示', (tester) async {
    installChannel(startError: PlatformException(code: 'NOT_IN_FOREGROUND'));

    await asIos(() async {
      await pumpView(tester);
      await tester.tap(find.text('立即触发示例'));
      await tester.pumpAndSettle();
    });

    expect(find.text('实时活动只能在应用处于前台时启动。'), findsOneWidget);
  });

  testWidgets('权限被关时提示去系统设置，而不是抛 PlatformException 原文', (tester) async {
    installChannel(startError: PlatformException(code: 'NOT_AUTHORIZED'));

    await asIos(() async {
      await pumpView(tester);
      await tester.tap(find.text('立即触发示例'));
      await tester.pumpAndSettle();
    });

    expect(find.text('系统设置中未开启实时活动。'), findsOneWidget);
  });

  testWidgets('不支持时禁用启动按钮并说明原因', (tester) async {
    installChannel(isSupported: false);

    await asIos(() async {
      await pumpView(tester);

      expect(find.text('不支持 / 未开启'), findsOneWidget);
      final button = tester.widget<FilledButton>(find.byType(FilledButton));
      expect(button.onPressed, isNull);
      // 未支持时不应下发任何启动调用。
      expect(relevantCalls(), isEmpty);
    });
  });

  testWidgets('荣耀 MagicOS 显示灵动胶囊文案与独立按钮', (tester) async {
    installChannel(flavor: 'magic');

    await asAndroid(() async {
      await pumpView(tester);

      expect(find.text('灵动胶囊探针'), findsOneWidget);
      expect(find.text('原子岛探针'), findsNothing);
      expect(find.text('触发灵动胶囊示例'), findsOneWidget);
      await tester.tap(find.text('触发灵动胶囊示例'));
      await tester.pumpAndSettle();
    });

    expect(find.text('已启动。按 Home 键回主屏，桌面顶部灵动胶囊应当出现。'), findsOneWidget);
    expect(relevantCalls(), ['end', 'start']);
  });

  testWidgets('vivo OriginOS 保留原子岛文案并使用独立按钮', (tester) async {
    installChannel(flavor: 'origin');

    await asAndroid(() async {
      await pumpView(tester);

      expect(find.text('原子岛探针'), findsOneWidget);
      expect(find.text('触发原子岛示例'), findsOneWidget);
      await tester.tap(find.text('触发原子岛示例'));
      await tester.pumpAndSettle();
    });

    expect(find.text('已启动。按 Home 键回主屏，原子岛应当出现。'), findsOneWidget);
  });

  testWidgets('其他原生 Android 使用通用实时通知文案', (tester) async {
    installChannel(flavor: 'android');

    await asAndroid(() async {
      await pumpView(tester);

      expect(find.text('实时通知探针'), findsOneWidget);
      expect(find.text('原子岛探针'), findsNothing);
      expect(find.text('触发实时通知示例'), findsOneWidget);
      await tester.tap(find.text('触发实时通知示例'));
      await tester.pumpAndSettle();
    });

    expect(find.text('已启动。回到桌面，系统状态栏的实时通知应当出现。'), findsOneWidget);
  });
}
