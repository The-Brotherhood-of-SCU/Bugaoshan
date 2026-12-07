import 'package:bugaoshan/utils/classroom_search_parser.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('ClassroomSearchParser.normalize', () {
    test('全角转半角并大写', () {
      expect(ClassroomSearchParser.normalize('Ａ１０１'), 'A101');
      expect(ClassroomSearchParser.normalize('ａ１０１'), 'A101');
    });

    test('去空格、连接符和无意义标点', () {
      expect(ClassroomSearchParser.normalize('一教 A-101'), '一教A101');
      expect(ClassroomSearchParser.normalize('第一教学楼 A 101'), '第一教学楼A101');
    });

    test('去校区前缀', () {
      expect(ClassroomSearchParser.normalize('四川大学江安校区 一教A101'), '江安一教A101');
    });

    test('核心归一化消除普通/简称楼名差异', () {
      expect(
        ClassroomSearchParser.coreNormalize('基础教学楼A座'),
        ClassroomSearchParser.coreNormalize('基教楼A座'),
      );
    });
  });

  group('ClassroomSearchParser.parse', () {
    test('一教A101 命中江安第一教学楼A座', () {
      final query = ClassroomSearchParser.parse('一教A101');
      expect(query.buildingCanonical, '第一教学楼A座');
      expect(query.campusKeyword, '江安');
      expect(query.roomQuery, 'A101');
      expect(query.isRoomOnly, isFalse);
    });

    test('第一教学楼A101 / 启明楼A101 与一教A101 同规范', () {
      for (final raw in ['第一教学楼A101', '启明楼A101']) {
        final query = ClassroomSearchParser.parse(raw);
        expect(query.buildingCanonical, '第一教学楼A座', reason: raw);
        expect(query.roomQuery, 'A101', reason: raw);
      }
    });

    test('带空格的 一教 A 101 也能解析', () {
      final query = ClassroomSearchParser.parse('一教 A 101');
      expect(query.buildingCanonical, '第一教学楼A座');
      expect(query.roomQuery, 'A101');
    });

    test('综C407 保留座号', () {
      final query = ClassroomSearchParser.parse('综C407');
      expect(query.matchedPattern, '综C');
      expect(query.roomQuery, 'C407');
    });

    test('纯房号搜索', () {
      final query = ClassroomSearchParser.parse('A101');
      expect(query.isRoomOnly, isTrue);
      expect(query.roomQuery, 'A101');
      expect(query.isTooShort, isFalse);
    });

    test('少于两个有效字符视为过短', () {
      expect(ClassroomSearchParser.parse('A').isTooShort, isTrue);
      expect(ClassroomSearchParser.parse('').isTooShort, isTrue);
    });

    test('只输入楼栋时房间关键词为空', () {
      final query = ClassroomSearchParser.parse('一教A');
      expect(query.buildingCanonical, '第一教学楼A座');
      expect(query.roomQuery, isEmpty);
    });
  });
}
