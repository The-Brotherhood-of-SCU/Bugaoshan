import 'dart:async';

import 'package:bugaoshan/scu_backend/core/scu_exceptions.dart';
import 'package:bugaoshan/scu_backend/zhjw/models/classroom_model.dart';
import 'package:bugaoshan/services/classroom/classroom_building_resolver.dart';
import 'package:bugaoshan/services/classroom/classroom_cache_repository.dart';
import 'package:bugaoshan/services/classroom/classroom_catalog_service.dart';
import 'package:bugaoshan/services/classroom/classroom_fetch_scheduler.dart';
import 'package:bugaoshan/services/classroom/classroom_search_models.dart';
import 'package:bugaoshan/utils/classroom_search_parser.dart';
import 'package:bugaoshan/utils/load_error_type.dart';
import 'package:flutter/foundation.dart';

/// 搜索编排：防抖、楼栋解析、缓存优先、分组、部分失败与单组重试。
class ClassroomSearchService {
  ClassroomSearchService({
    required this.cache,
    required this.scheduler,
    required this.catalog,
    this.resolver = const ClassroomBuildingResolver(),
    this.debounce = const Duration(milliseconds: 400),
    DateTime Function()? clock,
  }) : _clock = clock ?? DateTime.now {
    _subscription = scheduler.events.listen(_onFetchEvent);
    catalog.addListener(_onCatalogChanged);
  }

  final ClassroomSearchCache cache;
  final ClassroomFetchScheduler scheduler;
  final ClassroomCatalogService catalog;
  final ClassroomBuildingResolver resolver;
  final Duration debounce;
  final DateTime Function() _clock;

  final ValueNotifier<ClassroomSearchState> _state =
      ValueNotifier<ClassroomSearchState>(ClassroomSearchState.idle);
  final Map<ClassroomCacheKey, ClassroomBuilding> _pending =
      <ClassroomCacheKey, ClassroomBuilding>{};
  final Set<ClassroomCacheKey> _backgroundRefreshes = <ClassroomCacheKey>{};

  StreamSubscription<ClassroomFetchEvent>? _subscription;
  Timer? _debounceTimer;
  ClassroomSearchQuery? _query;
  ClassroomSearchScope? _scope;
  List<ClassroomSearchGroup> _groups = <ClassroomSearchGroup>[];
  List<ClassroomBuilding> _candidates = <ClassroomBuilding>[];
  String _roomQuery = '';
  var _generation = 0;
  var _unsupported = false;
  var _refreshing = false;
  var _awaitingCatalog = false;
  String? _pendingRaw;
  bool _disposed = false;

  /// 纯房号形态：可带一个座号字母，其余全是数字（如 `A101` / `101`）。
  static final RegExp _roomNumberPattern = RegExp(r'^[A-Z]?\d{1,4}$');

  ValueListenable<ClassroomSearchState> get state => _state;

  void search(
    String raw, {
    required String campusNumber,
    required String searchDate,
  }) {
    if (_disposed) return;
    _generation++;
    _debounceTimer?.cancel();
    // 新输入立即取代仍在等待目录的旧查询，避免目录加载后回放旧关键词。
    _awaitingCatalog = false;
    _pendingRaw = null;
    final scope = ClassroomSearchScope(
      campusNumber: campusNumber,
      searchDate: searchDate,
    );
    final scopeChanged = _scope != null && _scope != scope;
    _scope = scope;
    _pending.clear();
    _backgroundRefreshes.clear();
    if (scopeChanged) {
      _groups = <ClassroomSearchGroup>[];
      _candidates = <ClassroomBuilding>[];
      _query = null;
      _unsupported = false;
      _refreshing = false;
      _state.value = ClassroomSearchState(
        query: null,
        scope: scope,
        status: ClassroomSearchStatus.loading,
        groups: const <ClassroomSearchGroup>[],
        candidates: const <ClassroomBuilding>[],
        pendingGroups: 0,
        isRefreshing: false,
        error: null,
      );
    }
    final trimmed = raw.trim();
    if (trimmed.isEmpty) {
      _clearInternal();
      return;
    }
    final generation = _generation;
    _debounceTimer = Timer(debounce, () {
      unawaited(_run(generation, trimmed, scope));
    });
  }

  void refresh() {
    final scope = _scope;
    if (_disposed || scope == null) return;
    if (_groups.isEmpty) return;
    _refreshing = true;
    for (final group in _groups) {
      final key = _keyOf(group.building, scope);
      if (_pending.containsKey(key)) continue;
      _pending[key] = group.building;
      _backgroundRefreshes.add(key);
      unawaited(
        _fetch(
          _generation,
          key,
          priority: ClassroomFetchPriority.search,
          forceRefresh: true,
          background: true,
        ),
      );
    }
    _emit();
  }

  void retryGroup(String buildingNumber) {
    final scope = _scope;
    if (_disposed || scope == null) return;
    ClassroomSearchGroup? target;
    for (final group in _groups) {
      if (group.building.teachingBuildingNumber == buildingNumber) {
        target = group;
        break;
      }
    }
    if (target == null) return;
    final key = _keyOf(target.building, scope);
    _pending[key] = target.building;
    _backgroundRefreshes.remove(key);
    _groups = <ClassroomSearchGroup>[
      for (final group in _groups)
        if (identical(group, target))
          ClassroomSearchGroup(
            building: group.building,
            result: group.result,
            rooms: group.rooms,
            status: ClassroomSearchGroupStatus.loading,
            isStale: group.isStale,
          )
        else
          group,
    ];
    unawaited(
      _fetch(
        _generation,
        key,
        priority: ClassroomFetchPriority.search,
        forceRefresh: true,
      ),
    );
    _emit();
  }

  void clear() {
    if (_disposed) return;
    _generation++;
    _debounceTimer?.cancel();
    _debounceTimer = null;
    _pending.clear();
    _backgroundRefreshes.clear();
    _groups = <ClassroomSearchGroup>[];
    _candidates = <ClassroomBuilding>[];
    _query = null;
    _scope = null;
    _roomQuery = '';
    _unsupported = false;
    _refreshing = false;
    _awaitingCatalog = false;
    _pendingRaw = null;
    _state.value = ClassroomSearchState.idle;
  }

  void dispose() {
    if (_disposed) return;
    _disposed = true;
    _debounceTimer?.cancel();
    _debounceTimer = null;
    _generation++;
    _pending.clear();
    _backgroundRefreshes.clear();
    _groups = <ClassroomSearchGroup>[];
    _candidates = <ClassroomBuilding>[];
    _query = null;
    _roomQuery = '';
    _unsupported = false;
    _refreshing = false;
    _awaitingCatalog = false;
    _pendingRaw = null;
    unawaited(_subscription?.cancel());
    catalog.removeListener(_onCatalogChanged);
    _state.dispose();
  }

  /// 目录就绪后重跑等待中的查询（避免「目录未加载」被误判成「暂不支持」）。
  void _onCatalogChanged() {
    if (_disposed || !_awaitingCatalog) return;
    if (catalog.state != ClassroomCatalogState.loaded) return;
    final raw = _pendingRaw;
    final scope = _scope;
    if (raw == null || scope == null) return;
    _awaitingCatalog = false;
    _pendingRaw = null;
    _generation++;
    unawaited(_run(_generation, raw, scope));
  }

  Future<void> _run(
    int generation,
    String raw,
    ClassroomSearchScope scope,
  ) async {
    if (_disposed || generation != _generation) return;
    _awaitingCatalog = false;
    _pendingRaw = null;
    final campus = _campusFor(scope.campusNumber);
    final query = ClassroomSearchParser.parse(
      raw,
      campusKeyword: campus?.campusName,
    );
    _query = query;
    _unsupported = false;
    _candidates = <ClassroomBuilding>[];
    if (query.isTooShort) {
      _groups = <ClassroomSearchGroup>[];
      _pending.clear();
      _backgroundRefreshes.clear();
      _emit();
      return;
    }
    // 目录未就绪：保持 loading，不发请求、不误判为「暂不支持」，加载完成后重跑。
    if (!catalog.catalog.value.loaded) {
      _awaitingCatalog = true;
      _pendingRaw = raw;
      _groups = <ClassroomSearchGroup>[];
      _pending.clear();
      _backgroundRefreshes.clear();
      _refreshing = false;
      if (catalog.state == ClassroomCatalogState.idle) {
        unawaited(catalog.ensure());
      }
      _emit();
      return;
    }
    final campusBuildings = catalog.buildingsForCampus(scope.campusNumber);
    final match = resolver.resolve(
      query: query,
      campusNumber: scope.campusNumber,
      campusBuildings: campusBuildings,
    );
    // 纯房号（如 `A101`）没有楼栋别名：目标集合是该校区全部楼栋，而不是「暂不支持」。
    final roomOnly =
        query.buildingReference == null &&
        _roomNumberPattern.hasMatch(query.normalized);
    if (match.kind == ClassroomBuildingMatchKind.none && !roomOnly) {
      _unsupported = true;
      _candidates = match.candidates;
      _groups = <ClassroomSearchGroup>[];
      _pending.clear();
      _backgroundRefreshes.clear();
      _emit();
      return;
    }
    final targets = match.kind == ClassroomBuildingMatchKind.none
        ? <ClassroomBuilding>[
            for (final building in campusBuildings)
              if (!building.teachingBuildingName.contains('虚拟')) building,
          ]
        : match.matches;
    _roomQuery = match.roomQuery;
    _groups = <ClassroomSearchGroup>[];
    _pending.clear();
    _backgroundRefreshes.clear();
    _refreshing = false;
    final keys = <ClassroomCacheKey>[
      for (final building in targets) _keyOf(building, scope),
    ];
    final entries = await cache.readMany(keys);
    if (_disposed || generation != _generation) return;
    for (final building in targets) {
      final key = _keyOf(building, scope);
      final entry = entries[key];
      if (entry == null) {
        _groups.add(
          ClassroomSearchGroup(
            building: building,
            result: null,
            rooms: const <ClassroomInfo>[],
            status: ClassroomSearchGroupStatus.loading,
            isStale: false,
          ),
        );
        _pending[key] = building;
        unawaited(
          _fetch(generation, key, priority: ClassroomFetchPriority.search),
        );
      } else {
        final stale = !entry.isFresh(_clock());
        _groups.add(
          ClassroomSearchGroup(
            building: building,
            result: entry.result,
            rooms: _filterRooms(entry.result, match.roomQuery),
            status: stale
                ? ClassroomSearchGroupStatus.stale
                : ClassroomSearchGroupStatus.ready,
            isStale: stale,
          ),
        );
        if (stale) {
          _refreshing = true;
          _pending[key] = building;
          _backgroundRefreshes.add(key);
          unawaited(
            _fetch(
              generation,
              key,
              priority: ClassroomFetchPriority.staleRefresh,
              forceRefresh: true,
              background: true,
            ),
          );
        }
      }
    }
    _emit();
  }

  Future<void> _fetch(
    int generation,
    ClassroomCacheKey key, {
    required ClassroomFetchPriority priority,
    bool forceRefresh = false,
    bool background = false,
  }) async {
    final entry = await scheduler.request(
      key,
      priority: priority,
      forceRefresh: forceRefresh,
    );
    if (_disposed || generation != _generation) return;
    if (!_pending.containsKey(key)) return;
    _pending.remove(key);
    if (background) {
      _backgroundRefreshes.remove(key);
      _refreshing = _backgroundRefreshes.isNotEmpty;
    }
    if (entry != null) {
      _applyEntry(key, entry);
    }
  }

  void _onFetchEvent(ClassroomFetchEvent event) {
    if (_disposed) return;
    final building = _pending[event.key];
    if (building == null) return;
    if (event is ClassroomFetchFailed) {
      _pending.remove(event.key);
      final background = _backgroundRefreshes.remove(event.key);
      if (background) {
        _refreshing = _backgroundRefreshes.isNotEmpty;
        _emit();
        return;
      }
      _groups = <ClassroomSearchGroup>[
        for (final group in _groups)
          if (group.building.teachingBuildingNumber ==
              building.teachingBuildingNumber)
            ClassroomSearchGroup(
              building: group.building,
              result: group.result,
              rooms: group.rooms,
              status: ClassroomSearchGroupStatus.error,
              isStale: group.isStale,
              error: _mapError(event.error),
            )
          else
            group,
      ];
      _emit();
    }
  }

  void _applyEntry(ClassroomCacheKey key, ClassroomCacheEntry entry) {
    _groups = <ClassroomSearchGroup>[
      for (final group in _groups)
        if (group.building.teachingBuildingNumber == entry.key.buildingNumber)
          ClassroomSearchGroup(
            building: group.building,
            result: entry.result,
            rooms: _filterRooms(entry.result, _roomQuery),
            status: ClassroomSearchGroupStatus.ready,
            isStale: false,
          )
        else
          group,
    ];
    if (_backgroundRefreshes.isEmpty) _refreshing = false;
    _emit();
  }

  void _emit() {
    if (_disposed) return;
    final query = _query;
    final scope = _scope;
    final loadingCount = _groups
        .where((group) => group.status == ClassroomSearchGroupStatus.loading)
        .length;
    final errorCount = _groups
        .where((group) => group.status == ClassroomSearchGroupStatus.error)
        .length;
    final totalRooms = _groups.fold<int>(
      0,
      (sum, group) => sum + group.rooms.length,
    );

    ClassroomSearchStatus status;
    if (scope == null) {
      status = ClassroomSearchStatus.idle;
    } else if (query == null) {
      status = ClassroomSearchStatus.loading;
    } else if (query.isTooShort) {
      status = ClassroomSearchStatus.tooShort;
    } else if (_unsupported) {
      status = ClassroomSearchStatus.unsupportedBuilding;
    } else if (_awaitingCatalog) {
      status = ClassroomSearchStatus.loading;
    } else if (_groups.isEmpty) {
      status = ClassroomSearchStatus.empty;
    } else if (loadingCount > 0) {
      status = ClassroomSearchStatus.loading;
    } else if (errorCount == _groups.length) {
      status = ClassroomSearchStatus.failure;
    } else if (errorCount > 0) {
      status = ClassroomSearchStatus.partialFailure;
    } else if (totalRooms == 0) {
      status = ClassroomSearchStatus.empty;
    } else {
      status = ClassroomSearchStatus.ready;
    }

    final sorted = List<ClassroomSearchGroup>.of(_groups)
      ..sort((a, b) {
        final byStatus = _statusRank(a.status).compareTo(_statusRank(b.status));
        if (byStatus != 0) return byStatus;
        final byRooms = b.rooms.length.compareTo(a.rooms.length);
        if (byRooms != 0) return byRooms;
        return a.building.teachingBuildingName.compareTo(
          b.building.teachingBuildingName,
        );
      });

    LoadErrorType? error;
    if (errorCount > 0 && errorCount == _groups.length) {
      for (final group in _groups) {
        if (group.error != null) {
          error = group.error;
          break;
        }
      }
    }

    _state.value = ClassroomSearchState(
      query: query,
      scope: scope,
      status: status,
      groups: List<ClassroomSearchGroup>.unmodifiable(sorted),
      candidates: List<ClassroomBuilding>.unmodifiable(_candidates),
      pendingGroups: loadingCount,
      isRefreshing: _refreshing,
      error: error,
    );
  }

  static int _statusRank(ClassroomSearchGroupStatus status) {
    switch (status) {
      case ClassroomSearchGroupStatus.ready:
        return 0;
      case ClassroomSearchGroupStatus.stale:
        return 1;
      case ClassroomSearchGroupStatus.loading:
        return 2;
      case ClassroomSearchGroupStatus.error:
        return 3;
    }
  }

  static List<ClassroomInfo> _filterRooms(
    ClassroomQueryResult result,
    String roomQuery,
  ) {
    final rooms = roomQuery.isEmpty
        ? result.classrooms
        : result.classrooms.where((room) {
            final name = ClassroomSearchParser.normalizeRoom(
              room.classroomName,
            );
            final number = ClassroomSearchParser.normalizeRoom(
              room.classroomNumber,
            );
            return name.contains(roomQuery) || number.contains(roomQuery);
          }).toList();
    return List<ClassroomInfo>.of(rooms)
      ..sort((a, b) => a.classroomName.compareTo(b.classroomName));
  }

  ClassroomCampus? _campusFor(String campusNumber) {
    for (final campus in catalog.campuses) {
      if (campus.campusNumber == campusNumber) return campus;
    }
    return null;
  }

  static ClassroomCacheKey _keyOf(
    ClassroomBuilding building,
    ClassroomSearchScope scope,
  ) => ClassroomCacheKey(
    campusNumber: building.campusNumber,
    buildingNumber: building.teachingBuildingNumber,
    searchDate: scope.searchDate,
  );

  static LoadErrorType _mapError(Object error) {
    if (error is UnauthenticatedException) {
      return error.undergradOnly
          ? LoadErrorType.undergradOnly
          : LoadErrorType.sessionExpired;
    }
    return LoadErrorType.loadFailed;
  }

  void _clearInternal() {
    _groups = <ClassroomSearchGroup>[];
    _candidates = <ClassroomBuilding>[];
    _query = null;
    _unsupported = false;
    _refreshing = false;
    _awaitingCatalog = false;
    _pendingRaw = null;
    _state.value = ClassroomSearchState(
      query: null,
      scope: _scope,
      status: ClassroomSearchStatus.idle,
      groups: const <ClassroomSearchGroup>[],
      candidates: const <ClassroomBuilding>[],
      pendingGroups: 0,
      isRefreshing: false,
      error: null,
    );
  }
}
