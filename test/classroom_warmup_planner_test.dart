import 'dart:convert';
import 'dart:io';

import 'package:bugaoshan/models/course.dart';
import 'package:bugaoshan/scu_backend/zhjw/models/classroom_model.dart';
import 'package:bugaoshan/services/classroom/classroom_catalog_service.dart';
import 'package:bugaoshan/services/classroom/classroom_warmup_planner.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late ClassroomCatalog catalog;

  setUpAll(() {
    final raw = jsonDecode(
      File('test/data/classroom_index_sample.json').readAsStringSync(),
    ) as Map<String, dynamic>;
    catalog = ClassroomCatalog(
      campuses: <ClassroomCampus>[
        for (final item in raw['campuses'] as List)
          ClassroomCampus.fromJson(item as Map<String, dynamic>),
      ],
      buildings: <ClassroomBuilding>[
        for (final item in raw['buildings'] as List)
          ClassroomBuilding.fromJson(item as Map<String, dynamic>),
      ],
      loaded: true,
    );
  });

  final date = DateTime(2026, 12, 7);
  final day = date.weekday;

  Course course({
    required String name,
    required String location,
    String campus = '江安',
  }) {
    return Course(
      name: name,
      teacher: '老师',
      location: location,
      campus: campus,
      startWeek: 1,
      endWeek: 16,
      dayOfWeek: day,
      startSection: 1,
      endSection: 2,
      colorValue: 0xff000000,
    );
  }

  test('阶段 1 课表楼栋按当天课程数降序且同楼去重', () {
    final plan = const ClassroomWarmupPlanner().build(
      courses: <Course>[
        course(name: '高数', location: '一教A座 A412'),
        course(name: '高数', location: '一教A座 A413'),
        course(name: '英语', location: '综合楼C座 C504'),
      ],
      catalog: catalog,
      date: date,
      currentWeek: 15,
    );
    final phase1 = plan.targets
        .where((target) => target.phase == ClassroomWarmupPhase.courseBuildings)
        .toList();
    expect(phase1.map((target) => target.building.teachingBuildingNumber), [
      '301',
      '306',
    ]);
    expect(phase1.first.courseCount, 1);
    expect(plan.targets, hasLength(110));
  });

  test('阶段 2 覆盖课表校区其余楼栋，阶段 3 覆盖剩余校区', () {
    final plan = const ClassroomWarmupPlanner().build(
      courses: <Course>[course(name: '高数', location: '一教A座 A412')],
      catalog: catalog,
      date: date,
      currentWeek: 15,
    );
    final phases = plan.targets.map((target) => target.phase).toList();
    final lastPhase1 = phases.lastIndexOf(ClassroomWarmupPhase.courseBuildings);
    final firstPhase2 = phases.indexOf(ClassroomWarmupPhase.courseCampuses);
    final firstPhase3 = phases.indexOf(ClassroomWarmupPhase.remaining);
    expect(firstPhase2, greaterThan(lastPhase1));
    expect(firstPhase3, greaterThan(firstPhase2));
    expect(
      plan.targets
          .where(
            (target) => target.phase == ClassroomWarmupPhase.courseCampuses,
          )
          .every((target) => target.building.campusNumber == '03'),
      isTrue,
    );
    expect(
      plan.targets
          .where((target) => target.phase == ClassroomWarmupPhase.remaining)
          .any((target) => target.building.campusNumber == '03'),
      isFalse,
    );
    expect(
      plan.targets
          .map((target) => target.building.teachingBuildingNumber)
          .toSet(),
      hasLength(plan.targets.length),
    );
    expect(
      plan.targets.any(
        (target) => target.building.teachingBuildingName.contains('虚拟'),
      ),
      isFalse,
    );
  });

  test('未解析地点只累计 unresolved，不阻塞其他任务', () {
    final plan = const ClassroomWarmupPlanner().build(
      courses: <Course>[
        course(name: '数学', location: '二教A101'),
        course(name: '英语', location: '综合楼C座 C504'),
      ],
      catalog: catalog,
      date: date,
      currentWeek: 15,
    );
    expect(plan.unresolved, 1);
    expect(
      plan.targets
          .where(
            (target) => target.phase == ClassroomWarmupPhase.courseBuildings,
          )
          .single
          .building
          .teachingBuildingNumber,
      '306',
    );
  });

  test('周末/非当天课程不进入阶段 1', () {
    final plan = const ClassroomWarmupPlanner().build(
      courses: <Course>[course(name: '高数', location: '一教A座 A412')],
      catalog: catalog,
      date: DateTime(2026, 12, 8),
      currentWeek: 15,
    );
    expect(
      plan.targets.where(
        (target) => target.phase == ClassroomWarmupPhase.courseBuildings,
      ),
      isEmpty,
    );
  });
}
