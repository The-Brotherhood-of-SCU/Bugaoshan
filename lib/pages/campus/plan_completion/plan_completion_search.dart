import 'package:bugaoshan/scu_backend/zhjw/models/plan_completion.dart';

/// 培养方案搜索命中的一条记录。
///
/// 除了节点本身，还携带定位所需的信息：
/// - [planIndex]：命中节点所属方案（多方案用户跨方案搜索时需要切页）；
/// - [ancestorIds]：从根模块到父节点的 ID 链，用于把沿途折叠的模块展开；
/// - [ancestorNames]：对应的展示名称，拼成 `公共基础课 › 必修` 的路径，
///   这正是「不确定分类的课程找来找去」最缺的信息。
class PlanCompletionSearchHit {
  const PlanCompletionSearchHit({
    required this.planIndex,
    required this.node,
    required this.ancestorIds,
    required this.ancestorNames,
    required this.order,
  });

  final int planIndex;
  final PlanCompletionNode node;

  /// 从根模块到父节点（不含自身）的节点 ID，自上而下。
  final List<String> ancestorIds;

  /// 与 [ancestorIds] 一一对应的展示名称。
  final List<String> ancestorNames;

  /// 节点在原方案节点列表中的下标，用于同级排序保持原始顺序。
  final int order;

  /// 距根模块的层级深度（根模块为 0）。
  int get depth => ancestorIds.length;

  /// 层级路径，如 `公共基础课 › 必修`；命中根模块时为空串。
  String get breadcrumb => ancestorNames.join(' › ');

  /// 命中项的展示名称：课程优先用课程名（剥掉代码、学分、成绩等括号信息），
  /// 分类模块用剥掉括号说明后的名称。
  String get displayName {
    if (!node.isCourse) return node.categoryDisplayName;
    return node.courseName.isNotEmpty ? node.courseName : node.name;
  }

  bool get isCourse => node.isCourse;
}

final _whitespaceRegExp = RegExp(r'\s+');

/// 在所有培养方案中搜索节点名称。
///
/// 匹配口径：
/// - 关键词按空白切分，全部命中才算匹配（如 `高数 必修` 只匹配同时含两者的条目），
///   避免多词时被 OR 匹配淹掉；
/// - 大小写不敏感；
/// - 课程用课程名 + 课程代码做匹配串，分类模块用剥掉括号说明后的名称，
///   所以搜索「必修」「公共基础课」也能定位到模块本身。
///
/// 排序：按方案顺序 → 课程在前模块在后 → 层级浅的在前 → 原方案顺序。
/// 课程排前是因为用户搜索的绝大多数是课程，模块只是顺路的定位线索。
List<PlanCompletionSearchHit> searchPlanCompletionNodes({
  required List<PlanCompletionPlan> plans,
  required String query,
}) {
  final tokens = query
      .toLowerCase()
      .split(_whitespaceRegExp)
      .where((token) => token.isNotEmpty)
      .toList();
  if (tokens.isEmpty) return const [];

  final hits = <PlanCompletionSearchHit>[];
  for (var planIndex = 0; planIndex < plans.length; planIndex++) {
    final nodes = plans[planIndex].nodes;
    final byId = {for (final node in nodes) node.id: node};
    for (var i = 0; i < nodes.length; i++) {
      final node = nodes[i];
      final haystack = _searchableText(node).toLowerCase();
      if (!tokens.every((token) => haystack.contains(token))) continue;
      final chain = _ancestorChain(node, byId);
      hits.add(
        PlanCompletionSearchHit(
          planIndex: planIndex,
          node: node,
          ancestorIds: chain.ids,
          ancestorNames: chain.names,
          order: i,
        ),
      );
    }
  }

  hits.sort((a, b) {
    if (a.planIndex != b.planIndex) return a.planIndex - b.planIndex;
    if (a.isCourse != b.isCourse) return a.isCourse ? -1 : 1;
    if (a.depth != b.depth) return a.depth - b.depth;
    return a.order - b.order;
  });
  return hits;
}

String _searchableText(PlanCompletionNode node) {
  if (!node.isCourse) return node.categoryDisplayName;
  final name = node.courseName.isNotEmpty ? node.courseName : node.name;
  return node.courseCode.isEmpty ? name : '$name ${node.courseCode}';
}

class _AncestorChain {
  const _AncestorChain(this.ids, this.names);

  final List<String> ids;
  final List<String> names;
}

/// 沿 `pId` 上行到根（`pId == '-1'` 或查不到父节点为止），并反转成自上而下。
/// 设 32 层上限：服务端数据异常（父子互指）时不至于死循环。
_AncestorChain _ancestorChain(
  PlanCompletionNode node,
  Map<String, PlanCompletionNode> byId,
) {
  final ids = <String>[];
  final names = <String>[];
  var current = byId[node.pId];

  for (var guard = 0; current != null && guard < 32; guard++) {
    ids.add(current.id);
    names.add(current.isCourse ? current.name : current.categoryDisplayName);
    if (current.pId == '-1' || current.pId.isEmpty) break;
    current = byId[current.pId];
  }

  return _AncestorChain(ids.reversed.toList(), names.reversed.toList());
}
