import 'package:bugaoshan/models/course.dart';
import 'package:bugaoshan/scu_backend/zhjw/models/classroom_model.dart';
import 'package:bugaoshan/services/classroom/classroom_building_resolver.dart';
import 'package:bugaoshan/services/classroom/classroom_cache_repository.dart';
import 'package:bugaoshan/services/classroom/classroom_catalog_service.dart';

/// 预热三阶段：课表楼栋 → 课表校区其余楼栋 → 剩余楼栋。
enum ClassroomWarmupPhase { courseBuildings, courseCampuses, remaining }

/// 预热计划中的一栋楼。
class ClassroomWarmupTarget {
  const ClassroomWarmupTarget({
    required this.building,
    required this.phase,
    required this.courseCount,
    required this.campusCourseCount,
  });

  final ClassroomBuilding building;
  final ClassroomWarmupPhase phase;
  final int courseCount;
  final int campusCourseCount;
}

/// 一次当天预热计划。
class ClassroomWarmupPlan {
  const ClassroomWarmupPlan({
    required this.searchDate,
    required this.generatedAt,
    required this.currentWeek,
    required this.targets,
    required this.unresolved,
  });

  final String searchDate;
  final DateTime generatedAt;
  final int currentWeek;
  final List<ClassroomWarmupTarget> targets;
  final int unresolved;
}

/// 纯函数计划生成：不做网络、不写缓存，便于单测排序/去重。
class ClassroomWarmupPlanner {
  const ClassroomWarmupPlanner();

  ClassroomWarmupPlan build({
    required List<Course> courses,
    required ClassroomCatalog catalog,
    required DateTime date,
    required int currentWeek,
    ClassroomBuildingResolver resolver = const ClassroomBuildingResolver(),
    DateTime? generatedAt,
  }) {
    final buildingOrder = <String, int>{
      for (var index = 0; index < catalog.buildings.length; index++)
        _buildingKey(catalog.buildings[index]): index,
    };
    final courseNamesByBuilding = <String, Set<String>>{};
    final courseNamesByCampus = <String, Set<String>>{};
    final buildingByKey = <String, ClassroomBuilding>{};
    var unresolved = 0;

    if (currentWeek > 0) {
      for (final course in courses) {
        if (course.dayOfWeek != date.weekday ||
            !course.isActiveInWeek(currentWeek)) {
          continue;
        }
        final keyword = ScheduleConfig.campusKeywordOfCourse(course);
        if (keyword == null) {
          unresolved++;
          continue;
        }
        final campus = catalog.campusForKeyword(keyword);
        if (campus == null) {
          unresolved++;
          continue;
        }
        final building = resolver.resolveCourseLocation(
          location: course.location,
          courseCampus: course.campus,
          campuses: catalog.campuses,
          buildings: catalog.buildings,
        );
        if (building == null) {
          unresolved++;
          continue;
        }
        final key = _buildingKey(building);
        buildingByKey[key] = building;
        courseNamesByBuilding
            .putIfAbsent(key, () => <String>{})
            .add(course.name);
        courseNamesByCampus
            .putIfAbsent(campus.campusNumber, () => <String>{})
            .add(course.name);
      }
    }

    final targets = <ClassroomWarmupTarget>[];
    final included = <String>{};

    final courseBuildings = <ClassroomWarmupTarget>[
      for (final entry in courseNamesByBuilding.entries)
        if (buildingByKey[entry.key] != null &&
            !_isVirtual(buildingByKey[entry.key]!.teachingBuildingName))
          ClassroomWarmupTarget(
            building: buildingByKey[entry.key]!,
            phase: ClassroomWarmupPhase.courseBuildings,
            courseCount: entry.value.length,
            campusCourseCount: 0,
          ),
    ];
    courseBuildings.sort((a, b) {
      final byCount = b.courseCount.compareTo(a.courseCount);
      if (byCount != 0) return byCount;
      return (buildingOrder[_buildingKey(a.building)] ?? 0).compareTo(
        buildingOrder[_buildingKey(b.building)] ?? 0,
      );
    });
    for (final target in courseBuildings) {
      targets.add(target);
      included.add(_buildingKey(target.building));
    }

    final campusNumbers = <String>{
      for (final target in courseBuildings) target.building.campusNumber,
    };
    final sortedCampuses = campusNumbers.toList()
      ..sort((a, b) {
        final byCount = (courseNamesByCampus[b]?.length ?? 0).compareTo(
          courseNamesByCampus[a]?.length ?? 0,
        );
        if (byCount != 0) return byCount;
        return a.compareTo(b);
      });
    for (final campusNumber in sortedCampuses) {
      final campusCourseCount = courseNamesByCampus[campusNumber]?.length ?? 0;
      for (final building in catalog.forCampus(campusNumber)) {
        if (_isVirtual(building.teachingBuildingName)) continue;
        final key = _buildingKey(building);
        if (!included.add(key)) continue;
        targets.add(
          ClassroomWarmupTarget(
            building: building,
            phase: ClassroomWarmupPhase.courseCampuses,
            courseCount: 0,
            campusCourseCount: campusCourseCount,
          ),
        );
      }
    }

    for (final building in catalog.buildings) {
      if (_isVirtual(building.teachingBuildingName)) continue;
      final key = _buildingKey(building);
      if (!included.add(key)) continue;
      targets.add(
        ClassroomWarmupTarget(
          building: building,
          phase: ClassroomWarmupPhase.remaining,
          courseCount: 0,
          campusCourseCount: 0,
        ),
      );
    }

    return ClassroomWarmupPlan(
      searchDate: ClassroomCacheKey.formatDate(date),
      generatedAt: generatedAt ?? DateTime.now(),
      currentWeek: currentWeek,
      targets: List<ClassroomWarmupTarget>.unmodifiable(targets),
      unresolved: unresolved,
    );
  }

  static String _buildingKey(ClassroomBuilding building) {
    final campus = building.campusNumber;
    final number = building.teachingBuildingNumber;
    return '$campus|$number';
  }

  static bool _isVirtual(String name) => name.contains('虚拟');
}
