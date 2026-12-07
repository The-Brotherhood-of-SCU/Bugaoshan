import 'package:bugaoshan/utils/calendar_location_mapper.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('CalendarLocationMapper.buildingAliases', () {
    test('暴露结构化别名且覆盖三校区', () {
      final aliases = CalendarLocationMapper.buildingAliases;
      expect(aliases, isNotEmpty);
      expect(
        aliases.map((a) => a.campusKeyword).toSet(),
        containsAll(['江安', '望江', '华西']),
      );
    });

    test('一教A 条目含启明楼与第一教学楼写法', () {
      final entry = CalendarLocationMapper.buildingAliases.firstWhere(
        (alias) =>
            alias.campusKeyword == '江安' && alias.canonicalName == '第一教学楼A座',
      );
      expect(entry.matchPatterns, containsAll(['一教A', '第一教学楼A', '启明楼A']));
    });
  });
}
