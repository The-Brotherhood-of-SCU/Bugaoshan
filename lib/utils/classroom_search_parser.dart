import 'package:bugaoshan/utils/calendar_location_mapper.dart';

/// 教室搜索关键词的结构化解析结果。
///
/// 只做纯字符串处理与别名匹配，不依赖教务目录；楼栋 ID 由
/// `ClassroomBuildingResolver` 在运行时目录中解析。
class ClassroomSearchQuery {
  const ClassroomSearchQuery({
    required this.raw,
    required this.normalized,
    required this.roomQuery,
    required this.isTooShort,
    this.buildingReference,
    this.matchedPattern,
    this.campusKeyword,
  });

  final String raw;

  /// 全角转半角、大写、去空格/连接符/无意义标点后的文本。
  final String normalized;

  /// 从输入中剥离楼栋别名/楼名后剩下的房间关键词，可为空。
  final String roomQuery;

  /// 有效字符不足 [ClassroomSearchParser.minEffectiveLength]。
  final bool isTooShort;

  /// 命中的别名条目；为 null 表示纯房号或未识别。
  final CalendarBuildingAlias? buildingReference;

  /// 命中的别名 pattern（已归一化）。
  final String? matchedPattern;

  /// 江安 / 望江 / 华西。
  final String? campusKeyword;

  bool get isRoomOnly => buildingReference == null;

  String? get buildingAlias => matchedPattern;

  String? get buildingCanonical => buildingReference?.canonicalName;
}

/// 教室搜索关键词归一化与楼栋别名切分。
abstract final class ClassroomSearchParser {
  static const int minEffectiveLength = 2;

  static final RegExp _noise = RegExp(
    r'''[\s\-_·,，。.、/\\|:：;；'"“”‘’()（）\[\]【】]''',
  );
  static final RegExp _trailingSeat = RegExp(r'[A-Z]$');
  static final RegExp _coreNoise = RegExp(r'[础学楼座栋区院]');
  static final RegExp _leadingSeatNoise = RegExp(r'^(座|栋|楼|区)+');
  static final RegExp _digitsOnly = RegExp(r'^\d+$');
  static final RegExp _leadingLetter = RegExp(r'^([A-Z])');
  static final RegExp _buildingTrailingSeat = RegExp(r'([A-Z])(?:座|栋|区|楼)?$');

  /// 全角转半角、大写、去「四川大学/校区」、去空白与无意义标点。
  static String normalize(String raw) {
    final buffer = StringBuffer();
    for (final rune in raw.runes) {
      var codePoint = rune;
      if (codePoint >= 0xFF01 && codePoint <= 0xFF5E) {
        codePoint -= 0xFEE0;
      } else if (codePoint == 0x3000) {
        codePoint = 0x20;
      }
      buffer.writeCharCode(codePoint);
    }
    return buffer
        .toString()
        .toUpperCase()
        .replaceAll('四川大学', '')
        .replaceAll('校区', '')
        .replaceAll(_noise, '');
  }

  /// 核心归一化：再去掉「础/学/楼/座/栋/区/院」，用于 `基础教学楼A座` ↔ `基教楼A座`。
  static String coreNormalize(String raw) =>
      normalize(raw).replaceAll(_coreNoise, '');

  static String normalizeRoom(String raw) => normalize(raw);

  /// 解析关键词；`campusKeyword` 非空时只在对应校区别名中匹配。
  static ClassroomSearchQuery parse(String raw, {String? campusKeyword}) {
    final normalized = normalize(raw);
    if (normalized.length < minEffectiveLength) {
      return ClassroomSearchQuery(
        raw: raw,
        normalized: normalized,
        roomQuery: '',
        isTooShort: true,
        campusKeyword: campusKeyword,
      );
    }

    CalendarBuildingAlias? reference;
    String? matchedPattern;
    var bestScore = 0;
    for (final entry in CalendarLocationMapper.buildingAliases) {
      if (campusKeyword != null &&
          campusKeyword.isNotEmpty &&
          entry.campusKeyword != campusKeyword) {
        continue;
      }
      for (final pattern in entry.matchPatterns) {
        final candidate = normalize(pattern);
        if (candidate.length < 2 || !normalized.contains(candidate)) {
          continue;
        }
        final score =
            candidate.length + (_trailingSeat.hasMatch(candidate) ? 1 : 0);
        if (score > bestScore) {
          bestScore = score;
          reference = entry;
          matchedPattern = candidate;
        }
      }
    }

    final roomQuery = reference != null && matchedPattern != null
        ? _extractRoom(normalized, matchedPattern)
        : normalized;

    return ClassroomSearchQuery(
      raw: raw,
      normalized: normalized,
      roomQuery: roomQuery,
      isTooShort: false,
      buildingReference: reference,
      matchedPattern: matchedPattern,
      campusKeyword: campusKeyword ?? reference?.campusKeyword,
    );
  }

  static String _extractRoom(String normalized, String matchedPattern) {
    final index = normalized.indexOf(matchedPattern);
    if (index < 0) return '';
    var room = normalized.substring(index + matchedPattern.length);
    room = room.replaceFirst(_leadingSeatNoise, '');
    final seat = _trailingSeat.hasMatch(matchedPattern)
        ? matchedPattern[matchedPattern.length - 1]
        : null;
    if (seat != null) {
      if (room.startsWith(seat)) {
        room = room.substring(1);
      }
      if (_digitsOnly.hasMatch(room)) {
        room = '$seat$room';
      }
    }
    return room;
  }

  /// 供 resolver 使用：输入中剩余的房间关键词（无别名时就是整串）。
  static String leadingSeat(String roomQuery) =>
      _leadingLetter.firstMatch(roomQuery)?.group(1) ?? '';

  static String trailingSeatOfBuilding(String buildingName) =>
      _buildingTrailingSeat.firstMatch(normalize(buildingName))?.group(1) ?? '';
}
