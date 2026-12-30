import 'dart:async';

import 'package:bugaoshan/platform/duo_layout.dart';
import 'package:bugaoshan/widgets/navigation/adaptive_home_dock.dart';
import 'package:bugaoshan/widgets/navigation/duo_chrome.dart';
import 'package:bugaoshan/widgets/route/router_utils.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

const _foldedInfo = DuoLayoutInfo(
  railEdge: DuoRailEdge.trailing,
  safeArea: EdgeInsets.only(right: 84, bottom: 34),
  barGuide: Rect.fromLTWH(394, 174, 48, 470),
  occlusions: [
    Rect.fromLTWH(399.666, 29.333, 37, 37),
    Rect.fromLTWH(382, 0, 84, 174),
  ],
);

const _destinations = [
  HomeDockDestination(
    id: 'course',
    label: 'Courses',
    icon: Icons.calendar_today_outlined,
    selectedIcon: Icons.calendar_today,
    symbol: 'book',
    selectedSymbol: 'book.fill',
  ),
  HomeDockDestination(
    id: 'campus',
    label: 'Campus',
    icon: Icons.school_outlined,
    selectedIcon: Icons.school,
    symbol: 'building.2',
    selectedSymbol: 'building.2.fill',
  ),
];

void _noop(int _) {}

void main() {
  test('parses folded and unfolded native Duo metrics', () {
    final folded = DuoLayoutInfo.fromNative({
      'verticalBarEdge': 'trailing',
      'safeArea': [0.0, 0.0, 84.0, 34.0],
      'barGuide': [394.0, 174.0, 48.0, 470.0],
      'occlusion': [
        [399.666, 29.333, 37.0, 37.0, 1.0],
        [382.0, 0.0, 84.0, 174.0, 1.0],
      ],
      'division': [
        [466.0, 100.0, 1.0, 10.0, 0.0],
      ],
    });
    expect(folded.railEdge, DuoRailEdge.trailing);
    expect(folded.railOnLeft, isFalse);
    expect(folded.railWidth, 84);
    expect(folded.occlusions, hasLength(2));
    expect(folded.divisions, isEmpty);
    expect(
      folded.backOrbRect(viewport: const Size(466, 678)),
      const Rect.fromLTWH(394, 174, 48, 48),
    );

    final unfolded = DuoLayoutInfo.fromNative({
      'verticalBarEdge': 'trailing',
      'widePhone': true,
      'safeArea': [0.0, 0.0, 84.0, 34.0],
      'barGuide': [879.0, 124.0, 48.0, 511.0],
      'occlusion': [
        [867.0, 0.0, 84.0, 124.0, 1.0],
      ],
      'division': <Object?>[],
    });
    expect(unfolded.isWidePhone, isTrue);
    expect(folded.isWidePhone, isFalse);
    expect(
      unfolded.backOrbRect(viewport: const Size(951, 669)),
      const Rect.fromLTWH(879, 124, 48, 48),
    );
  });

  test('derives leading rail and fallback orb geometry', () {
    const leading = DuoLayoutInfo(
      railEdge: DuoRailEdge.leading,
      safeArea: EdgeInsets.only(left: 84, bottom: 34),
      occlusions: [Rect.fromLTWH(0, 0, 84, 124)],
    );
    expect(leading.railOnLeft, isTrue);
    expect(leading.railWidth, 84);
    expect(
      leading.backOrbRect(viewport: const Size(466, 678)),
      const Rect.fromLTWH(18, 124, 48, 48),
    );

    const trailing = DuoLayoutInfo(
      railEdge: DuoRailEdge.trailing,
      safeArea: EdgeInsets.only(right: 84, bottom: 34),
      occlusions: [Rect.fromLTWH(382, 0, 84, 174)],
    );
    expect(trailing.railOnLeft, isFalse);
    expect(
      trailing.backOrbRect(viewport: const Size(466, 678)),
      const Rect.fromLTWH(400, 174, 48, 48),
    );
  });

  testWidgets('rail padding reserves the side and consumes its safe area', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(466, 678);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    late MediaQueryData inner;
    const key = Key('rail-content');
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: MediaQuery(
          data: const MediaQueryData(
            size: Size(466, 678),
            padding: EdgeInsets.only(right: 84, bottom: 34),
            viewPadding: EdgeInsets.only(right: 84, bottom: 34),
          ),
          child: DuoRailPadding(
            info: _foldedInfo,
            child: Builder(
              builder: (context) {
                inner = MediaQuery.of(context);
                return const SizedBox.expand(key: key);
              },
            ),
          ),
        ),
      ),
    );

    expect(
      tester.getRect(find.byKey(key)),
      const Rect.fromLTRB(0, 0, 382, 678),
    );
    expect(inner.size, const Size(382, 678));
    expect(inner.padding, const EdgeInsets.only(bottom: 34));
    expect(inner.viewPadding, const EdgeInsets.only(bottom: 34));
  });

  testWidgets(
    'Duo Chrome shows the right back orb and hides the auto leading',
    (tester) async {
      final observer = await _pumpDuoApp(tester);
      expect(find.byType(DuoBackOrb), findsNothing);
      expect(find.byType(AdaptiveHomeDock), findsNothing);

      await tester.tap(find.text('Open detail'));
      await tester.pumpAndSettle();
      expect(find.text('Detail'), findsOneWidget);
      final orb = find.byType(DuoBackOrb);
      expect(orb, findsOneWidget);
      expect(tester.getRect(orb), const Rect.fromLTWH(394, 174, 48, 48));
      expect(
        tester.getRect(find.byKey(const ValueKey('duo-detail-body'))).width,
        382,
      );

      final detailContext = tester.element(find.text('Detail'));
      expect(DuoLayoutScope.of(detailContext), _foldedInfo);
      expect(duoHidesPageLeading(detailContext), isTrue);
      expect(Theme.of(detailContext).appBarTheme.leadingWidth, 0);
      final actionIcons = ActionIconTheme.of(detailContext);
      expect(actionIcons?.backButtonIconBuilder, isNotNull);
      expect(
        actionIcons!.backButtonIconBuilder!(detailContext),
        isA<SizedBox>(),
      );

      await tester.tap(orb);
      await tester.pumpAndSettle();
      expect(find.text('Home'), findsOneWidget);
      expect(find.byType(DuoBackOrb), findsNothing);
      await _disposeHarness(tester, observer);
    },
  );

  testWidgets('dialogs keep their own leading controls without the back orb', (
    tester,
  ) async {
    final observer = await _pumpDuoApp(tester);
    final homeContext = tester.element(find.text('Open detail'));
    unawaited(
      showDialog<void>(
        context: homeContext,
        builder: (context) => Scaffold(
          appBar: AppBar(title: const Text('Test dialog')),
          body: const SizedBox.expand(),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Test dialog'), findsOneWidget);
    expect(find.byType(DuoBackOrb), findsNothing);

    final dialogContext = tester.element(find.text('Test dialog'));
    expect(duoHidesPageLeading(dialogContext), isFalse);
    expect(Theme.of(dialogContext).appBarTheme.leadingWidth, 56);
    await _disposeHarness(tester, observer);
  });

  testWidgets('Home keeps page leading until a secondary route is pushed', (
    tester,
  ) async {
    final observer = await _pumpDuoApp(tester);
    final homeContext = tester.element(find.text('Home'));
    expect(duoHidesPageLeading(homeContext), isFalse);
    expect(Theme.of(homeContext).appBarTheme.leadingWidth, 56);

    await tester.tap(find.text('Open detail'));
    await tester.pumpAndSettle();
    final detailContext = tester.element(find.text('Detail'));
    expect(duoHidesPageLeading(detailContext), isTrue);
    expect(Theme.of(detailContext).appBarTheme.leadingWidth, 0);
    await _disposeHarness(tester, observer);
  });

  testWidgets('rail dock overlays only the active Home route', (tester) async {
    const dock = HomeDockOverlayState(
      destinations: _destinations,
      selectedIndex: 0,
      onDestinationSelected: _noop,
      reduceMotion: false,
      moreLabel: 'More',
      cancelLabel: 'Cancel',
    );
    final observer = await _pumpDuoApp(tester, dockState: dock);

    expect(find.byType(AdaptiveHomeDock), findsOneWidget);
    expect(
      tester.getRect(find.byType(AdaptiveHomeDock)),
      const Rect.fromLTWH(382, 0, 84, 678),
    );
    expect(find.byType(DuoBackOrb), findsNothing);
    await tester.tap(find.text('Open detail'));
    await tester.pumpAndSettle();
    expect(find.byType(AdaptiveHomeDock), findsNothing);
    expect(find.byType(DuoBackOrb), findsOneWidget);

    await tester.tap(find.byType(DuoBackOrb));
    await tester.pumpAndSettle();
    expect(find.byType(AdaptiveHomeDock), findsOneWidget);
    await _disposeHarness(tester, observer);
  });

  testWidgets('internal page back shows the orb on the home route', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(466, 678);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final backs = <int>[];
    var enabled = true;
    late StateSetter setEnabled;
    await tester.pumpWidget(
      MaterialApp(
        navigatorKey: navigatorKey,
        builder: (context, child) => DuoChrome(
          info: _foldedInfo,
          routeState: const DuoRouteState(
            topIsPageRoute: true,
            isHomeActive: true,
          ),
          dockState: null,
          child: child ?? const SizedBox.shrink(),
        ),
        home: StatefulBuilder(
          builder: (context, setState) {
            setEnabled = setState;
            return Scaffold(
              appBar: AppBar(title: const Text('Home')),
              body: DuoInternalBack(
                enabled: enabled,
                onBack: () => backs.add(1),
                child: const SizedBox.expand(),
              ),
            );
          },
        ),
      ),
    );
    await tester.pump();
    expect(find.byType(DuoBackOrb), findsOneWidget);
    await tester.tap(find.byType(DuoBackOrb));
    expect(backs, [1]);

    setEnabled(() => enabled = false);
    await tester.pump();
    await tester.pump();
    expect(find.byType(DuoBackOrb), findsNothing);
  });
}

Future<DuoRouteObserver> _pumpDuoApp(
  WidgetTester tester, {
  HomeDockOverlayState? dockState,
}) async {
  tester.view.physicalSize = const Size(466, 678);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  messenger.setMockMethodCallHandler(
    const MethodChannel('bugaoshan/liquid_glass'),
    (call) async => false,
  );
  addTearDown(
    () => messenger.setMockMethodCallHandler(
      const MethodChannel('bugaoshan/liquid_glass'),
      null,
    ),
  );
  final observer = DuoRouteObserver();
  await tester.pumpWidget(
    MaterialApp(
      navigatorKey: navigatorKey,
      navigatorObservers: [observer],
      theme: ThemeData(appBarTheme: const AppBarTheme(leadingWidth: 56)),
      builder: (context, child) => ValueListenableBuilder<DuoRouteState>(
        valueListenable: observer.state,
        builder: (context, routeState, _) => DuoChrome(
          info: _foldedInfo,
          routeState: routeState,
          dockState: dockState,
          child: child ?? const SizedBox.shrink(),
        ),
      ),
      home: const _HomeTestPage(),
    ),
  );
  await tester.pump();
  await tester.pump();
  return observer;
}

Future<void> _disposeHarness(
  WidgetTester tester,
  DuoRouteObserver observer,
) async {
  await tester.pumpWidget(const SizedBox.shrink());
  await tester.pump();
  observer.dispose();
}

class _HomeTestPage extends StatelessWidget {
  const _HomeTestPage();

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Home')),
      body: Center(
        child: TextButton(
          onPressed: () {
            Navigator.of(context).push(
              MaterialPageRoute<void>(builder: (_) => const _DetailTestPage()),
            );
          },
          child: const Text('Open detail'),
        ),
      ),
    );
  }
}

class _DetailTestPage extends StatelessWidget {
  const _DetailTestPage();

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Detail')),
      body: const SizedBox.expand(key: ValueKey('duo-detail-body')),
    );
  }
}
