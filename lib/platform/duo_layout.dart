import 'dart:async';

import 'package:bugaoshan/utils/app_log.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

@immutable
class DuoLayoutInfo {
  const DuoLayoutInfo({
    this.railOnLeft = false,
    this.railWidth = 0,
    this.backOrb,
    this.isWidePhone = false,
  });

  static const none = DuoLayoutInfo();

  final bool railOnLeft;
  final double railWidth;
  final Rect? backOrb;

  /// 宽屏 iPhone（iPhone Duo 内屏）。竖持时没有竖直栏，但仍应使用底部标签栏。
  final bool isWidePhone;

  bool get hasVerticalRail => railWidth > 0;

  /// System bar slot for the floating back control, in logical screen points.
  Rect? backOrbRect({required Size viewport}) {
    final rect = backOrb;
    if (!hasVerticalRail || rect == null || viewport.isEmpty) return null;
    if (rect.width <= 0 ||
        rect.height <= 0 ||
        rect.left < 0 ||
        rect.top < 0 ||
        rect.right > viewport.width + 0.5 ||
        rect.bottom > viewport.height + 0.5) {
      return null;
    }
    return rect;
  }

  factory DuoLayoutInfo.fromNative(Map<Object?, Object?>? raw) {
    if (raw == null) return none;
    final orb = raw['backOrb'];
    final railWidth = _double(raw['railWidth']);
    return DuoLayoutInfo(
      railOnLeft: raw['railOnLeft'] == true,
      railWidth: railWidth > 0 ? railWidth : 0,
      backOrb: orb is List<Object?> && orb.length == 4
          ? Rect.fromLTWH(
              _double(orb[0]),
              _double(orb[1]),
              _double(orb[2]),
              _double(orb[3]),
            )
          : null,
      isWidePhone: raw['widePhone'] == true,
    );
  }

  static double _double(Object? value) =>
      value is num && value.isFinite ? value.toDouble() : 0;

  @override
  bool operator ==(Object other) =>
      other is DuoLayoutInfo &&
      other.railOnLeft == railOnLeft &&
      other.railWidth == railWidth &&
      other.backOrb == backOrb &&
      other.isWidePhone == isWidePhone;

  @override
  int get hashCode => Object.hash(railOnLeft, railWidth, backOrb, isWidePhone);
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
