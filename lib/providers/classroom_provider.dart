import 'dart:async';

import 'package:bugaoshan/scu_backend/core/scu_exceptions.dart';
import 'package:bugaoshan/scu_backend/zhjw/models/classroom_model.dart';
import 'package:bugaoshan/services/classroom/classroom_cache_repository.dart';
import 'package:bugaoshan/services/classroom/classroom_catalog_service.dart';
import 'package:bugaoshan/services/classroom/classroom_fetch_scheduler.dart';
import 'package:bugaoshan/services/classroom/classroom_search_models.dart';
import 'package:bugaoshan/services/classroom/classroom_search_service.dart';
import 'package:bugaoshan/services/classroom/classroom_warmup_controller.dart';
import 'package:bugaoshan/widgets/common/retryable_error_widget.dart';
import 'package:flutter/foundation.dart';

enum ClassroomLoadState { idle, loading, loaded, error }

/// 教室页面统一门面：目录、当前楼栋查询、搜索与预热状态。
///
/// 所有网络/缓存/调度细节都在 `services/classroom`；本类只做状态映射与
/// 页面兼容，保持既有公开 API 不变。
class ClassroomProvider extends ChangeNotifier {
  ClassroomProvider({
    required this.catalog,
    required this.cache,
    required this.scheduler,
    required this.search,
    required this.warmup,
  }) {
    _catalogListener = notifyListeners;
    catalog.addListener(_catalogListener);
    _events = scheduler.events.listen(_onFetchEvent);
  }

  static const _maxQueryResources = 30;

  final ClassroomCatalogService catalog;
  final ClassroomCacheRepository cache;
  final ClassroomFetchScheduler scheduler;
  final ClassroomSearchService search;
  final ClassroomWarmupController warmup;

  final Map<ClassroomCacheKey, _ClassroomQueryResource> _queryResources =
      <ClassroomCacheKey, _ClassroomQueryResource>{};

  late final VoidCallback _catalogListener;
  StreamSubscription<ClassroomFetchEvent>? _events;

  ClassroomCacheKey? _currentQuery;
  int _queryEpoch = 0;

  List<ClassroomCampus> get campuses => catalog.campuses;
  List<ClassroomBuilding> get buildings => catalog.buildings;

  ClassroomLoadState get indexState {
    switch (catalog.state) {
      case ClassroomCatalogState.idle:
        return ClassroomLoadState.idle;
      case ClassroomCatalogState.loading:
        return ClassroomLoadState.loading;
      case ClassroomCatalogState.loaded:
        return ClassroomLoadState.loaded;
      case ClassroomCatalogState.error:
        return ClassroomLoadState.error;
    }
  }

  LoadErrorType? get indexError {
    final error = catalog.lastError;
    if (error == null) return null;
    if (error is UnauthenticatedException) {
      return zhjwAuthErrorType(error);
    }
    return campusNetworkErrorType(LoadErrorType.loadFailed);
  }

  ClassroomLoadState get queryState => _currentQuery == null
      ? ClassroomLoadState.idle
      : _queryResources[_currentQuery]?.state ?? ClassroomLoadState.idle;

  LoadErrorType? get queryError =>
      _currentQuery == null ? null : _queryResources[_currentQuery]?.error;

  ClassroomQueryResult? get queryResult =>
      _currentQuery == null ? null : _queryResources[_currentQuery]?.result;

  bool get queryIsStale => _currentQuery == null
      ? false
      : _queryResources[_currentQuery]?.isStale ?? false;

  List<ClassroomBuilding> buildingsForCampus(String campusNumber) =>
      catalog.buildingsForCampus(campusNumber);

  Future<void> ensureIndex() => catalog.ensure();

  Future<void> loadIndex({bool forceRefresh = false}) =>
      forceRefresh ? catalog.refresh() : catalog.ensure();

  Future<void> queryAvailability({
    required ClassroomBuilding building,
    required String searchDate,
    bool forceRefresh = false,
  }) async {
    final key = ClassroomCacheKey(
      campusNumber: building.campusNumber,
      buildingNumber: building.teachingBuildingNumber,
      searchDate: searchDate,
    );
    _currentQuery = key;
    final epoch = _queryEpoch;
    final resource = _queryResources.putIfAbsent(
      key,
      _ClassroomQueryResource.new,
    );

    if (!forceRefresh) {
      final cached = cache.readMemory(key) ?? await cache.read(key);
      if (epoch != _queryEpoch || _currentQuery != key) return;
      if (cached != null) {
        resource.result = cached.result;
        resource.state = ClassroomLoadState.loaded;
        resource.error = null;
        resource.isStale = !cached.isFresh(DateTime.now());
        _evictOldestQueryResources();
        notifyListeners();
        if (resource.isStale) {
          unawaited(
            scheduler.request(
              key,
              priority: ClassroomFetchPriority.currentBuilding,
            ),
          );
        }
        return;
      }
    }

    resource.state = ClassroomLoadState.loading;
    resource.error = null;
    notifyListeners();
    final entry = await scheduler.request(
      key,
      priority: ClassroomFetchPriority.currentBuilding,
      forceRefresh: forceRefresh,
    );
    if (epoch != _queryEpoch || _currentQuery != key) return;
    if (entry != null) {
      resource.result = entry.result;
      resource.state = ClassroomLoadState.loaded;
      resource.error = null;
      resource.isStale = false;
    } else if (resource.state != ClassroomLoadState.error) {
      resource.state = ClassroomLoadState.error;
      resource.error = LoadErrorType.loadFailed;
    }
    _evictOldestQueryResources();
    notifyListeners();
  }

  void clearCurrentQuery() {
    _currentQuery = null;
    notifyListeners();
  }

  void clear() {
    _queryEpoch++;
    _currentQuery = null;
    _queryResources.clear();
    catalog.clear();
    unawaited(cache.clear());
    scheduler.bumpGeneration();
    search.clear();
    warmup.cancel();
    notifyListeners();
  }

  ValueListenable<ClassroomSearchState> get searchState => search.state;

  ValueListenable<ClassroomWarmupProgress> get warmupProgress =>
      warmup.progress;

  void ensureWarmupForToday() => warmup.startForToday();

  void updateSearch({
    required String rawQuery,
    required String campusNumber,
    required String searchDate,
  }) {
    search.search(rawQuery, campusNumber: campusNumber, searchDate: searchDate);
  }

  void clearSearch() => search.clear();

  void retrySearchGroup(String buildingNumber) =>
      search.retryGroup(buildingNumber);

  void refreshSearch() => search.refresh();

  void _onFetchEvent(ClassroomFetchEvent event) {
    final key = event.key;
    if (_currentQuery != key) return;
    final resource = _queryResources[key];
    if (resource == null) return;
    if (event is ClassroomFetchCompleted) {
      resource.result = event.entry.result;
      resource.state = ClassroomLoadState.loaded;
      resource.error = null;
      resource.isStale = false;
      notifyListeners();
    } else if (event is ClassroomFetchFailed) {
      if (resource.result != null) {
        // 过期数据仍在展示：刷新失败只保留旧结果，不把整页打成错误。
        resource.isStale = true;
      } else {
        resource.state = ClassroomLoadState.error;
        resource.error = _mapFetchError(event.error);
      }
      notifyListeners();
    }
  }

  static LoadErrorType _mapFetchError(Object error) {
    if (error is UnauthenticatedException) {
      return zhjwAuthErrorType(error);
    }
    return LoadErrorType.loadFailed;
  }

  void _evictOldestQueryResources() {
    if (_queryResources.length <= _maxQueryResources) return;
    final keys = _queryResources.keys.toList();
    for (final key in keys) {
      if (_queryResources.length <= _maxQueryResources) break;
      if (key == _currentQuery) continue;
      _queryResources.remove(key);
    }
  }

  @override
  void dispose() {
    catalog.removeListener(_catalogListener);
    unawaited(_events?.cancel());
    super.dispose();
  }
}

class _ClassroomQueryResource {
  ClassroomLoadState state = ClassroomLoadState.idle;
  ClassroomQueryResult? result;
  LoadErrorType? error;
  bool isStale = false;
}
