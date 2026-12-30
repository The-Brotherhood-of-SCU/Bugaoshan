import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:bugaoshan/platform/platform_adapter.dart';
import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';
import 'package:bugaoshan/l10n/app_localizations.dart';
import 'package:bugaoshan/utils/app_log.dart';
import 'package:bugaoshan/utils/share_utils.dart';
import 'package:bugaoshan/widgets/common/image_error_log.dart';
import 'package:bugaoshan/widgets/navigation/duo_chrome.dart';

void showFullScreenImageViewer(
  BuildContext context, {
  required String imageUrl,
  Map<String, String>? headers,
}) {
  Navigator.of(context).push(
    MaterialPageRoute(
      builder: (_) => ImageViewerPage(imageUrl: imageUrl, headers: headers),
    ),
  );
}

class ImageViewerPage extends StatelessWidget {
  static const String _tag = 'ImageViewerPage';

  final String imageUrl;
  final Map<String, String>? headers;

  const ImageViewerPage({super.key, required this.imageUrl, this.headers});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final image = NetworkImage(imageUrl, headers: headers);
    // Duo 竖直栏二级页由根层右侧圆球负责返回，避免左上角重复出现返回键。
    final hideBack = duoShowsBackOrbFor(context);

    return Scaffold(
      backgroundColor: Colors.black,
      body: Stack(
        children: [
          Positioned.fill(
            child: GestureDetector(
              onLongPress: () => _showActions(context, l10n),
              child: ImageErrorLog(
                source: imageUrl,
                tag: _tag,
                message: '图片加载失败',
                builder: (report) => Image(
                  image: image,
                  fit: BoxFit.contain,
                  frameBuilder: (context, child, frame, _) {
                    if (frame == null) {
                      return const Center(child: CircularProgressIndicator());
                    }
                    return LayoutBuilder(
                      builder: (_, constraints) {
                        final viewport = constraints.biggest;
                        if (viewport.isEmpty) return const SizedBox.shrink();
                        return _ZoomableImage(
                          key: ValueKey((image, viewport)),
                          image: image,
                          viewport: viewport,
                          child: child,
                        );
                      },
                    );
                  },
                  errorBuilder: (context, error, stackTrace) {
                    report(error, stackTrace);
                    return const Center(
                      child: Icon(
                        Icons.broken_image,
                        size: 64,
                        color: Colors.white54,
                      ),
                    );
                  },
                ),
              ),
            ),
          ),
          if (!hideBack)
            Positioned(
              top: MediaQuery.of(context).padding.top + 8,
              left: 8,
              child: IconButton(
                icon: const Icon(Icons.arrow_back, color: Colors.white),
                onPressed: () => Navigator.of(context).pop(),
              ),
            ),
          Positioned(
            top: MediaQuery.of(context).padding.top + 8,
            right: 8,
            child: IconButton(
              icon: const Icon(Icons.more_vert, color: Colors.white),
              onPressed: () => _showActions(context, l10n),
            ),
          ),
        ],
      ),
    );
  }

  void _showActions(BuildContext context, AppLocalizations l10n) {
    showModalBottomSheet(
      context: context,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.save_alt),
              title: Text(l10n.saveImageToGallery),
              onTap: () {
                Navigator.pop(ctx);
                _saveToGallery(context, l10n);
              },
            ),
            ListTile(
              leading: const Icon(Icons.share),
              title: Text(l10n.share),
              onTap: () {
                Navigator.pop(ctx);
                _share(context, l10n);
              },
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _saveToGallery(
    BuildContext context,
    AppLocalizations l10n,
  ) async {
    try {
      final response = await http.get(Uri.parse(imageUrl), headers: headers);
      if (response.statusCode != 200) throw Exception('Download failed');
      if (!await PlatformAdapter.instance.saveImage(response.bodyBytes)) return;
      if (context.mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(l10n.imageSavedToGallery)));
      }
    } catch (e, logStackTrace) {
      AppLog.e(_tag, '_saveToGallery 失败', error: e, stackTrace: logStackTrace);

      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(l10n.imageSaveFailed),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  Future<void> _share(BuildContext context, AppLocalizations l10n) async {
    try {
      final response = await http.get(Uri.parse(imageUrl), headers: headers);
      if (response.statusCode != 200) throw Exception('Download failed');
      final dir = await getTemporaryDirectory();
      final file = File(
        '${dir.path}/shared_image_${DateTime.now().millisecondsSinceEpoch}.jpg',
      );
      await file.writeAsBytes(response.bodyBytes);
      if (!context.mounted) return;
      await shareSingleFile(file.path, context: context);
    } catch (e, logStackTrace) {
      AppLog.e(_tag, '_share 失败', error: e, stackTrace: logStackTrace);

      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(l10n.imageSaveFailed),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }
}

class _ZoomableImage extends StatefulWidget {
  const _ZoomableImage({
    super.key,
    required this.image,
    required this.viewport,
    required this.child,
  });

  final ImageProvider image;
  final Size viewport;
  final Widget child;

  @override
  State<_ZoomableImage> createState() => _ZoomableImageState();
}

class _ZoomableImageState extends State<_ZoomableImage> {
  final _controller = TransformationController();
  late final ImageStream _stream;
  late final ImageStreamListener _listener;
  late Offset _doubleTapPosition;
  Size? _containedSize;

  @override
  void initState() {
    super.initState();
    _controller.addListener(_boundPan);
    // 首帧已由 Image 解码，只从同一缓存项取一次尺寸，动图仍交给 Image 播放。
    _stream = widget.image.resolve(ImageConfiguration.empty);
    _listener = ImageStreamListener((info, synchronous) {
      final size = Size(
        info.image.width.toDouble(),
        info.image.height.toDouble(),
      );
      info.dispose();
      _stream.removeListener(_listener);
      _containedSize = applyBoxFit(
        BoxFit.contain,
        size,
        widget.viewport,
      ).destination;
      if (!synchronous) setState(() {});
    });
    _stream.addListener(_listener);
  }

  @override
  void dispose() {
    if (_containedSize == null) _stream.removeListener(_listener);
    _controller.dispose();
    super.dispose();
  }

  // InteractiveViewer 限制的是整个视口；额外扣除 contain 留下的黑边，
  // 让长图在未铺满的方向保持居中，避免拖动后整张图片移出屏幕。
  void _boundPan() {
    final size = _containedSize;
    if (size == null) return;
    final matrix = _controller.value;
    final scale = matrix.getMaxScaleOnAxis();
    final offset = matrix.getTranslation();
    double bound(double value, double viewport, double image) {
      final center = viewport * (1 - scale) / 2;
      final range = math.max(0.0, (image * scale - viewport) / 2);
      return value.clamp(center - range, center + range);
    }

    final x = bound(offset.x, widget.viewport.width, size.width);
    final y = bound(offset.y, widget.viewport.height, size.height);
    if (x != offset.x || y != offset.y) {
      _controller.value = matrix.clone()..setTranslationRaw(x, y, 0);
    }
  }

  void _toggleZoom() {
    if (_controller.value.getMaxScaleOnAxis() > 1) {
      _controller.value = Matrix4.identity();
      return;
    }
    const scale = 2.5;
    final offset = _doubleTapPosition * (1 - scale);
    _controller.value = Matrix4.identity()
      ..translateByDouble(offset.dx, offset.dy, 0, 1)
      ..scaleByDouble(scale, scale, 1, 1);
  }

  @override
  Widget build(BuildContext context) {
    // 以完整显示为 1，保留覆盖视口后再放大 3 倍的上限。
    final size = _containedSize ?? widget.viewport;
    final cover = math.max(
      widget.viewport.width / size.width,
      widget.viewport.height / size.height,
    );
    return GestureDetector(
      onDoubleTapDown: (details) => _doubleTapPosition = details.localPosition,
      onDoubleTap: _toggleZoom,
      child: InteractiveViewer(
        transformationController: _controller,
        minScale: 1,
        maxScale: 3 * cover,
        child: widget.child,
      ),
    );
  }
}
