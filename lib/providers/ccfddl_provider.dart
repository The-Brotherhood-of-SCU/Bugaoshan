import 'dart:async';

import 'package:bugaoshan/third_party/ccfddl/ccfddl.dart';
import 'package:bugaoshan/third_party/ccfddl/ccfddl_service.dart';
import 'package:bugaoshan/utils/app_log.dart';
import 'package:bugaoshan/widgets/common/retryable_error_widget.dart';
import 'package:flutter/foundation.dart';

/// CCFDDL 多维筛选条件。
@immutable
class CcfddlFilter {
  final Set<String> categories;
  final Set<String> ccfRanks;
  final Set<String> coreRanks;
  final Set<String> thcplRanks;
  final bool includeTbdInUpcoming;

  const CcfddlFilter({
    this.categories = const {},
    this.ccfRanks = const {},
    this.coreRanks = const {},
    this.thcplRanks = const {},
    this.includeTbdInUpcoming = false,
  });

  static const CcfddlFilter empty = CcfddlFilter();

  bool get isActive =>
      categories.isNotEmpty ||
      ccfRanks.isNotEmpty ||
      coreRanks.isNotEmpty ||
      thcplRanks.isNotEmpty ||
      includeTbdInUpcoming;

  int get activeDimensionCount =>
      (categories.isNotEmpty ? 1 : 0) +
      (ccfRanks.isNotEmpty ? 1 : 0) +
      (coreRanks.isNotEmpty ? 1 : 0) +
      (thcplRanks.isNotEmpty ? 1 : 0) +
      (includeTbdInUpcoming ? 1 : 0);

  CcfddlFilter copyWith({
    Set<String>? categories,
    Set<String>? ccfRanks,
    Set<String>? coreRanks,
    Set<String>? thcplRanks,
    bool? includeTbdInUpcoming,
  }) {
    return CcfddlFilter(
      categories: categories ?? this.categories,
      ccfRanks: ccfRanks ?? this.ccfRanks,
      coreRanks: coreRanks ?? this.coreRanks,
      thcplRanks: thcplRanks ?? this.thcplRanks,
      includeTbdInUpcoming: includeTbdInUpcoming ?? this.includeTbdInUpcoming,
    );
  }

  bool matchesConference(CcfddlConference conf, String searchQuery) {
    if (categories.isNotEmpty && !categories.contains(conf.sub.toUpperCase())) {
      return false;
    }
    if (!conf.rank.matchesCcf(ccfRanks)) return false;
    if (!conf.rank.matchesCore(coreRanks)) return false;
    if (!conf.rank.matchesThcpl(thcplRanks)) return false;

    final needle = searchQuery.trim().toLowerCase();
    if (needle.isNotEmpty && !conf.searchIndexText.contains(needle)) {
      return false;
    }
    return true;
  }

  @override
  bool operator ==(Object other) {
    return other is CcfddlFilter &&
        setEquals(other.categories, categories) &&
        setEquals(other.ccfRanks, ccfRanks) &&
        setEquals(other.coreRanks, coreRanks) &&
        setEquals(other.thcplRanks, thcplRanks) &&
        other.includeTbdInUpcoming == includeTbdInUpcoming;
  }

  @override
  int get hashCode => Object.hash(
    Object.hashAllUnordered(categories),
    Object.hashAllUnordered(ccfRanks),
    Object.hashAllUnordered(coreRanks),
    Object.hashAllUnordered(thcplRanks),
    includeTbdInUpcoming,
  );
}

/// 即将截稿列表项（绑定单届会议与最近未来投稿节点）。
class CcfddlUpcomingItem {
  final CcfddlConference conference;
  final CcfddlEdition edition;
  final CcfddlMilestone? nextMilestone;

  const CcfddlUpcomingItem({
    required this.conference,
    required this.edition,
    required this.nextMilestone,
  });

  bool get isTbd => nextMilestone == null;
}

/// CCFDDL 状态管理 Provider。
///
/// 采用懒加载 + 本地文件缓存优先（Stale-While-Revalidate）策略：
/// - 注册时不发网络请求、不读大文件，不拖慢 App 冷启动；
/// - 首次进入页面调用 [ensureLoaded]：若本地有文件缓存则后台 Isolate 解码秒开，
///   并在缓存超过 6 小时时静默刷新；
/// - 并发调用 [refresh] 自动合并到同一 in-flight 请求（对齐 `NetworkDeviceProvider`），
///   避免静默刷新进行中时用户下拉刷新被误判为失败；
/// - 收藏与时区偏好持久化到 SharedPreferences，不随校园账号登出而清空。
class CcfddlProvider extends ChangeNotifier {
  static const String _tag = 'CcfddlProvider';
  static const Duration _staleThreshold = Duration(hours: 6);

  final CcfddlService _service;

  List<CcfddlConference> _conferences = const [];
  Set<String> _favoriteKeys = <String>{};
  CcfddlFilter _filter = CcfddlFilter.empty;
  String _searchQuery = '';
  bool _displayUtc8 = true;
  bool _isLoading = false;
  bool _isRefreshing = false;
  bool _initialized = false;
  bool _disposed = false;
  LoadErrorType? _error;
  Future<void>? _inFlightLoad;
  Future<bool>? _inFlightRefresh;

  CcfddlProvider(this._service) {
    _favoriteKeys = _service.loadFavoriteKeys();
    _displayUtc8 = _service.loadDisplayUtc8();
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }

  CcfddlService get service => _service;
  List<CcfddlConference> get conferences => _conferences;
  Set<String> get favoriteKeys => Set.unmodifiable(_favoriteKeys);
  CcfddlFilter get filter => _filter;
  String get searchQuery => _searchQuery;
  bool get displayUtc8 => _displayUtc8;
  bool get isLoading => _isLoading;
  bool get isRefreshing => _isRefreshing;
  LoadErrorType? get error => _error;
  DateTime? get lastUpdated => _service.lastUpdated;

  bool isFavorite(String conferenceKey) =>
      _favoriteKeys.contains(conferenceKey);

  Future<void> ensureLoaded() {
    if (_initialized && _conferences.isNotEmpty) {
      if (_isCacheStale()) {
        unawaited(refresh(silent: true));
      }
      return Future.value();
    }
    return _inFlightLoad ??= _loadInitial().whenComplete(() {
      _inFlightLoad = null;
    });
  }

  bool _isCacheStale() {
    final updated = _service.lastUpdated;
    return updated == null ||
        DateTime.now().difference(updated) > _staleThreshold;
  }

  Future<void> _loadInitial() async {
    _error = null;
    final cached = await _service.loadCachedConferences();
    if (_disposed) return;
    if (cached != null && cached.isNotEmpty) {
      _conferences = cached;
      _initialized = true;
      _notify();

      if (_isCacheStale()) {
        unawaited(refresh(silent: true));
      }
      return;
    }

    await refresh();
  }

  /// 下拉刷新或手动刷新；并发刷新自动共享同一 in-flight 请求并返回真实结果。
  Future<bool> refresh({bool silent = false}) {
    if (_disposed) return Future<bool>.value(false);
    if (!silent) {
      final bool needsUiUpdate =
          !_isRefreshing ||
          (_conferences.isEmpty && (!_isLoading || _error != null));
      _isRefreshing = true;
      if (_conferences.isEmpty) {
        _isLoading = true;
        _error = null;
      }
      if (needsUiUpdate) {
        _notify();
      }
    } else if (!_isRefreshing) {
      _isRefreshing = true;
    }

    return _inFlightRefresh ??= _performRefresh().whenComplete(() {
      _inFlightRefresh = null;
    });
  }

  Future<bool> _performRefresh() async {
    try {
      final fresh = await _service.fetchRemoteConferences();
      if (_disposed) return false;
      _conferences = fresh;
      _initialized = true;
      _error = null;
      return true;
    } catch (e, stackTrace) {
      AppLog.e(_tag, '刷新 CCFDDL 数据失败', error: e, stackTrace: stackTrace);
      if (!_disposed && _conferences.isEmpty) {
        _error = LoadErrorType.networkError;
      }
      return false;
    } finally {
      _isLoading = false;
      _isRefreshing = false;
      _notify();
    }
  }

  Future<void> toggleFavorite(String conferenceKey) async {
    final next = Set<String>.from(_favoriteKeys);
    if (!next.remove(conferenceKey)) {
      next.add(conferenceKey);
    }
    _favoriteKeys = next;
    _notify();
    await _service.saveFavoriteKeys(next);
  }

  Future<void> setDisplayUtc8(bool value) async {
    if (_displayUtc8 == value) return;
    _displayUtc8 = value;
    _notify();
    await _service.saveDisplayUtc8(value);
  }

  void setSearchQuery(String query) {
    if (_searchQuery == query) return;
    _searchQuery = query;
    _notify();
  }

  void setFilter(CcfddlFilter newFilter) {
    if (_filter == newFilter) return;
    _filter = newFilter;
    _notify();
  }

  void clearFilters() {
    if (!_filter.isActive && _searchQuery.isEmpty) return;
    _filter = CcfddlFilter.empty;
    _searchQuery = '';
    _notify();
  }

  /// 三个页签共用的下一次时间变化点。收藏不受搜索和筛选限制，需覆盖整个目录。
  DateTime nextListChange(DateTime nowUtc) {
    // 缺少开幕时间的 TBD 会议最迟在跨年时移除。
    var next = DateTime.utc(nowUtc.year + 1);
    for (final conf in _conferences) {
      final submission = _nearestUpcomingOf(conf, nowUtc)?.milestone.utcTime;
      if (submission != null && submission.isBefore(next)) next = submission;
      final latest = conf.latestEdition;
      if (latest == null) continue;
      final opening = latest.openingUtc;
      if (opening != null &&
          opening.isBefore(next) &&
          latest.hasPendingTbd(nowUtc)) {
        next = opening;
      }
    }
    return next;
  }

  /// 即将截稿列表：严格按截稿紧迫度升序排列，TBD 排在明确日期之后。
  List<CcfddlUpcomingItem> upcomingItems({DateTime? now}) {
    final nowUtc = (now ?? DateTime.now()).toUtc();
    final items = <CcfddlUpcomingItem>[];

    for (final conf in _conferences) {
      if (!_filter.matchesConference(conf, _searchQuery)) continue;

      final nearest = _nearestUpcomingOf(conf, nowUtc);
      if (nearest != null) {
        items.add(
          CcfddlUpcomingItem(
            conference: conf,
            edition: nearest.edition,
            nextMilestone: nearest.milestone,
          ),
        );
      } else if (_filter.includeTbdInUpcoming) {
        final latest = conf.latestEdition;
        if (latest != null && latest.hasPendingTbd(nowUtc)) {
          items.add(
            CcfddlUpcomingItem(
              conference: conf,
              edition: latest,
              nextMilestone: null,
            ),
          );
        }
      }
    }

    items.sort((a, b) {
      if (a.isTbd != b.isTbd) return a.isTbd ? 1 : -1;
      if (!a.isTbd && !b.isTbd) {
        final cmp = a.nextMilestone!.utcTime!.compareTo(
          b.nextMilestone!.utcTime!,
        );
        if (cmp != 0) return cmp;
      }
      final rankCmp = _ccfRankOrder(a.conference.rank.ccf)
          .compareTo(_ccfRankOrder(b.conference.rank.ccf));
      if (rankCmp != 0) return rankCmp;
      return a.conference.title.compareTo(b.conference.title);
    });
    return items;
  }

  /// 全部会议目录（按 CCF 等级 A→B→C→N + 会议简称排序）。
  List<CcfddlConference> filteredConferences() {
    final list = [
      for (final conf in _conferences)
        if (_filter.matchesConference(conf, _searchQuery)) conf,
    ];
    list.sort((a, b) {
      final rankCmp = _ccfRankOrder(a.rank.ccf)
          .compareTo(_ccfRankOrder(b.rank.ccf));
      if (rankCmp != 0) return rankCmp;
      return a.title.compareTo(b.title);
    });
    return list;
  }

  /// 我的收藏列表：有未来截稿的按紧迫度排前，其余按等级+简称排序。
  List<
    ({
      CcfddlConference conference,
      CcfddlEdition? edition,
      CcfddlMilestone? nextMilestone,
    })
  >
  favoriteItems({DateTime? now}) {
    final nowUtc = (now ?? DateTime.now()).toUtc();
    final result =
        <
          ({
            CcfddlConference conference,
            CcfddlEdition? edition,
            CcfddlMilestone? nextMilestone,
          })
        >[];

    for (final conf in _conferences) {
      if (!_favoriteKeys.contains(conf.conferenceKey)) continue;

      final nearest = _nearestUpcomingOf(conf, nowUtc);
      result.add((
        conference: conf,
        edition: nearest?.edition ?? conf.latestEdition,
        nextMilestone: nearest?.milestone,
      ));
    }

    result.sort((a, b) {
      final aUtc = a.nextMilestone?.utcTime;
      final bUtc = b.nextMilestone?.utcTime;
      if (aUtc != null && bUtc != null) return aUtc.compareTo(bUtc);
      if (aUtc != null) return -1;
      if (bUtc != null) return 1;
      final rankCmp = _ccfRankOrder(a.conference.rank.ccf)
          .compareTo(_ccfRankOrder(b.conference.rank.ccf));
      if (rankCmp != 0) return rankCmp;
      return a.conference.title.compareTo(b.conference.title);
    });
    return result;
  }

  static ({CcfddlEdition edition, CcfddlMilestone milestone})?
  _nearestUpcomingOf(CcfddlConference conf, DateTime nowUtc) {
    CcfddlEdition? bestEdition;
    CcfddlMilestone? bestMilestone;
    for (final edition in conf.editions) {
      final next = edition.nextUpcomingSubmission(nowUtc);
      if (next != null &&
          (bestMilestone == null ||
              next.utcTime!.isBefore(bestMilestone.utcTime!))) {
        bestMilestone = next;
        bestEdition = edition;
      }
    }
    if (bestEdition == null || bestMilestone == null) return null;
    return (edition: bestEdition, milestone: bestMilestone);
  }

  static int _ccfRankOrder(String rank) => switch (rank.toUpperCase()) {
    'A' => 0,
    'B' => 1,
    'C' => 2,
    _ => 3,
  };
}
