import 'dart:async';

import 'package:bugaoshan/injection/injector.dart';
import 'package:bugaoshan/l10n/app_localizations.dart';
import 'package:bugaoshan/utils/app_logger.dart';
import 'package:bugaoshan/widgets/common/image_viewer.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  const url = 'https://example.org/calendar.png';
  const headers = {'Referer': 'https://example.org/'};
  const provider = NetworkImage(url, headers: headers);
  late AppLogger logger;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await getIt.reset();
    logger = AppLogger();
    getIt.registerSingleton<AppLogger>(logger);
  });

  tearDown(() async {
    imageCache.evict(provider);
    await getIt.reset();
    logger.dispose();
  });

  Future<void> openViewer(WidgetTester tester, Future<ImageInfo> frame) async {
    imageCache.putIfAbsent(provider, () => OneFrameImageStreamCompleter(frame));
    await tester.pumpWidget(
      const MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: ImageViewerPage(imageUrl: url, headers: headers),
      ),
    );
    await tester.pump();
  }

  testWidgets('长图保留覆盖视口后的三倍缩放，支持双击、双指缩放、拖动和长按操作', (tester) async {
    final image = await tester.runAsync(
      () => createTestImage(width: 100, height: 400),
    );
    await openViewer(tester, Future.value(ImageInfo(image: image!)));
    await tester.pumpAndSettle();
    final network =
        tester.widget<Image>(find.byType(Image)).image as NetworkImage;
    expect(network.headers, headers);
    final viewer = tester.widget<InteractiveViewer>(
      find.byType(InteractiveViewer),
    );
    final controller = viewer.transformationController!;
    // 800 × 600 的视口内，长图从 150 × 600 放大到 800 × 3200 后还能再放大 3 倍。
    expect(viewer.maxScale, closeTo(16, 0.001));
    expect(controller.value.isIdentity(), isTrue);

    Future<void> doubleTap(Offset point) async {
      await tester.tapAt(point);
      await tester.pump(const Duration(milliseconds: 80));
      await tester.tapAt(point);
      await tester.pumpAndSettle();
    }

    const point = Offset(400, 200);
    await doubleTap(point);
    expect(controller.value.getMaxScaleOnAxis(), 2.5);
    expect(controller.toScene(point), offsetMoreOrLessEquals(point));
    await tester.drag(find.byType(InteractiveViewer), const Offset(180, 80));
    await tester.pumpAndSettle();
    expect(controller.toScene(point).dy, lessThan(point.dy));
    expect(controller.toScene(point).dx, closeTo(point.dx, 0.001));
    await doubleTap(point);
    expect(controller.value.isIdentity(), isTrue);

    final first = await tester.startGesture(const Offset(400, 250));
    final second = await tester.startGesture(const Offset(400, 350));
    await first.moveBy(const Offset(0, -40));
    await second.moveBy(const Offset(0, 40));
    await tester.pump();
    await first.moveBy(const Offset(0, -80));
    await second.moveBy(const Offset(0, 80));
    await first.up();
    await second.up();
    await tester.pumpAndSettle();
    expect(controller.value.getMaxScaleOnAxis(), greaterThan(1));

    await tester.longPress(find.byType(InteractiveViewer));
    await tester.pumpAndSettle();
    expect(find.byIcon(Icons.save_alt), findsOneWidget);
    expect(find.byIcon(Icons.share), findsOneWidget);
  });

  testWidgets('加载失败显示占位图并记录错误', (tester) async {
    final frame = Completer<ImageInfo>();
    await openViewer(tester, frame.future);
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    frame.completeError(StateError('broken image'));
    await tester.pumpAndSettle();
    expect(find.byIcon(Icons.broken_image), findsOneWidget);
    expect(logger.entries.single.level, LogLevel.error);
  });
}
