import 'dart:async';

import 'package:flutter/material.dart';
import 'package:bugaoshan/injection/injector.dart';
import 'package:bugaoshan/l10n/app_localizations.dart';
import 'package:bugaoshan/pages/campus/plan_completion/plan_completion_search.dart';
import 'package:bugaoshan/scu_backend/zhjw/models/plan_completion.dart';
import 'package:bugaoshan/providers/plan_completion_provider.dart';
import 'package:bugaoshan/providers/scu_auth_provider.dart';
import 'package:bugaoshan/services/course_teacher_index.dart';
import 'package:bugaoshan/widgets/common/loading_widgets.dart';
import 'package:bugaoshan/widgets/common/login_required_widget.dart';
import 'package:bugaoshan/widgets/common/retryable_error_widget.dart';
import 'package:bugaoshan/widgets/common/styled_card.dart';
import 'package:bugaoshan/theme_shape.dart';
import 'package:bugaoshan/utils/system_insets.dart';

class PlanCompletionPage extends StatefulWidget {
  const PlanCompletionPage({
    super.key,
    @visibleForTesting this.initialTeacherIndex,
  });

  @visibleForTesting
  final CourseTeacherIndex? initialTeacherIndex;

  @override
  State<PlanCompletionPage> createState() => _PlanCompletionPageState();
}

class _PlanCompletionPageState extends State<PlanCompletionPage> {
  late final PlanCompletionProvider _provider;
  late final CourseTeacherIndexController _teacherIndexController;

  final TextEditingController _searchController = TextEditingController();
  final PageController _pageController = PageController();

  /// 各折叠模块的展开控制器，键为 `方案索引:节点ID`。
  ///
  /// 用外部控制器而非 `initiallyExpanded`：后者只在首次构建时生效，而搜索
  /// 定位要求「把已折叠、甚至尚未构建的祖先模块设为展开」。`expand()` 在
  /// 组件构建前调用同样有效——`Expansible` 初始化时直接读 `controller.isExpanded`，
  /// 于是未构建的子树会以展开态一次性成型，省掉展开动画带来的定位时序问题。
  final Map<String, ExpansibleController> _tileControllers = {};

  /// 各节点的滚动锚点，键与 [_tileControllers] 同构（`方案索引:节点ID`）。
  ///
  /// 常驻而非「命中时才挂 GlobalKey」：key 在 null 与 GlobalKey 之间切换会被
  /// 判定为不同 element，命中模块的整棵子树都要重建——高亮淡出动画因此失效，
  /// 2 秒后还要白重建一次。
  final Map<String, GlobalKey> _nodeKeys = {};
  String? _locatedNodeId;
  int? _locatedPlanIndex;
  Timer? _locatedTimer;

  bool _searchActive = false;
  String _searchQuery = '';

  /// 进入搜索前的方案索引。
  ///
  /// 搜索态下 PageView 被搜索面板替换而卸载，返回树视图时 PageController 从
  /// 第 0 页重新开始（首帧还会触发 onPageChanged 把 provider 也带回 0）。
  /// 不显式恢复的话，多方案用户查完一次就丢了当前位置。
  int? _planIndexBeforeSearch;

  @override
  void initState() {
    super.initState();
    _provider = getIt<PlanCompletionProvider>();
    _teacherIndexController = CourseTeacherIndexController(
      initialIndex: widget.initialTeacherIndex,
    );
    _provider.addListener(_onProviderUpdate);
    _provider.fetchPlanCompletion();
  }

  static final _passedIconRegExp = RegExp(r'fa-smile-o.*green');
  static final _passedCoursesRegExp = RegExp(r'已及格课程门数:(\d+)');
  static final _uncompletedCoursesRegExp = RegExp(r'必修课未修读:(\d+)');

  @override
  void dispose() {
    _locatedTimer?.cancel();
    for (final controller in _tileControllers.values) {
      controller.dispose();
    }
    _pageController.dispose();
    _searchController.dispose();
    _teacherIndexController.dispose();
    _provider.removeListener(_onProviderUpdate);
    super.dispose();
  }

  void _onProviderUpdate() {
    if (!mounted) return;
    final error = _provider.error;

    // 有缓存时刷新失败，provider 保留旧数据并置 state=loaded、error≠null；
    // 若不提示，用户无法得知看到的是过期缓存。教师索引不在这里刷新，
    // 它只依赖课表数据库，培养方案数据变化与之无关。
    if (_provider.state == PlanCompletionLoadState.loaded && error != null) {
      final l10n = AppLocalizations.of(context)!;
      final message = switch (error) {
        LoadErrorType.rateLimited => l10n.planCompletionRateLimited,
        LoadErrorType.sessionExpired => l10n.sessionExpired,
        LoadErrorType.undergradOnly => l10n.undergradDataOnly,
        _ => l10n.gradesRefreshFailed,
      };
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(message), duration: const Duration(seconds: 3)),
      );
    }
  }

  static String _nodeKeyOf(int planIndex, String nodeId) =>
      '$planIndex:$nodeId';

  ExpansibleController _controllerFor(int planIndex, String nodeId) =>
      _tileControllers.putIfAbsent(
        _nodeKeyOf(planIndex, nodeId),
        ExpansibleController.new,
      );

  GlobalKey _anchorFor(int planIndex, String nodeId) =>
      _nodeKeys.putIfAbsent(_nodeKeyOf(planIndex, nodeId), GlobalKey.new);

  void _openSearch() {
    _planIndexBeforeSearch = _provider.currentPlanIndex;
    setState(() {
      _searchActive = true;
      _searchQuery = '';
    });
    _searchController.clear();
  }

  void _closeSearch() => unawaited(_exitSearch());

  /// 退出搜索态并切回 [planIndex]（缺省为进入搜索时的方案页）。
  Future<void> _exitSearch({int? planIndex}) async {
    // 搜索期间数据可能被刷新/清空而缩容，恢复时按当前方案数夹一下。
    final planCount = _provider.plans.length;
    final target =
        (planIndex ?? _planIndexBeforeSearch ?? _provider.currentPlanIndex)
            .clamp(0, planCount > 0 ? planCount - 1 : 0);
    _planIndexBeforeSearch = null;

    setState(() {
      _searchActive = false;
      _searchQuery = '';
    });
    _searchController.clear();
    FocusScope.of(context).unfocus();

    // 先改 provider（顶部方案名/页码跟上），再等树视图恢复后的首帧——
    // PageView 这时才重新挂载、PageController 才有 client，此时跳页才不是空操作。
    _provider.selectPlan(target);
    await WidgetsBinding.instance.endOfFrame;
    if (!mounted) return;
    if (_pageController.hasClients &&
        (_pageController.page?.round() ?? target) != target) {
      _pageController.jumpToPage(target);
    }
  }

  /// 定位到某条搜索结果：展开沿途模块 → 必要时切换方案 → 滚动并高亮。
  Future<void> _locate(PlanCompletionSearchHit hit) async {
    if (hit.planIndex >= _provider.plans.length) return;

    // 先展开祖先再重建：尚未构建过的祖先在构建时即读到展开状态。
    for (final ancestorId in hit.ancestorIds) {
      _controllerFor(hit.planIndex, ancestorId).expand();
    }

    _locatedTimer?.cancel();
    _locatedTimer = null;
    setState(() {
      _locatedPlanIndex = hit.planIndex;
      _locatedNodeId = hit.node.id;
    });

    await _exitSearch(planIndex: hit.planIndex);
    if (!mounted) return;

    // 已构建的模块展开动画约 200ms，等布局稳定后再滚动，
    // 否则会按动画中途的旧偏移量滚到错误位置。
    await Future<void>.delayed(const Duration(milliseconds: 260));
    if (!mounted) return;
    final targetContext =
        _nodeKeys[_nodeKeyOf(hit.planIndex, hit.node.id)]?.currentContext;
    if (targetContext != null && targetContext.mounted) {
      await Scrollable.ensureVisible(
        targetContext,
        alignment: 0.35,
        duration: const Duration(milliseconds: 300),
        curve: Curves.easeOutCubic,
      );
    }
    if (!mounted) return;

    _locatedTimer = Timer(const Duration(seconds: 2), () {
      if (!mounted) return;
      setState(() {
        _locatedNodeId = null;
        _locatedPlanIndex = null;
      });
    });
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;

    return PopScope(
      // 搜索态下返回键先退出搜索，而不是直接退出页面。
      canPop: !_searchActive,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && _searchActive) _closeSearch();
      },
      child: Scaffold(
        appBar: AppBar(
          title: _searchActive
              ? TextField(
                  controller: _searchController,
                  autofocus: true,
                  textInputAction: TextInputAction.search,
                  style: Theme.of(context).textTheme.bodyLarge,
                  decoration: InputDecoration(
                    hintText: l10n.planCompletionSearchHint,
                    border: InputBorder.none,
                    isDense: true,
                  ),
                  onChanged: (value) => setState(() => _searchQuery = value),
                )
              : Text(l10n.planCompletion),
          actions: [
            if (_searchActive)
              IconButton(
                tooltip: MaterialLocalizations.of(context).closeButtonTooltip,
                icon: const Icon(Icons.close),
                onPressed: _closeSearch,
              )
            else ...[
              ListenableBuilder(
                listenable: _provider,
                builder: (context, _) {
                  final loading =
                      _provider.state == PlanCompletionLoadState.loading;
                  return Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      // 数据未加载完时没有可搜的内容，直接不显示入口。
                      if (_provider.state == PlanCompletionLoadState.loaded)
                        IconButton(
                          tooltip: l10n.planCompletionSearchHint,
                          icon: const Icon(Icons.search),
                          onPressed: _openSearch,
                        ),
                      IconButton(
                        icon: loading
                            ? const SizedBox(
                                width: 20,
                                height: 20,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                ),
                              )
                            : const Icon(Icons.refresh),
                        onPressed: loading
                            ? null
                            : () {
                                _teacherIndexController.retryIfNeeded();
                                _provider.fetchPlanCompletion(
                                  forceRefresh: true,
                                );
                              },
                      ),
                    ],
                  );
                },
              ),
            ],
          ],
        ),
        body: ListenableBuilder(
          listenable: Listenable.merge([
            getIt<ScuAuthProvider>(),
            _provider,
            _teacherIndexController,
          ]),
          builder: (context, _) {
            final auth = getIt<ScuAuthProvider>();
            if (!auth.isLoggedIn) {
              if (auth.isAutoLoggingIn) {
                return const AutoLoginLoadingWidget();
              }
              return const LoginRequiredWidget();
            }
            return _searchActive
                ? _buildSearchView(context)
                : _buildContent(context);
          },
        ),
      ),
    );
  }

  Widget _buildContent(BuildContext context) {
    return switch (_provider.state) {
      PlanCompletionLoadState.idle || PlanCompletionLoadState.loading =>
        const Center(child: CircularProgressIndicator()),
      PlanCompletionLoadState.error => RetryableErrorWidget(
        errorType: _provider.error!,
        onRetry: () {
          _teacherIndexController.retryIfNeeded();
          _provider.fetchPlanCompletion();
        },
        iconSize: 56,
      ),
      PlanCompletionLoadState.loaded => _buildTree(context),
    };
  }

  Widget _buildTree(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final plans = _provider.plans;

    if (plans.isEmpty) {
      return Center(
        child: Text(
          l10n.planCompletionNoData,
          style: Theme.of(context).textTheme.bodyLarge
              ?.copyWith(color: Theme.of(context).colorScheme.onSurfaceVariant),
        ),
      );
    }

    final index = _provider.currentPlanIndex;
    final name = plans[index].name;
    final showCount = plans.length > 1;

    // 顶部方案名指示栏 + PageView 承载各方案内容：
    // - 单方案：只有一页，无法左右滑动（滑动不反应）；
    // - 多方案：左右滑动切换，顶部指示栏跟随更新。
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              // 多方案时才提示可滑动，单方案不误导。
              if (showCount) ...[
                Icon(
                  Icons.swipe,
                  size: 16,
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                ),
                const SizedBox(width: 6),
              ],
              Flexible(
                child: Text(
                  name.isNotEmpty ? name : l10n.planCompletionPlanFallback,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.titleSmall,
                ),
              ),
              if (showCount) ...[
                const SizedBox(width: 6),
                Text(
                  '${index + 1}/${plans.length}',
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
            ],
          ),
        ),
        Expanded(
          child: PageView.builder(
            // 方案数量变化（如刷新后多方案缩容为单方案）时强制重建 PageView，
            // 使视口回到第 0 页——否则内部页面位置仍停在旧索引，
            // 而 Provider 的 currentPlanIndex 已被重置为 0，两者失配导致空白。
            key: ValueKey(plans.length),
            controller: _pageController,
            itemCount: plans.length,
            // 跟随内容而非跳页动画，左右滑动切换方案。
            onPageChanged: (index) => _provider.selectPlan(index),
            itemBuilder: (context, index) =>
                _buildPlanPage(context, plans[index], index),
          ),
        ),
      ],
    );
  }

  /// 渲染单份方案的内容（摘要卡 + 根模块树）。
  Widget _buildPlanPage(
    BuildContext context,
    PlanCompletionPlan plan,
    int planIndex,
  ) {
    final l10n = AppLocalizations.of(context)!;
    final nodes = plan.nodes;
    final rootNodes = nodes.where((n) => n.pId == '-1').toList();

    if (rootNodes.isEmpty) {
      return Center(
        child: Text(
          l10n.planCompletionNoData,
          style: Theme.of(context).textTheme.bodyLarge
              ?.copyWith(color: Theme.of(context).colorScheme.onSurfaceVariant),
        ),
      );
    }

    // Build summary card
    final stats = computeSummaryStats(nodes);

    // 用 SingleChildScrollView 而非 ListView：搜索定位依赖
    // `Scrollable.ensureVisible` 拿到目标行的 RenderObject，而 ListView 的懒构建
    // 会让视口外的模块（尤其是不在当前屏的根模块）根本没有 element，
    // 定位就无从下手。代价只是所有根模块卡片都会被构建——它们的子节点在折叠
    // 状态下依旧不会展开构建，量级与原来同屏渲染时相当。
    return SingleChildScrollView(
      padding: withSystemBottomInset(context, const EdgeInsets.all(16)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _buildSummaryCard(
            context,
            l10n,
            stats.totalEarned,
            stats.completedCount,
            stats.moduleCount,
          ),
          const SizedBox(height: 16),
          ...rootNodes.map(
            (node) => _buildCategoryTile(context, planIndex, nodes, node, 0),
          ),
        ],
      ),
    );
  }

  /// 搜索结果面板：输入关键词时列出命中的课程/模块及其层级路径，
  /// 点击即跳回下方方案的具体位置。
  Widget _buildSearchView(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);

    if (_searchQuery.trim().isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Text(
            l10n.planCompletionSearchTip,
            textAlign: TextAlign.center,
            style: theme.textTheme.bodyMedium?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        ),
      );
    }

    final hits = searchPlanCompletionNodes(
      plans: _provider.plans,
      query: _searchQuery,
    );
    if (hits.isEmpty) {
      return Center(
        child: Text(
          l10n.planCompletionSearchEmpty,
          style: theme.textTheme.bodyLarge?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
      );
    }

    final showPlanName = _provider.plans.length > 1;
    return ListView.builder(
      padding: withSystemBottomInset(
        context,
        const EdgeInsets.symmetric(vertical: 8),
      ),
      itemCount: hits.length,
      itemBuilder: (context, index) {
        final hit = hits[index];
        final planName = _provider.plans[hit.planIndex].name;
        final path = [
          if (showPlanName)
            planName.isNotEmpty ? planName : l10n.planCompletionPlanFallback,
          if (hit.breadcrumb.isNotEmpty) hit.breadcrumb,
        ].join(' › ');
        final detail = hit.isCourse ? _courseDetailText(hit.node, l10n) : '';

        return ListTile(
          leading: Icon(
            hit.isCourse ? Icons.menu_book_outlined : Icons.folder_outlined,
            size: 20,
            color: theme.colorScheme.onSurfaceVariant,
          ),
          title: Text(
            hit.displayName,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          subtitle: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (path.isNotEmpty)
                Text(
                  path,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              if (detail.isNotEmpty)
                Text(
                  detail,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
            ],
          ),
          trailing: Icon(
            Icons.my_location,
            size: 18,
            color: theme.colorScheme.onSurfaceVariant,
          ),
          onTap: () => _locate(hit),
        );
      },
    );
  }

  /// 搜索结果副标题里的课程信息：`304112010 · 3学分 · 2023-2024学年秋 · 96.0`。
  String _courseDetailText(PlanCompletionNode node, AppLocalizations l10n) {
    return [
      if (node.courseCode.isNotEmpty) node.courseCode,
      if (node.courseCredits.isNotEmpty)
        '${node.courseCredits}${l10n.planCompletionCreditsUnit}',
      if (node.academicTerm.isNotEmpty) node.academicTerm,
      if (node.scoreDisplay.isNotEmpty) node.scoreDisplay,
    ].join(' · ');
  }

  Widget _buildSummaryCard(
    BuildContext context,
    AppLocalizations l10n,
    double totalEarned,
    int completedCount,
    int totalCount,
  ) {
    return StyledCard(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceAround,
          children: [
            _buildStatItem(
              context,
              l10n.planCompletionTotalEarned,
              totalEarned.toStringAsFixed(1),
            ),
            _buildStatItem(
              context,
              l10n.planCompletionCompleted,
              '$completedCount/$totalCount',
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildStatItem(BuildContext context, String label, String value) {
    return Column(
      children: [
        Text(
          value,
          style: Theme.of(context).textTheme.headlineMedium?.copyWith(
            fontWeight: FontWeight.bold,
            color: Theme.of(context).colorScheme.primary,
          ),
        ),
        Text(
          label,
          style: Theme.of(context).textTheme.bodySmall
              ?.copyWith(color: Theme.of(context).colorScheme.onSurfaceVariant),
        ),
      ],
    );
  }

  Widget _buildCategoryTile(
    BuildContext context,
    int planIndex,
    List<PlanCompletionNode> nodes,
    PlanCompletionNode node,
    int depth,
  ) {
    if (node.isCourse) {
      return _buildCourseTile(context, planIndex, node, depth);
    }

    final children = nodes.where((n) => n.pId == node.id).toList();

    // 无子节点的模块（如美育、创新创业教育、跨学科专业教育）以列表项形式展示，
    // 与教务处方案层级保持一致。
    if (children.isEmpty) {
      return _buildLeafModuleTile(context, planIndex, node, depth);
    }

    final l10n = AppLocalizations.of(context)!;
    final courseCountInfo = _extractCourseCountInfo(node.name, l10n);
    final highlighted = _isLocated(planIndex, node.id);

    return StyledCard(
      key: _anchorFor(planIndex, node.id),
      margin: const EdgeInsets.only(bottom: 8),
      backgroundColor: highlighted
          ? Theme.of(context).colorScheme.primaryContainer
          : null,
      child: ExpansionTile(
        controller: _controllerFor(planIndex, node.id),
        leading: Icon(
          node.completed ? Icons.check_circle : Icons.radio_button_unchecked,
          color: node.completed
              ? Theme.of(context).colorScheme.primary
              : Theme.of(context).colorScheme.onSurfaceVariant,
          size: 22,
        ),
        title: Text(
          node.categoryDisplayName,
          style: Theme.of(context).textTheme.titleSmall
              ?.copyWith(fontWeight: FontWeight.w600),
        ),
        subtitle: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const SizedBox(height: 4),
            Row(
              children: [
                Text(
                  '${l10n.planCompletionCredits}: ${node.earnedCredits}/${node.requiredCredits}',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
                if (courseCountInfo != null) ...[
                  const SizedBox(width: 12),
                  Text(
                    courseCountInfo,
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ],
              ],
            ),
            const SizedBox(height: 4),
            ClipRRect(
              borderRadius: BorderRadius.circular(AppShapes.xs),
              child: LinearProgressIndicator(
                value: node.progress,
                minHeight: 4,
                backgroundColor: Theme.of(context)
                    .colorScheme
                    .surfaceContainerHighest,
              ),
            ),
          ],
        ),
        children: children
            .map(
              (child) => _buildCategoryTile(
                context,
                planIndex,
                nodes,
                child,
                depth + 1,
              ),
            )
            .toList(),
      ),
    );
  }

  /// 当前节点是否为搜索定位目标（用于挂滚动锚点与高亮）。
  bool _isLocated(int planIndex, String nodeId) =>
      planIndex == _locatedPlanIndex && nodeId == _locatedNodeId;

  String? _extractCourseCountInfo(String name, AppLocalizations l10n) {
    // Extract: 已及格课程门数:17,必修课未修读:3
    final passedMatch = _passedCoursesRegExp.firstMatch(name);
    if (passedMatch == null) return null;

    final passed = int.parse(passedMatch[1]!);
    final uncompletedMatch = _uncompletedCoursesRegExp.firstMatch(name);
    final uncompleted = uncompletedMatch != null
        ? int.parse(uncompletedMatch[1]!)
        : 0;
    final total = passed + uncompleted;
    return '${l10n.planCompletionCourses}: $passed/$total';
  }

  Widget _buildLeafModuleTile(
    BuildContext context,
    int planIndex,
    PlanCompletionNode node,
    int depth,
  ) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final highlighted = _isLocated(planIndex, node.id);

    return StyledCard(
      key: _anchorFor(planIndex, node.id),
      margin: const EdgeInsets.only(bottom: 8),
      backgroundColor: highlighted ? theme.colorScheme.primaryContainer : null,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Icon(
              node.completed
                  ? Icons.check_circle
                  : Icons.radio_button_unchecked,
              color: node.completed
                  ? theme.colorScheme.primary
                  : theme.colorScheme.onSurfaceVariant,
              size: 22,
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    node.categoryDisplayName,
                    style: theme.textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    '${l10n.planCompletionCredits}: ${node.earnedCredits}/${node.requiredCredits}',
                    style: theme.textTheme.bodySmall,
                  ),
                ],
              ),
            ),
            const SizedBox(width: 16),
            SizedBox(
              width: 64,
              child: ClipRRect(
                borderRadius: BorderRadius.circular(AppShapes.xs),
                child: LinearProgressIndicator(
                  value: node.progress,
                  minHeight: 4,
                  backgroundColor: theme.colorScheme.surfaceContainerHighest,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildCourseTile(
    BuildContext context,
    int planIndex,
    PlanCompletionNode node,
    int depth,
  ) {
    final l10n = AppLocalizations.of(context)!;
    final gradeDisplay = node.scoreDisplay;
    final isPassed = _passedIconRegExp.hasMatch(node.rawName);
    final isStudied = node.completed || node.gradeInfo.isNotEmpty;
    final highlighted = _isLocated(planIndex, node.id);

    final teacher = (isStudied && node.courseName.isNotEmpty)
        ? _teacherIndexController.index?.getTeacher(
            rawTermLabel: node.academicTerm,
            gradeInfo: node.gradeInfo,
            courseName: node.courseName,
          )
        : null;

    return KeyedSubtree(
      key: _anchorFor(planIndex, node.id),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 250),
        padding: EdgeInsets.only(left: 16.0 * depth),
        color: highlighted
            ? Theme.of(context).colorScheme.primaryContainer
                  .withValues(alpha: 0.6)
            : Colors.transparent,
        child: ListTile(
          dense: true,
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 16,
            vertical: 2,
          ),
          leading: Icon(
            isPassed ? Icons.check_circle_outline : Icons.circle_outlined,
            size: 18,
            color: isPassed
                ? Theme.of(context).colorScheme.primary
                : Theme.of(context).colorScheme.onSurfaceVariant
                      .withValues(alpha: 0.5),
          ),
          title: Text(
            node.courseName.isNotEmpty ? node.courseName : node.name,
            style: Theme.of(context).textTheme.bodyMedium,
          ),
          subtitle: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  if (node.courseCode.isNotEmpty) ...[
                    Flexible(
                      child: Text(
                        node.courseCode,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: Theme.of(context).colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                  ],
                  if (node.courseCredits.isNotEmpty)
                    Flexible(
                      child: Text(
                        '${node.courseCredits}${AppLocalizations.of(context)!.planCompletionCreditsUnit}',
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: Theme.of(context).colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ),
                ],
              ),
              if (node.academicTerm.isNotEmpty)
                Text(
                  node.academicTerm,
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
                ),
              if (teacher != null && teacher.isNotEmpty)
                Text(
                  l10n.courseTeacher(teacher),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
                ),
            ],
          ),
          trailing: gradeDisplay.isNotEmpty
              ? Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: isPassed
                        ? Theme.of(context).colorScheme.primaryContainer
                        : Theme.of(context).colorScheme.errorContainer,
                    borderRadius: BorderRadius.circular(AppShapes.xs),
                  ),
                  child: Text(
                    gradeDisplay,
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      fontWeight: FontWeight.w600,
                      color: isPassed
                          ? Theme.of(context).colorScheme.onPrimaryContainer
                          : Theme.of(context).colorScheme.onErrorContainer,
                    ),
                  ),
                )
              : null,
        ),
      ),
    );
  }
}

/// 摘要卡的统计结果。
class PlanCompletionSummaryStats {
  final double totalEarned;
  final int completedCount;
  final int moduleCount;

  const PlanCompletionSummaryStats({
    required this.totalEarned,
    required this.completedCount,
    required this.moduleCount,
  });
}

/// 计算摘要卡的统计值。
///
/// 统计根级模块（pId == '-1'）的完成情况，与教务处方案层级一致。
/// 根级模块包括 '001' 大类（如公共基础课、学科基础课）和 '002' 课程组
/// （如选择性思政、通用英语等），不含子层的必修/选修/限选分类节点。
/// 已获学分取各根级模块自身的 yxxf 之和。
PlanCompletionSummaryStats computeSummaryStats(List<PlanCompletionNode> nodes) {
  final rootModuleNodes = nodes
      .where((n) => n.pId == '-1' && (n.isCategory || n.isSubCategory))
      .toList();
  final totalEarned = rootModuleNodes.fold<double>(
    0,
    (sum, n) => sum + n.earnedCreditsValue,
  );
  final completedCount = rootModuleNodes.where((n) => n.completed).length;
  return PlanCompletionSummaryStats(
    totalEarned: totalEarned,
    completedCount: completedCount,
    moduleCount: rootModuleNodes.length,
  );
}
