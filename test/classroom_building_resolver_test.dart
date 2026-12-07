import 'dart:convert';
import 'dart:io';

import 'package:bugaoshan/scu_backend/zhjw/models/classroom_model.dart';
import 'package:bugaoshan/services/classroom/classroom_building_resolver.dart';
import 'package:bugaoshan/utils/classroom_search_parser.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late List<ClassroomCampus> campuses;
  late List<ClassroomBuilding> buildings;
  const resolver = ClassroomBuildingResolver();

  setUpAll(() {
    final raw = jsonDecode(
      File('test/data/classroom_index_sample.json').readAsStringSync(),
    ) as Map<String, dynamic>;
    campuses = <ClassroomCampus>[
      for (final item in raw['campuses'] as List)
        ClassroomCampus.fromJson(item as Map<String, dynamic>),
    ];
    buildings = <ClassroomBuilding>[
      for (final item in raw['buildings'] as List)
        ClassroomBuilding.fromJson(item as Map<String, dynamic>),
    ];
  });

  String campusNumber(String name) =>
      campuses.firstWhere((campus) => campus.campusName == name).campusNumber;

  ClassroomBuildingMatch resolve(String raw, String campusName) {
    final query = ClassroomSearchParser.parse(raw);
    return resolver.resolve(
      query: query,
      campusNumber: campusNumber(campusName),
      campusBuildings: <ClassroomBuilding>[
        for (final building in buildings)
          if (building.campusNumber == campusNumber(campusName)) building,
      ],
    );
  }

  group('ClassroomBuildingResolver.resolve', () {
    test('一教A101 / 第一教学楼A101 / 启明楼A101 都命中 301', () {
      for (final raw in ['一教A101', '第一教学楼A101', '启明楼A101']) {
        final match = resolve(raw, '江安');
        expect(match.isUnique, isTrue, reason: raw);
        expect(match.matches.single.teachingBuildingNumber, '301', reason: raw);
        expect(match.roomQuery, 'A101', reason: raw);
      }
    });

    test('综合楼/易明楼座号命中 306', () {
      for (final raw in ['综C407', '综合楼C407', '易明楼C407']) {
        final match = resolve(raw, '江安');
        expect(match.matches.single.teachingBuildingNumber, '306', reason: raw);
        expect(match.roomQuery, 'C407', reason: raw);
      }
    });

    test('二基楼B203 命中 334', () {
      final match = resolve('二基楼B203', '江安');
      expect(match.matches.single.teachingBuildingNumber, '334');
      expect(match.roomQuery, 'B203');
    });

    test('灾后C101 按座号消歧到 C 区 350', () {
      final match = resolve('灾后C101', '江安');
      expect(match.matches.single.teachingBuildingNumber, '350');
    });

    test('望江 基A101 / 基教楼A101 / 启秀楼A101 都命中 104', () {
      for (final raw in ['基A101', '基教楼A101', '启秀楼A101']) {
        final match = resolve(raw, '望江');
        expect(match.matches.single.teachingBuildingNumber, '104', reason: raw);
      }
    });

    test('华西 八教101 / 九教101 命中真实楼栋', () {
      expect(
        resolve('八教101', '华西').matches.single.teachingBuildingNumber,
        '208',
      );
      expect(
        resolve('九教101', '华西').matches.single.teachingBuildingNumber,
        '209',
      );
    });

    test('一教101 多栋命中时返回 A-D 全部楼栋', () {
      final match = resolve('一教101', '江安');
      expect(match.kind, ClassroomBuildingMatchKind.ambiguous);
      expect(match.matches.map((b) => b.teachingBuildingNumber).toSet(), {
        '301',
        '302',
        '303',
        '304',
      });
      expect(match.roomQuery, '101');
    });

    test('真实目录不存在的二教返回 none 且带候选', () {
      final match = resolve('二教101', '江安');
      expect(match.kind, ClassroomBuildingMatchKind.none);
      expect(match.matches, isEmpty);
      expect(match.candidates, isNotEmpty);
    });

    test('望江 一教A101 回退到直接楼名匹配一教', () {
      final match = resolve('一教A101', '望江');
      expect(match.matches.single.teachingBuildingNumber, '101');
    });
  });

  group('ClassroomBuildingResolver.resolveCourseLocation', () {
    test('一教A座 A412 解析为 301', () {
      final building = resolver.resolveCourseLocation(
        location: '一教A座 A412',
        courseCampus: '江安',
        campuses: campuses,
        buildings: buildings,
      );
      expect(building?.teachingBuildingNumber, '301');
    });

    test('综合楼C座 C504 解析为 306', () {
      final building = resolver.resolveCourseLocation(
        location: '综合楼C座 C504',
        courseCampus: '江安',
        campuses: campuses,
        buildings: buildings,
      );
      expect(building?.teachingBuildingNumber, '306');
    });

    test('真实目录不存在的二教解析失败（不猜）', () {
      final building = resolver.resolveCourseLocation(
        location: '二教A101',
        courseCampus: '江安',
        campuses: campuses,
        buildings: buildings,
      );
      expect(building, isNull);
    });
  });
}
