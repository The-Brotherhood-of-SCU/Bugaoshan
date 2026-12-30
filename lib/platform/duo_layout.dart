import 'dart:async';

import 'package:bugaoshan/utils/app_log.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

/// Edge where iOS presents system bars vertically on iPhone Duo.
enum DuoRailEdge { none, leading, trailing }

@immutable
class DuoLayoutInfo {
  const DuoLayoutInfo({
    this.railEdge = DuoRailEdge.none,
    this.safeArea = EdgeInsets.zero,
    this.barGuide,
    this.occlusions = const <Rect>[],
    this.divisions = const <Rect>[],
    this.isWidePhone = false,
  });

  static const none = DuoLayoutInfo();

  final DuoRailEdge railEdge;
  final EdgeInsets safeArea;
  final Rect? barGuide;
  final List<Rect> occlusions;
  final List<Rect> divisions;

  /// 宽屏 iPhone（iPhone Duo 内屏）。竖持时没有竖直栏，但仍应使用底部标签栏。
  final bool isWidePhone;

  bool get hasVerticalRail => railEdge != DuoRailEdge.none;

  /// Physical edge of the rail. UIKit reports a semantic edge, while safe
  /// area insets resolve the actual side next to the outer camera.
  bool get railOnLeft {
    if (!hasVerticalRail) return false;
    final delta = safeArea.left - safeArea.right;
    if (delta.abs() > 0.5) return delta > 0;
    return railEdge == DuoRailEdge.leading;
  }

  /// Width reserved for the vertical rail, including the control slot.
  double get railWidth {
    if (!hasVerticalRail) return 0;
    final side = railOnLeft ? safeArea.left : safeArea.right;
    return side > 0 ? side : 84;
  }

  /// System bar slot for the floating back control, in logical screen points.
  ///
  /// iOS 27.2+ publishes a bar layout guide that already clears the status
  /// capsule and respects RTL. Older builds fall back to the rail geometry.
  Rect? backOrbRect({required Size viewport}) {
    if (!hasVerticalRail || viewport.isEmpty) return null;
    final guide = barGuide;
    if (guide != null &&
        guide.width > 0 &&
        guide.height > 0 &&
        guide.left >= 0 &&
        guide.top >= 0 &&
        guide.right <= viewport.width + 0.5 &&
        guide.bottom <= viewport.height + 0.5) {
      final size = guide.width.clamp(44.0, 48.0).toDouble();
      return Rect.fromLTWH(
        guide.left + (guide.width - size) / 2,
        guide.top,
        size,
        size,
      );
    }
    const size = 48.0;
    final rail = railWidth;
    if (rail < size || viewport.width < rail) return null;
    var top = safeArea.top;
    for (final region in occlusions) {
      final inRail = railOnLeft
          ? region.left >= -0.5 && region.right <= rail + 0.5
          : region.left >= viewport.width - rail - 0.5 &&
                region.right <= viewport.width + 0.5;
      if (inRail && region.bottom > top) top = region.bottom;
    }
    final left = railOnLeft
        ? (rail - size) / 2
        : viewport.width - rail + (rail - size) / 2;
    return Rect.fromLTWH(left, top, size, size);
  }

  factory DuoLayoutInfo.fromNative(Map<Object?, Object?>? raw) {
    if (raw == null) return none;
    final edge = switch (raw['verticalBarEdge']) {
      'leading' => DuoRailEdge.leading,
      'trailing' => DuoRailEdge.trailing,
      _ => DuoRailEdge.none,
    };
    final safe = raw['safeArea'] as List<Object?>?;
    final guide = raw['barGuide'] as List<Object?>?;
    final occlusions = _rects(raw['occlusion']);
    final divisions = _rects(raw['division']);
    return DuoLayoutInfo(
      railEdge: edge,
      safeArea: safe != null && safe.length == 4
          ? EdgeInsets.fromLTRB(
              _double(safe[0]),
              _double(safe[1]),
              _double(safe[2]),
              _double(safe[3]),
            )
          : EdgeInsets.zero,
      barGuide: guide != null && guide.length == 4
          ? Rect.fromLTWH(
              _double(guide[0]),
              _double(guide[1]),
              _double(guide[2]),
              _double(guide[3]),
            )
          : null,
      occlusions: occlusions,
      divisions: divisions,
      isWidePhone: raw['widePhone'] == true,
    );
  }

  static List<Rect> _rects(Object? raw) {
    if (raw is! List<Object?>) return const <Rect>[];
    final result = <Rect>[];
    for (final item in raw) {
      if (item is! List<Object?> || item.length < 4) continue;
      if (item.length >= 5 && _double(item[4]) == 0) continue;
      result.add(
        Rect.fromLTWH(
          _double(item[0]),
          _double(item[1]),
          _double(item[2]),
          _double(item[3]),
        ),
      );
    }
    return result;
  }

  static double _double(Object? value) =>
      value is num && value.isFinite ? value.toDouble() : 0;

  @override
  bool operator ==(Object other) =>
      other is DuoLayoutInfo &&
      other.railEdge == railEdge &&
      other.safeArea == safeArea &&
      other.barGuide == barGuide &&
      listEquals(other.occlusions, occlusions) &&
      listEquals(other.divisions, divisions) &&
      other.isWidePhone == isWidePhone;

  @override
  int get hashCode => Object.hash(
    railEdge,
    safeArea,
    barGuide,
    Object.hashAll(occlusions),
    Object.hashAll(divisions),
    isWidePhone,
  );
}

/// Observes iPhone Duo window layout through the native bridge.
///
/// Missing bridge (tests, older iOS, non-iOS hosts) falls back to [none].
class DuoLayout extends ValueNotifier<DuoLayoutInfo> {
  DuoLayout._() : super(DuoLayoutInfo.none);

  static final DuoLayout instance = DuoLayout._();
  static const _channel = MethodChannel('bugaoshan/duo_layout');
  static const _timeout = Duration(seconds: 2);

  bool _refreshing = false;
  bool _refreshAgain = false;
  bool _reportedUnavailable = false;

  Future<void> refresh() async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.iOS) return;
    if (_refreshing) {
      _refreshAgain = true;
      return;
    }
    _refreshing = true;
    try {
      do {
        _refreshAgain = false;
        final raw = await _channel
            .invokeMapMethod<Object?, Object?>('getLayout')
            .timeout(_timeout);
        _reportedUnavailable = false;
        final next = DuoLayoutInfo.fromNative(raw);
        if (next != value) value = next;
      } while (_refreshAgain);
    } catch (error) {
      // 旧 Runner、测试与非 iOS 宿主没有该通道时退回普通布局。
      if (!_reportedUnavailable) {
        _reportedUnavailable = true;
        AppLog.w('DuoLayout', 'Duo layout bridge unavailable: $error');
      }
    } finally {
      _refreshing = false;
    }
  }

  @visibleForTesting
  void setForTesting(DuoLayoutInfo info) => value = info;
}
