import 'dart:async';

import 'package:bugaoshan/injection/injector.dart';
import 'package:bugaoshan/l10n/app_localizations.dart';
import 'package:bugaoshan/models/ccfddl.dart';
import 'package:bugaoshan/pages/campus/ccfddl/ccfddl_detail_page.dart';
import 'package:bugaoshan/pages/campus/ccfddl/ccfddl_filter_sheet.dart';
import 'package:bugaoshan/pages/campus/ccfddl/ccfddl_widgets.dart';
import 'package:bugaoshan/providers/ccfddl_provider.dart';
import 'package:bugaoshan/theme_shape.dart';
import 'package:bugaoshan/utils/calendar_export_utils.dart';
import 'package:bugaoshan/widgets/common/retryable_error_widget.dart';
import 'package:bugaoshan/widgets/common/swipe_page_view.dart';
import 'package:bugaoshan/widgets/navigation/home_dock_insets.dart';
import 'package:bugaoshan/widgets/route/router_utils.dart';
import 'package:flutter/material.dart';

class CcfddlPage extends StatefulWidget {
  const CcfddlPage({super.key});

  @override
  State<CcfddlPage> createState() => _CcfddlPageState();
}

class _CcfddlPageState extends State<CcfddlPage>
    with SingleTickerProviderStateMixin {
  final CcfddlProvider _provider = getIt<CcfddlProvider>();
  late final TabController _tabController;
  late final TextEditingController _searchController;
  late final ValueNotifier<DateTime> _nowUtcNotifier;
  late final AppLifecycleListener _lifecycleListener;
  Timer? _countdownTimer;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 3, vsync: this);
    _searchController = TextEditingController(text: _provider.searchQuery);
    _nowUtcNotifier = ValueNotifier<DateTime>(DateTime.now().toUtc());
    _startCountdownTimer();
    _lifecycleListener = AppLifecycleListener(
      onResume: _startCountdownTimer,
      onShow: _startCountdownTimer,
      onHide: _stopCountdownTimer,
      onPause: _stopCountdownTimer,
    );
    unawaited(_provider.ensureLoaded());
  }

  void _startCountdownTimer() {
    if (!mounted) return;
    _nowUtcNotifier.value = DateTime.now().toUtc();
    if (_countdownTimer?.isActive ?? false) return;
    _countdownTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) {
        _nowUtcNotifier.value = DateTime.now().toUtc();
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

  Future<void> _exportFavoritesCalendar() async {
    final AppLocalizations l10n = AppLocalizations.of(context)!;
    final DateTime nowUtc = DateTime.now().toUtc();
    final favs = _provider.favoriteItems(now: nowUtc);
    final items = <({CcfddlConference conference, CcfddlEdition edition})>[
      for (final item in favs)
        if (item.edition != null)
          (conference: item.conference, edition: item.edition!),
    ];
    final payload = _provider.service.buildCalendarPayload(
      items: items,
      nowUtc: nowUtc,
      fileBaseName: 'CCFDDL_Favorites',
    );
    if (payload.events.isEmpty) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text(l10n.ccfddlNoUpcomingToExport),
            behavior: SnackBarBehavior.floating,
          ),
        );
      return;
    }

    final action = await CalendarExportUtils.showActionSheet(
      context,
      l10n,
      title: l10n.ccfddlExportFavoritesCalendar,
    );
    if (action == null || !mounted) return;
    await CalendarExportUtils.handleExportAction(
      context: context,
      l10n: l10n,
      action: action,
      copyToClipboard: () async => false,
      copySuccessMessage: '',
      copyFailedMessage: '',
      buildCalendarPayload: () => payload,
      logTag: 'CcfddlPage',
    );
  }

  void _openDetail(CcfddlConference conference) {
    popupOrNavigate(
      context,
      CcfddlDetailPage(
        conferenceKey: conference.conferenceKey,
        initialConference: conference,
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
            title: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Text(l10n.ccfddlTitle, maxLines: 1),
            ),
            actions: <Widget>[
              CcfddlTimezoneChip(
                displayUtc8: _provider.displayUtc8,
                onToggle: () =>
                    unawaited(_provider.setDisplayUtc8(!_provider.displayUtc8)),
              ),
              if (_provider.favoriteKeys.isNotEmpty)
                IconButton(
                  visualDensity: VisualDensity.compact,
                  tooltip: l10n.ccfddlExportFavoritesCalendar,
                  icon: const Icon(Icons.event_available_rounded),
                  onPressed: () => unawaited(_exportFavoritesCalendar()),
                ),
              IconButton(
                visualDensity: VisualDensity.compact,
                tooltip: l10n.retry,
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
            bottom: PreferredSize(
              preferredSize: const Size.fromHeight(104),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  _buildSearchAndFilterBar(l10n, scheme),
                  TabBar(
                    controller: _tabController,
                    tabs: <Widget>[
                      Tab(text: l10n.ccfddlTabUpcoming),
                      Tab(text: l10n.ccfddlTabAll),
                      Tab(text: l10n.ccfddlTabFavorites),
                    ],
                  ),
                ],
              ),
            ),
          ),
          body: _buildBody(l10n),
        );
      },
    );
  }

  Widget _buildSearchAndFilterBar(AppLocalizations l10n, ColorScheme scheme) {
    final int activeCount = _provider.filter.activeDimensionCount;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
      child: Row(
        children: <Widget>[
          Expanded(
            child: TextField(
              controller: _searchController,
              textInputAction: TextInputAction.search,
              onChanged: _provider.setSearchQuery,
              decoration: InputDecoration(
                hintText: l10n.ccfddlSearchHint,
                isDense: true,
                filled: true,
                fillColor: scheme.surfaceContainerHighest.withValues(
                  alpha: 0.5,
                ),
                prefixIcon: const Icon(Icons.search_rounded, size: 20),
                suffixIcon: _searchController.text.isNotEmpty
                    ? IconButton(
                        tooltip: l10n.clear,
                        icon: const Icon(Icons.close_rounded, size: 18),
                        onPressed: _clearSearch,
                      )
                    : null,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(AppShapes.large),
                  borderSide: BorderSide.none,
                ),
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 10,
                ),
              ),
            ),
          ),
          const SizedBox(width: 8),
          Badge(
            isLabelVisible: activeCount > 0,
            label: Text('$activeCount'),
            child: IconButton.filledTonal(
              tooltip: l10n.ccfddlFilterTitle,
              icon: const Icon(Icons.tune_rounded),
              onPressed: () => unawaited(_openFilterSheet()),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildBody(AppLocalizations l10n) {
    if (_provider.isLoading && _provider.conferences.isEmpty) {
      return const Center(child: CircularProgressIndicator());
    }
    if (_provider.error != null && _provider.conferences.isEmpty) {
      return RetryableErrorWidget(
        errorType: _provider.error!,
        onRetry: () => unawaited(_provider.refresh()),
      );
    }
    return SwipePageView(
      tabController: _tabController,
      keepPagesAlive: true,
      children: <Widget>[
        _buildUpcomingTab(l10n),
        _buildAllTab(l10n),
        _buildFavoritesTab(l10n),
      ],
    );
  }

  EdgeInsets _listPadding(BuildContext context) {
    return EdgeInsets.fromLTRB(
      16,
      12,
      16,
      HomeDockInsets.bottomOf(context) + 24,
    );
  }

  Widget _buildUpcomingTab(AppLocalizations l10n) {
    final List<CcfddlUpcomingItem> items = _provider.upcomingItems(
      now: _nowUtcNotifier.value,
    );
    if (items.isEmpty) {
      return _buildEmptyState(
        l10n: l10n,
        icon: Icons.event_busy_rounded,
        message: l10n.ccfddlEmptyUpcoming,
        showReset:
            _provider.filter.isActive || _provider.searchQuery.isNotEmpty,
      );
    }
    return RefreshIndicator(
      onRefresh: _handleRefresh,
      child: ListView.builder(
        padding: _listPadding(context),
        itemCount: items.length,
        itemBuilder: (BuildContext context, int index) {
          final CcfddlUpcomingItem item = items[index];
          return CcfddlConferenceCard(
            conference: item.conference,
            edition: item.edition,
            milestone: item.nextMilestone,
            isTbd: item.isTbd,
            isFavorite: _provider.isFavorite(item.conference.conferenceKey),
            displayUtc8: _provider.displayUtc8,
            nowUtcListenable: _nowUtcNotifier,
            onTap: () => _openDetail(item.conference),
            onToggleFavorite: () => unawaited(
              _provider.toggleFavorite(item.conference.conferenceKey),
            ),
          );
        },
      ),
    );
  }

  Widget _buildAllTab(AppLocalizations l10n) {
    final List<CcfddlConference> items = _provider.filteredConferences();
    if (items.isEmpty) {
      return _buildEmptyState(
        l10n: l10n,
        icon: Icons.search_off_rounded,
        message: l10n.noData,
        showReset:
            _provider.filter.isActive || _provider.searchQuery.isNotEmpty,
      );
    }
    final DateTime nowUtc = _nowUtcNotifier.value;
    return RefreshIndicator(
      onRefresh: _handleRefresh,
      child: ListView.builder(
        padding: _listPadding(context),
        itemCount: items.length,
        itemBuilder: (BuildContext context, int index) {
          final CcfddlConference conf = items[index];
          final CcfddlEdition? edition = conf.latestEdition;
          final CcfddlMilestone? milestone = edition?.nextUpcomingSubmission(
            nowUtc,
          );
          final bool isTbd =
              milestone == null &&
              (edition?.hasPendingTbd(nowUtc.year) ?? false);
          return CcfddlConferenceCard(
            conference: conf,
            edition: edition,
            milestone: milestone,
            isTbd: isTbd,
            isFavorite: _provider.isFavorite(conf.conferenceKey),
            displayUtc8: _provider.displayUtc8,
            nowUtcListenable: _nowUtcNotifier,
            onTap: () => _openDetail(conf),
            onToggleFavorite: () =>
                unawaited(_provider.toggleFavorite(conf.conferenceKey)),
          );
        },
      ),
    );
  }

  Widget _buildFavoritesTab(AppLocalizations l10n) {
    final items = _provider.favoriteItems(now: _nowUtcNotifier.value);
    if (items.isEmpty) {
      return _buildEmptyState(
        l10n: l10n,
        icon: Icons.star_outline_rounded,
        message: l10n.ccfddlEmptyFavorites,
        showReset: false,
      );
    }
    final int currentYear = _nowUtcNotifier.value.year;
    return RefreshIndicator(
      onRefresh: _handleRefresh,
      child: ListView.builder(
        padding: _listPadding(context),
        itemCount: items.length,
        itemBuilder: (BuildContext context, int index) {
          final item = items[index];
          final bool isTbd =
              item.nextMilestone == null &&
              (item.edition?.hasPendingTbd(currentYear) ?? false);
          return CcfddlConferenceCard(
            conference: item.conference,
            edition: item.edition,
            milestone: item.nextMilestone,
            isTbd: isTbd,
            isFavorite: true,
            displayUtc8: _provider.displayUtc8,
            nowUtcListenable: _nowUtcNotifier,
            onTap: () => _openDetail(item.conference),
            onToggleFavorite: () => unawaited(
              _provider.toggleFavorite(item.conference.conferenceKey),
            ),
          );
        },
      ),
    );
  }

  Widget _buildEmptyState({
    required AppLocalizations l10n,
    required IconData icon,
    required String message,
    required bool showReset,
  }) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    return Center(
      child: Padding(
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
                child: Text(l10n.ccfddlFilterReset),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
