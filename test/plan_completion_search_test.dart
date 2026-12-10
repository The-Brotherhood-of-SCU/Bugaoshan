import 'package:bugaoshan/pages/campus/plan_completion/plan_completion_search.dart';
import 'package:bugaoshan/scu_backend/zhjw/models/plan_completion.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('searchPlanCompletionNodes', () {
    test('空白查询不返回任何结果', () {
      final plans = [_plan('p1', _sampleNodes())];

      expect(searchPlanCompletionNodes(plans: plans, query: ''), isEmpty);
      expect(searchPlanCompletionNodes(plans: plans, query: '   '), isEmpty);
    });

    test('按课程名关键词命中，并给出自上而下的层级路径', () {
      final hits = searchPlanCompletionNodes(
        plans: [_plan('p1', _sampleNodes())],
        query: '高等数学',
      );

      expect(hits, hasLength(1));
      expect(hits.single.displayName, '高等数学');
      expect(hits.single.breadcrumb, '公共基础课 › 必修');
      expect(hits.single.ancestorIds, ['m1', 'm2']);
      expect(hits.single.depth, 2);
      expect(hits.single.planIndex, 0);
    });

    test('多个关键词按 AND 匹配', () {
      final plans = [_plan('p1', _sampleNodes())];

      expect(
        searchPlanCompletionNodes(plans: plans, query: '高等 数学'),
        hasLength(1),
      );
      // 两个关键词分属不同课程，不应命中
      expect(searchPlanCompletionNodes(plans: plans, query: '高等 物理'), isEmpty);
    });

    test('课程代码可被搜索', () {
      final hits = searchPlanCompletionNodes(
        plans: [_plan('p1', _sampleNodes())],
        query: '304475020',
      );

      expect(hits, hasLength(1));
      expect(hits.single.displayName, '高等数学');
    });

    test('模块名可被搜索，用于定位分类本身', () {
      final hits = searchPlanCompletionNodes(
        plans: [_plan('p1', _sampleNodes())],
        query: '学科基础课',
      );

      expect(hits.map((h) => h.displayName), ['学科基础课']);
      expect(hits.single.ancestorIds, isEmpty);
    });

    test('大小写不敏感', () {
      final hits = searchPlanCompletionNodes(
        plans: [_plan('p1', _sampleNodes())],
        query: 'data',
      );

      expect(hits.map((h) => h.displayName), ['Data Structure']);
    });

    test('课程排在模块之前，同层按原顺序', () {
      final hits = searchPlanCompletionNodes(
        plans: [_plan('p1', _sampleNodes())],
        query: '基础课',
      );

      // '学科基础课' 与 '公共基础课' 都是模块，按原节点顺序
      expect(hits.map((h) => h.displayName), ['公共基础课', '学科基础课']);
      expect(hits.every((h) => !h.isCourse), isTrue);
    });

    test('多方案命中时记录方案索引，并按方案顺序排列', () {
      final plans = [_plan('p1', _sampleNodes()), _plan('p2', _sampleNodes())];

      final hits = searchPlanCompletionNodes(plans: plans, query: '高等数学');

      expect(hits, hasLength(2));
      expect(hits.map((h) => h.planIndex), [0, 1]);
    });

    test('父子互指时不会死循环', () {
      final nodes = [
        PlanCompletionNode.fromJson(
          _categoryJson(id: 'a', pId: 'b', name: 'A'),
        ),
        PlanCompletionNode.fromJson(
          _categoryJson(id: 'b', pId: 'a', name: 'B'),
        ),
        PlanCompletionNode.fromJson(
          _courseJson(id: 'c1', pId: 'a', name: '高等数学'),
        ),
      ];

      final hits = searchPlanCompletionNodes(
        plans: [_plan('p1', nodes)],
        query: '高等数学',
      );

      expect(hits, hasLength(1));
      expect(hits.single.ancestorIds.length, lessThanOrEqualTo(32));
    });
  });
}

PlanCompletionPlan _plan(String id, List<PlanCompletionNode> nodes) =>
    PlanCompletionPlan(id: id, name: id, nodes: nodes);

List<PlanCompletionNode> _sampleNodes() => [
  PlanCompletionNode.fromJson(
    _categoryJson(id: 'm1', pId: '-1', name: '公共基础课(最低修读学分:25)'),
  ),
  PlanCompletionNode.fromJson(_categoryJson(id: 'm2', pId: 'm1', name: '必修')),
  PlanCompletionNode.fromJson(
    _courseJson(
      id: 'c1',
      pId: 'm2',
      name: '高等数学',
      code: '304475020',
      credits: '4',
      term: '2023-2024学年秋',
      gradeInfo: '(必修,90.0(20240107))',
    ),
  ),
  PlanCompletionNode.fromJson(
    _categoryJson(id: 'm3', pId: '-1', name: '学科基础课(最低修读学分:30)'),
  ),
  PlanCompletionNode.fromJson(
    _courseJson(
      id: 'c2',
      pId: 'm3',
      name: '大学物理',
      code: '201010010',
      credits: '3',
      term: '2023-2024学年秋',
    ),
  ),
  PlanCompletionNode.fromJson(
    _courseJson(
      id: 'c3',
      pId: 'm3',
      name: 'Data Structure',
      code: '304112020',
      credits: '3',
      term: '2024-2025学年秋',
    ),
  ),
];

Map<String, dynamic> _categoryJson({
  required String id,
  required String pId,
  required String name,
}) => {
  'id': id,
  'pId': pId,
  'flagId': id,
  'flagType': '001',
  'name': name,
  'sfwc': '否',
  'yxxf': '0',
  'zsxf': '10',
};

Map<String, dynamic> _courseJson({
  required String id,
  required String pId,
  required String name,
  String code = '000000000',
  String credits = '2',
  String term = '2023-2024学年秋',
  String gradeInfo = '',
}) => {
  'id': id,
  'pId': pId,
  'flagId': id,
  'flagType': 'kch',
  'name': '[$code]$name[$credits学分,$term]$gradeInfo',
  'sfwc': '否',
  'yxxf': '0',
  'zsxf': credits,
};
