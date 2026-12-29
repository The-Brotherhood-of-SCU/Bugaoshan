// ── 手写 JSON 解析的安全取值 helper ─────────────────────────────────
//
// 统一手写 fromJson 中的宽松取值模式，替代各模型里重复的
// `(json['x'] as num?)?.toDouble() ?? 0.0` 样板。这些 helper 对
// null / 类型不符 / 可解析字符串一律回退到 fallback，杜绝强转崩溃。

/// 宽松取 double：num 直接转换；数字字符串尝试解析；其余回退 [fallback]。
double safeDouble(Object? value, {double fallback = 0.0}) {
  if (value is num) return value.toDouble();
  if (value is String) return double.tryParse(value.trim()) ?? fallback;
  return fallback;
}

/// 宽松取 int：num 直接转换（double 截断）；数字字符串尝试解析；
/// 其余回退 [fallback]。
int safeInt(Object? value, {int fallback = 0}) {
  if (value is int) return value;
  if (value is num) return value.toInt();
  if (value is String) return int.tryParse(value.trim()) ?? fallback;
  return fallback;
}

/// 宽松取 String：null 回退 [fallback]，其余 `toString()`。
String safeString(Object? value, {String fallback = ''}) =>
    value?.toString() ?? fallback;

/// 宽松取 bool：仅接受 bool；数字 1/0 与 'true'/'false' 字符串可识别；
/// 其余回退 [fallback]。
bool safeBool(Object? value, {bool fallback = false}) {
  if (value is bool) return value;
  if (value is num) return value != 0;
  if (value is String) {
    final s = value.trim().toLowerCase();
    if (s == 'true' || s == '1') return true;
    if (s == 'false' || s == '0') return false;
  }
  return fallback;
}
