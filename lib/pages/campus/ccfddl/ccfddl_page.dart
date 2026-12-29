import 'dart:async';

import 'package:bugaoshan/injection/injector.dart';
import 'package:bugaoshan/l10n/app_localizations.dart';
import 'package:bugaoshan/third_party/ccfddl/ccfddl.dart';
import 'package:bugaoshan/pages/campus/ccfddl/ccfddl_detail_page.dart';
import 'package:bugaoshan/pages/campus/ccfddl/ccfddl_filter_sheet.dart';
import 'package:bugaoshan/pages/campus/ccfddl/ccfddl_widgets.dart';
import 'package:bugaoshan/providers/ccfddl_provider.dart';
import 'package:bugaoshan/theme_shape.dart';
import 'package:bugaoshan/utils/beijing_time.dart';
import 'package:bugaoshan/widgets/common/retryable_error_widget.dart';
import 'package:bugaoshan/widgets/common/swipe_page_view.dart';
import 'package:bugaoshan/widgets/navigation/home_dock_insets.dart';
import 'package:bugaoshan/widgets/route/router_utils.dart';
import 'package:flutter/material.dart';

class CcfddlPage extends StatefulWidget {
  const CcfddlPage({super.key, this.now = DateTime.now});

  final DateTime Function() now;

  @override
  State<CcfddlPage> createState() => _CcfddlPageState();
}

class _CcfddlPageState extends State<CcfddlPage>
    with SingleTickerProviderStateMixin {
  final CcfddlProvider _provider = getIt<CcfddlProvider>();
  late final TabController _tabController;
  late final PageController _pageController;
  late final TextEditingController _searchController;
  late final ValueNotifier<DateTime> _nowUtcNotifier;
  late final AppLifecycleListener _lifecycleListener;
  Timer? _countdownTimer;

  @override
  void initState() {
    super.initState();
    const tabCount = 3;
    final initialTab = _provider.service.loadLastTab(tabCount);
    _tabController = TabController(
      length: tabCount,
      initialIndex: initialTab,
      vsync: this,
    )..addListener(_rememberTab);
    _pageController = PageController(initialPage: initialTab, keepPage: false);
    _searchController = TextEditingController(text: _provider.searchQuery);
    _nowUtcNotifier = ValueNotifier<DateTime>(widget.now().toUtc());
    _startCountdownTimer();
    _lifecycleListener = AppLifecycleListener(
      onResume: _startCountdownTimer,
      onShow: _startCountdownTimer,
      onHide: _stopCountdownTimer,
      onPause: _stopCountdownTimer,
    );
    unawaited(_provider.ensureLoaded());
  }

  void _rememberTab() {
    unawaited(_provider.service.saveLastTab(_tabController.index));
  }

  void _startCountdownTimer() {
    if (!mounted) return;
    _nowUtcNotifier.value = widget.now().toUtc();
    if (_countdownTimer?.isActive ?? false) return;
    _countdownTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) {
        _nowUtcNotifier.value = widget.now().toUtc();
      }
    });
  }

  void _stopCountdownTimer() {
    _countdownTimer?.cancel();
    _countdownTimer = null;
  }

  @override
  void dispose() {
    _stopCountdownTimer();
    _lifecycleListener.dispose();
    _nowUtcNotifier.dispose();
    _searchController.dispose();
    _pageController.dispose();
    _tabController.dispose();
    super.dispose();
  }

  Future<void> _handleRefresh() async {
    final bool ok = await _provider.refresh();
    if (!mounted) return;
    final AppLocalizations l10n = AppLocalizations.of(context)!;
    // 断网且无本地缓存时由页面错误态承接；有缓存或刷新成功时均通过 SnackBar 明确反馈结果。
    if (!ok && _provider.conferences.isEmpty) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(
            ok ? l10n.ccfddlRefreshSuccess : l10n.ccfddlRefreshFailed,
          ),
          behavior: SnackBarBehavior.floating,
        ),
      );
  }

  Future<void> _openFilterSheet() async {
    final CcfddlFilter? updated = await showCcfddlFilterSheet(
      context,
      initialFilter: _provider.filter,
    );
    if (updated != null && mounted) {
      _provider.setFilter(updated);
    }
  }

  Future<void> _exportFavoritesCalendar() {
    final AppLocalizations l10n = AppLocalizations.of(context)!;
    final DateTime nowUtc = widget.now().toUtc();
    // 收藏按系列保存，旧届仍可能有待处理的 rebuttal 或录用通知。
    final items = <({CcfddlConference conference, CcfddlEdition edition})>[
      for (final conf in _provider.conferences)
        if (_provider.isFavorite(conf.conferenceKey))
          for (final edition in conf.editions)
            (conference: conf, edition: edition),
    ];
    final payload = _provider.service.buildCalendarPayload(
      items: items,
      nowUtc: nowUtc,
      fileBaseName: 'CCFDDL_Favorites',
      labels: ccfddlCalendarLabels(l10n),
    );
    return exportCcfddlCalendar(
      context,
      payload,
      l10n.ccfddlExportFavoritesCalendar,
    );
  }

  void _openDetail(CcfddlConference conference, CcfddlEdition? edition) {
    popupOrNavigate(
      context,
      CcfddlDetailPage(
        nowUtcListenable: _nowUtcNotifier,
        initialConference: conference,
        initialYear: edition?.year,
      ),
    );
  }

  void _clearSearch() {
    _searchController.clear();
    _provider.setSearchQuery('');
  }

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context)!;
    final ColorScheme scheme = Theme.of(context).colorScheme;

    return ListenableBuilder(
      listenable: _provider,
      builder: (BuildContext context, Widget? child) {
        return Scaffold(
          appBar: AppBar(
            title: LayoutBuilder(
              builder: (context, constraints) => FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Text(
                  constraints.maxWidth < 112
                      ? l10n.dockLabelCcfddl
                      : l10n.ccfddlTitle,
                  semanticsLabel: l10n.ccfddlTitle,
                  maxLines: 1,
                ),
              ),
            ),
            actions: <Widget>[
              CcfddlTimezoneChip(
                displayUtc8: _provider.displayUtc8,
                onToggle: () =>
                    unawaited(_provider.setDisplayUtc8(!_provider.displayUtc8)),
              ),
              if (_provider.hasFavorites)
                IconButton(
                  visualDensity: VisualDensity.compact,
                  tooltip: l10n.ccfddlExportFavoritesCalendar,
                  icon: const Icon(Icons.event_available_rounded),
                  onPressed: () => unawaited(_exportFavoritesCalendar()),
                ),
              IconButton(
                visualDensity: VisualDensity.compact,
                tooltip: l10n.refresh,
                icon: _provider.isRefreshing
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.refresh_rounded),
                onPressed: _provider.isRefreshing
                    ? null
                    : () => unawaited(_handleRefresh()),
              ),
              const SizedBox(width: 4),
            ],
            bottom: TabBar(
              controller: _tabController,
              tabs: <Widget>[
                Tab(text: l10n.ccfddlTabUpcoming),
                Tab(text: l10n.ccfddlTabAll),
                Tab(text: l10n.ccfddlTabFavorites),
              ],
            ),
          ),
          body: Column(
            children: <Widget>[
              _buildSearchAndFilterBar(l10n, scheme),
              Expanded(child: _buildBody(l10n)),
            ],
          ),
        );
      },
    );
  }

  Widget _buildSearchAndFilterBar(AppLocalizations l10n, ColorScheme scheme) {
    final activeCount = _provider.filter.activeDimensionCount;
    final border = OutlineInputBorder(
      borderRadius: BorderRadius.circular(AppShapes.large),
      borderSide: BorderSide.none,
    );
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      child: TextField(
        controller: _searchController,
        textInputAction: TextInputAction.search,
        textAlignVertical: TextAlignVertical.center,
        style: Theme.of(context).textTheme.bodyMedium,
        onChanged: _provider.setSearchQuery,
        decoration: InputDecoration(
          hintText: l10n.ccfddlSearchHint,
          hintMaxLines: 1,
          isDense: true,
          filled: true,
          fillColor: scheme.surfaceContainerHigh,
          border: border,
          focusedBorder: border.copyWith(
            borderSide: BorderSide(color: scheme.primary),
          ),
          contentPadding: const EdgeInsets.symmetric(vertical: 12),
          prefixIcon: const Icon(Icons.search_rounded, size: 22),
          suffixIcon: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (_searchController.text.isNotEmpty)
                IconButton(
                  tooltip: l10n.clear,
                  icon: const Icon(Icons.close_rounded, size: 18),
                  onPressed: _clearSearch,
                ),
              const SizedBox(height: 20, child: VerticalDivider(width: 1)),
              IconButton(
                tooltip: l10n.ccfddlFilterTitle,
                color: activeCount > 0
                    ? scheme.primary
                    : scheme.onSurfaceVariant,
                onPressed: () => unawaited(_openFilterSheet()),
                icon: Row(
                  mainAxisSize: MainAxisSize.min,
                  spacing: 4,
                  children: [
                    const Icon(Icons.tune_rounded, size: 22),
                    if (activeCount > 0)
                      Badge(
                        backgroundColor: scheme.primary,
                        textColor: scheme.onPrimary,
                        label: Text('$activeCount'),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildBody(AppLocalizations l10n) {
    // 缓存仅在本次 provider 状态下有效。普通跳秒复用页签，跨过截止点、
    // 从后台返回时越过多个节点或系统时间回拨时才重新筛选排序。
    DateTime? builtAt;
    late DateTime nextChange;
    late Widget tabs;
    return ValueListenableBuilder<DateTime>(
      valueListenable: _nowUtcNotifier,
      builder: (context, nowUtc, _) {
        if (builtAt == null ||
            nowUtc.isBefore(builtAt!) ||
            !nowUtc.isBefore(nextChange)) {
          builtAt = nowUtc;
          nextChange = _provider.nextListChange(nowUtc);
          tabs = _buildTabs(l10n, nowUtc);
        }
        return tabs;
      },
    );
  }

  Widget _buildTabs(AppLocalizations l10n, DateTime nowUtc) {
    // 加载和重试时保留 SwipePageView，避免 TabBar 选中项与实际页码脱节。
    Widget? placeholder;
    if (_provider.conferences.isEmpty) {
      final error = _provider.error;
      placeholder = error == null
          ? const Center(child: CircularProgressIndicator())
          : Center(
              child: SingleChildScrollView(
                child: RetryableErrorWidget(
                  errorType: error,
                  onRetry: () => unawaited(_provider.refresh()),
                ),
              ),
            );
    }
    final canReset =
        _provider.filter.isActive || _provider.searchQuery.isNotEmpty;
    return SwipePageView(
      controller: _pageController,
      tabController: _tabController,
      keepPagesAlive: true,
      children: [
        placeholder ??
            _buildList(
              _provider.upcomingItems(now: nowUtc),
              nowUtc,
              emptyIcon: Icons.event_busy_rounded,
              emptyMessage: l10n.ccfddlEmptyUpcoming,
              showReset: canReset,
            ),
        placeholder ??
            _buildList(
              _provider.allItems(now: nowUtc),
              nowUtc,
              emptyIcon: Icons.search_off_rounded,
              emptyMessage: l10n.noData,
              showReset: canReset,
            ),
        placeholder ??
            _buildList(
              _provider.favoriteItems(now: nowUtc),
              nowUtc,
              emptyIcon: Icons.star_outline_rounded,
              emptyMessage: l10n.ccfddlEmptyFavorites,
              showReset: false,
            ),
      ],
    );
  }

  Widget _buildList(
    List<CcfddlListItem> items,
    DateTime nowUtc, {
    required IconData emptyIcon,
    required String emptyMessage,
    required bool showReset,
  }) {
    if (items.isEmpty) {
      return _buildEmptyState(
        icon: emptyIcon,
        message: emptyMessage,
        showReset: showReset,
      );
    }
    final DateTime? updatedAt = _provider.lastUpdated;
    return RefreshIndicator(
      onRefresh: _handleRefresh,
      child: ListView.builder(
        padding: EdgeInsets.fromLTRB(
          16,
          0,
          16,
          HomeDockInsets.bottomOf(context) + 24,
        ),
        itemCount: items.length + (updatedAt == null ? 0 : 1),
        itemBuilder: (context, index) {
          if (index == items.length) {
            return Padding(
              padding: const EdgeInsets.only(top: 8, bottom: 4),
              child: Text(
                AppLocalizations.of(context)!.ccfddlLastUpdated(
                  formatBeijing(updatedAt!, 'yyyy-MM-dd HH:mm'),
                ),
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.labelSmall?.copyWith(
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                ),
              ),
            );
          }
          final item = items[index];
          final key = item.conference.conferenceKey;
          final milestone =
              item.nextMilestone ?? item.edition?.unresolvedSubmission;
          return CcfddlConferenceCard(
            conference: item.conference,
            edition: item.edition,
            milestone: milestone,
            isTbd:
                milestone == null &&
                (item.edition?.hasPendingTbd(nowUtc) ?? false),
            isFavorite: _provider.isFavorite(key),
            displayUtc8: _provider.displayUtc8,
            nowUtcListenable: _nowUtcNotifier,
            onTap: () => _openDetail(item.conference, item.edition),
            onToggleFavorite: () => unawaited(_provider.toggleFavorite(key)),
          );
        },
      ),
    );
  }

  Widget _buildEmptyState({
    required IconData icon,
    required String message,
    required bool showReset,
  }) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    return Center(
      child: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(
          32,
          24,
          32,
          HomeDockInsets.bottomOf(context) + 24,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Icon(icon, size: 52, color: scheme.outline),
            const SizedBox(height: 12),
            Text(
              message,
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodyMedium
                  ?.copyWith(color: scheme.onSurfaceVariant),
            ),
            if (showReset) ...<Widget>[
              const SizedBox(height: 16),
              FilledButton.tonal(
                onPressed: () {
                  _searchController.clear();
                  _provider.clearFilters();
                },
                child: Text(AppLocalizations.of(context)!.ccfddlFilterReset),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
