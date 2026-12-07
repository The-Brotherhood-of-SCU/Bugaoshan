import 'package:bugaoshan/scu_backend/zhjw/models/classroom_model.dart';
import 'package:bugaoshan/utils/calendar_location_mapper.dart';
import 'package:bugaoshan/utils/classroom_search_parser.dart';

/// 关键词与教务楼栋的匹配结果类型。
enum ClassroomBuildingMatchKind { exact, alias, ambiguous, none }

/// 楼栋解析结果。
class ClassroomBuildingMatch {
  const ClassroomBuildingMatch({
    required this.query,
    required this.matches,
    required this.candidates,
    required this.roomQuery,
    required this.kind,
  });

  final ClassroomSearchQuery query;

  /// 唯一命中或多栋命中的全部楼栋；零命中时为空。
  final List<ClassroomBuilding> matches;

  /// 零命中时用于 UI 候选的当前校区楼栋。
  final List<ClassroomBuilding> candidates;

  /// 从输入中剥离楼栋后剩下的房间关键词（可能被直接楼名兜底修正）。
  final String roomQuery;

  final ClassroomBuildingMatchKind kind;

  ClassroomBuilding? get building =>
      matches.length == 1 ? matches.single : null;

  bool get isUnique => matches.length == 1;
}

/// 把搜索关键词/课表地点解析为当前教务目录中的 [ClassroomBuilding]。
///
/// 不硬编码楼栋 ID：所有匹配都基于运行时 `teachingBuildingName` 与别名资产。
/// 多栋命中返回全部楼栋（正常结果）；零命中才返回 [ClassroomBuildingMatchKind.none]。
class ClassroomBuildingResolver {
  const ClassroomBuildingResolver();

  ClassroomBuildingMatch resolve({
    required ClassroomSearchQuery query,
    required String campusNumber,
    required List<ClassroomBuilding> campusBuildings,
  }) {
    final reference = query.buildingReference;
    if (reference != null) {
      final scored = <_ScoredBuilding>[];
      for (final building in campusBuildings) {
        final score = _scoreReference(building, reference);
        if (score > 0) {
          scored.add(_ScoredBuilding(building: building, score: score));
        }
      }
      if (scored.isNotEmpty) {
        scored.sort((a, b) => b.score.compareTo(a.score));
        final topScore = scored.first.score;
        final top = <ClassroomBuilding>[
          for (final item in scored)
            if (item.score == topScore) item.building,
        ];
        final matches = _filterBySeat(top, query.roomQuery);
        return ClassroomBuildingMatch(
          query: query,
          matches: matches,
          candidates: const <ClassroomBuilding>[],
          roomQuery: query.roomQuery,
          kind: _kindFor(matches, reference),
        );
      }
    }

    final direct = _directMatches(query.normalized, campusBuildings);
    if (direct.buildings.isNotEmpty) {
      return ClassroomBuildingMatch(
        query: query,
        matches: direct.buildings,
        candidates: const <ClassroomBuilding>[],
        roomQuery: direct.roomQuery,
        kind: direct.buildings.length == 1
            ? ClassroomBuildingMatchKind.alias
            : ClassroomBuildingMatchKind.ambiguous,
      );
    }

    return ClassroomBuildingMatch(
      query: query,
      matches: const <ClassroomBuilding>[],
      candidates: campusBuildings,
      roomQuery: query.roomQuery,
      kind: ClassroomBuildingMatchKind.none,
    );
  }

  /// 课表地点 → 楼栋；只用于预热，多栋/零命中都返回 null（跳过，不猜）。
  ClassroomBuilding? resolveCourseLocation({
    required String location,
    String? courseCampus,
    required List<ClassroomCampus> campuses,
    required List<ClassroomBuilding> buildings,
  }) {
    ClassroomCampus? campus;
    final campusText = courseCampus?.trim() ?? '';
    if (campusText.isNotEmpty) {
      for (final item in campuses) {
        if (campusText.contains(item.campusName) ||
            item.campusName.contains(campusText)) {
          campus = item;
          break;
        }
      }
    }
    if (campus == null && location.isNotEmpty) {
      for (final item in campuses) {
        if (location.contains(item.campusName)) {
          campus = item;
          break;
        }
      }
    }
    final resolvedCampus = campus;
    if (resolvedCampus == null) return null;

    final query = ClassroomSearchParser.parse(
      location,
      campusKeyword: _campusKeywordOf(resolvedCampus),
    );
    final campusBuildings = <ClassroomBuilding>[
      for (final building in buildings)
        if (building.campusNumber == resolvedCampus.campusNumber) building,
    ];
    final match = resolve(
      query: query,
      campusNumber: resolvedCampus.campusNumber,
      campusBuildings: campusBuildings,
    );
    return match.isUnique ? match.building : null;
  }

  static String? _campusKeywordOf(ClassroomCampus campus) {
    for (final alias in CalendarLocationMapper.buildingAliases) {
      if (alias.campusKeyword.isNotEmpty &&
          campus.campusName.contains(alias.campusKeyword)) {
        return alias.campusKeyword;
      }
    }
    return campus.campusName.isEmpty ? null : campus.campusName;
  }

  static ClassroomBuildingMatchKind _kindFor(
    List<ClassroomBuilding> matches,
    CalendarBuildingAlias reference,
  ) {
    if (matches.isEmpty) return ClassroomBuildingMatchKind.none;
    if (matches.length > 1) return ClassroomBuildingMatchKind.ambiguous;
    final name = ClassroomSearchParser.normalize(
      matches.single.teachingBuildingName,
    );
    final canonical = ClassroomSearchParser.normalize(reference.canonicalName);
    return name == canonical
        ? ClassroomBuildingMatchKind.exact
        : ClassroomBuildingMatchKind.alias;
  }

  static int _scoreReference(
    ClassroomBuilding building,
    CalendarBuildingAlias reference,
  ) {
    final name = ClassroomSearchParser.normalize(building.teachingBuildingName);
    final canonical = ClassroomSearchParser.normalize(reference.canonicalName);
    final coreName = ClassroomSearchParser.coreNormalize(
      building.teachingBuildingName,
    );
    final coreCanonical = ClassroomSearchParser.coreNormalize(
      reference.canonicalName,
    );

    var score = 0;
    if (name == canonical) {
      score = 100;
    } else if (coreCanonical.isNotEmpty && coreName == coreCanonical) {
      score = 96;
    }
    for (final pattern in reference.matchPatterns) {
      final normalizedPattern = ClassroomSearchParser.normalize(pattern);
      if (normalizedPattern.length < 2) continue;
      if (name.contains(normalizedPattern)) {
        final candidate = 80 + normalizedPattern.length;
        if (candidate > score) score = candidate;
      }
      final corePattern = ClassroomSearchParser.coreNormalize(pattern);
      if (corePattern.length >= 2 && coreName.contains(corePattern)) {
        final candidate = 70 + corePattern.length;
        if (candidate > score) score = candidate;
      }
    }
    if (score == 0 &&
        canonical.length >= 2 &&
        (name.contains(canonical) || canonical.contains(name))) {
      score = 60;
    }
    if (score == 0 &&
        coreCanonical.length >= 2 &&
        (coreName.contains(coreCanonical) ||
            coreCanonical.contains(coreName))) {
      score = 55;
    }
    return score;
  }

  static ({List<ClassroomBuilding> buildings, String roomQuery}) _directMatches(
    String normalized,
    List<ClassroomBuilding> campusBuildings,
  ) {
    final hits = <_DirectHit>[];
    for (final building in campusBuildings) {
      for (final key in _buildingKeys(building.teachingBuildingName)) {
        if (key.length >= 2 && normalized.contains(key)) {
          hits.add(_DirectHit(building: building, key: key));
        }
      }
    }
    if (hits.isEmpty) {
      return (buildings: const <ClassroomBuilding>[], roomQuery: normalized);
    }
    hits.sort((a, b) => b.key.length.compareTo(a.key.length));
    final longest = hits.first.key.length;
    final top = <_DirectHit>[
      for (final hit in hits)
        if (hit.key.length == longest) hit,
    ];
    final roomQuery = _roomAfter(normalized, top.first.key);
    final deduped = <ClassroomBuilding>[];
    final seen = <ClassroomBuilding>{};
    for (final hit in top) {
      if (seen.add(hit.building)) deduped.add(hit.building);
    }
    return (buildings: _filterBySeat(deduped, roomQuery), roomQuery: roomQuery);
  }

  static Set<String> _buildingKeys(String buildingName) {
    final normalized = ClassroomSearchParser.normalize(buildingName);
    final keys = <String>{normalized};
    final noSuffix = normalized.replaceFirst(RegExp(r'[座栋区]$'), '');
    if (noSuffix.length >= 2) keys.add(noSuffix);
    final noFloor = normalized.replaceFirst(RegExp(r'楼[座区]?$'), '');
    if (noFloor.length >= 2) keys.add(noFloor);
    final core = ClassroomSearchParser.coreNormalize(buildingName);
    if (core.length >= 2) keys.add(core);
    return keys;
  }

  static String _roomAfter(String normalized, String key) {
    final index = normalized.indexOf(key);
    if (index < 0) return '';
    var room = normalized.substring(index + key.length);
    room = room.replaceFirst(RegExp(r'^(座|栋|楼|区)+'), '');
    final seatMatch = RegExp(r'([A-Z])$').firstMatch(key);
    final seat = seatMatch?.group(1);
    if (seat != null) {
      if (room.startsWith(seat)) {
        room = room.substring(1);
      }
      if (RegExp(r'^\d+$').hasMatch(room)) {
        room = '$seat$room';
      }
    }
    return room;
  }

  static List<ClassroomBuilding> _filterBySeat(
    List<ClassroomBuilding> buildings,
    String roomQuery,
  ) {
    if (buildings.length <= 1 || roomQuery.isEmpty) return buildings;
    final seat = ClassroomSearchParser.leadingSeat(roomQuery);
    if (seat.isEmpty) return buildings;
    final filtered = <ClassroomBuilding>[
      for (final building in buildings)
        if (ClassroomSearchParser.trailingSeatOfBuilding(
              building.teachingBuildingName,
            ) ==
            seat)
          building,
    ];
    return filtered.isEmpty ? buildings : filtered;
  }
}

class _ScoredBuilding {
  const _ScoredBuilding({required this.building, required this.score});

  final ClassroomBuilding building;
  final int score;
}

class _DirectHit {
  const _DirectHit({required this.building, required this.key});

  final ClassroomBuilding building;
  final String key;
}
