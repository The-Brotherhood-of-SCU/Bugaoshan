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

  bool get isActive => activeDimensionCount > 0;

  int get activeDimensionCount =>
      (categories.isNotEmpty ? 1 : 0) +
      (ccfRanks.isNotEmpty ? 1 : 0) +
      (coreRanks.isNotEmpty ? 1 : 0) +
      (thcplRanks.isNotEmpty ? 1 : 0) +
      (includeTbdInUpcoming ? 1 : 0);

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

/// 三个页签使用同一种卡片数据。没有已知投稿时间时仍可展示最新届次。
typedef CcfddlListItem = ({
  CcfddlConference conference,
  CcfddlEdition? edition,
  CcfddlMilestone? nextMilestone,
});

/// 首次打开时读取文件缓存，超过 6 小时在后台刷新。
class CcfddlProvider extends ChangeNotifier {
  static const String _tag = 'CcfddlProvider';
  static const Duration _staleThreshold = Duration(hours: 6);

  final CcfddlService _service;

  List<CcfddlConference> _conferences = const [];
  Set<String> _favoriteKeys = <String>{};
  CcfddlFilter _filter = CcfddlFilter.empty;
  String _searchQuery = '';
  bool _displayUtc8 = true;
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
  bool get hasFavorites => _favoriteKeys.isNotEmpty;
  CcfddlFilter get filter => _filter;
  String get searchQuery => _searchQuery;
  bool get displayUtc8 => _displayUtc8;
  bool get isLoading => isRefreshing && _conferences.isEmpty;
  bool get isRefreshing => _inFlightRefresh != null;
  LoadErrorType? get error => _error;
  DateTime? get lastUpdated => _service.lastUpdated;

  bool isFavorite(String conferenceKey) =>
      _favoriteKeys.contains(conferenceKey);

  Future<void> ensureLoaded() =>
      _inFlightLoad ??= _loadInitial().whenComplete(() {
        _inFlightLoad = null;
      });

  Future<void> _loadInitial() async {
    if (_conferences.isEmpty) {
      final cached = await _service.loadCachedConferences();
      if (_disposed || _conferences.isNotEmpty) return;
      if (cached == null || cached.isEmpty) {
        await refresh();
        return;
      }
      _conferences = cached;
      _error = null;
      _notify();
    }
    final updated = _service.lastUpdated;
    if (updated == null ||
        DateTime.now().difference(updated) > _staleThreshold) {
      unawaited(refresh(silent: true));
    }
  }

  /// 静默刷新与手动刷新共享同一次请求及其结果。
  Future<bool> refresh({bool silent = false}) {
    if (_disposed) return Future.value(false);
    final pending = _inFlightRefresh;
    if (pending != null) return pending;

    _error = null;
    final request = _performRefresh().whenComplete(() {
      _inFlightRefresh = null;
      _notify();
    });
    _inFlightRefresh = request;
    if (!silent) _notify();
    return request;
  }

  Future<bool> _performRefresh() async {
    try {
      final fresh = await _service.fetchRemoteConferences();
      if (_disposed) return false;
      _conferences = fresh;
      _error = null;
      return true;
    } catch (e, stackTrace) {
      AppLog.e(_tag, '刷新 CCFDDL 数据失败', error: e, stackTrace: stackTrace);
      if (!_disposed && _conferences.isEmpty) {
        _error = LoadErrorType.networkError;
      }
      return false;
    }
  }

  Future<void> toggleFavorite(String conferenceKey) async {
    final previous = _favoriteKeys;
    final next = Set<String>.from(previous);
    if (!next.remove(conferenceKey)) {
      next.add(conferenceKey);
    }
    _favoriteKeys = next;
    _notify();
    try {
      await _service.saveFavoriteKeys(next);
    } catch (e, stackTrace) {
      AppLog.e(_tag, '保存 CCFDDL 收藏失败', error: e, stackTrace: stackTrace);
      if (!_disposed && setEquals(_favoriteKeys, next)) {
        _favoriteKeys = previous;
        _notify();
      }
    }
  }

  Future<void> setDisplayUtc8(bool value) async {
    if (_displayUtc8 == value) return;
    final previous = _displayUtc8;
    _displayUtc8 = value;
    _notify();
    try {
      await _service.saveDisplayUtc8(value);
    } catch (e, stackTrace) {
      AppLog.e(_tag, '保存 CCFDDL 时区偏好失败', error: e, stackTrace: stackTrace);
      if (!_disposed && _displayUtc8 == value) {
        _displayUtc8 = previous;
        _notify();
      }
    }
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
      final submission = _nearestItem(conf, nowUtc).nextMilestone?.utcTime;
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

  Iterable<CcfddlConference> get _matching =>
      _conferences.where((c) => _filter.matchesConference(c, _searchQuery));

  List<CcfddlListItem> upcomingItems({DateTime? now}) {
    final nowUtc = (now ?? DateTime.now()).toUtc();
    final items = <CcfddlListItem>[];
    for (final conf in _matching) {
      final item = _nearestItem(conf, nowUtc);
      if (item.nextMilestone != null ||
          (_filter.includeTbdInUpcoming &&
              (item.edition?.hasPendingTbd(nowUtc) ?? false))) {
        items.add(item);
      }
    }
    return items..sort(_compareDeadlines);
  }

  /// 目录显示最新一届；即将截稿和收藏则在所有届次中选择最近的投稿节点。
  List<CcfddlListItem> allItems({DateTime? now}) {
    final nowUtc = (now ?? DateTime.now()).toUtc();
    final conferences = _matching.toList()..sort(_compareConferences);
    return [
      for (final conf in conferences)
        (
          conference: conf,
          edition: conf.latestEdition,
          nextMilestone:
              conf.latestEdition?.nextUpcomingSubmission(nowUtc) ??
              conf.latestEdition?.latestSubmission,
        ),
    ];
  }

  List<CcfddlListItem> favoriteItems({DateTime? now}) {
    final nowUtc = (now ?? DateTime.now()).toUtc();
    return [
      for (final conf in _conferences)
        if (isFavorite(conf.conferenceKey)) _nearestItem(conf, nowUtc),
    ]..sort(_compareDeadlines);
  }

  static CcfddlListItem _nearestItem(CcfddlConference conf, DateTime nowUtc) {
    var edition = conf.latestEdition;
    CcfddlMilestone? best;
    for (final candidate in conf.editions) {
      final next = candidate.nextUpcomingSubmission(nowUtc);
      if (next != null &&
          (best == null || next.utcTime!.isBefore(best.utcTime!))) {
        best = next;
        edition = candidate;
      }
    }
    return (conference: conf, edition: edition, nextMilestone: best);
  }

  static int _compareDeadlines(CcfddlListItem a, CcfddlListItem b) {
    final aUtc = a.nextMilestone?.utcTime;
    final bUtc = b.nextMilestone?.utcTime;
    if (aUtc != null && bUtc == null) return -1;
    if (aUtc == null && bUtc != null) return 1;
    if (aUtc != null && bUtc != null && aUtc != bUtc) {
      return aUtc.compareTo(bUtc);
    }
    return _compareConferences(a.conference, b.conference);
  }

  static int _compareConferences(CcfddlConference a, CcfddlConference b) {
    final rank = _ccfRankOrder(a.rank.ccf).compareTo(_ccfRankOrder(b.rank.ccf));
    return rank != 0 ? rank : a.title.compareTo(b.title);
  }

  static int _ccfRankOrder(String rank) => switch (rank.toUpperCase()) {
    'A' => 0,
    'B' => 1,
    'C' => 2,
    _ => 3,
  };
}
