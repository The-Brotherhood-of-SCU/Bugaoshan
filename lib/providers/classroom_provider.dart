import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:bugaoshan/scu_backend/zhjw/models/classroom_model.dart';
import 'package:bugaoshan/scu_backend/zhjw/zhjw_api_service.dart';
import 'package:bugaoshan/scu_backend/core/scu_exceptions.dart';
import 'package:bugaoshan/utils/app_log.dart';
import 'package:bugaoshan/utils/calendar_location_mapper.dart';
import 'package:bugaoshan/widgets/common/retryable_error_widget.dart';

enum ClassroomLoadState { idle, loading, loaded, error }

/// 搜索结果中的一个楼栋分组。
class ClassroomSearchGroup {
  ClassroomSearchGroup(this.building);

  final ClassroomBuilding building;
  ClassroomLoadState state = ClassroomLoadState.idle;
  ClassroomQueryResult? result;
  List<ClassroomInfo> rooms = const [];
  LoadErrorType? error;
}

class ClassroomProvider extends ChangeNotifier {
  static const String _tag = 'ClassroomProvider';

  ClassroomProvider(this._api);

  /// 查询结果按 (校区, 楼栋, 日期) 缓存；搜索命中楼栋会复用这里的完整楼栋数据。
  /// 一次全校区搜索可能写入多个楼栋，故上限从 30 提高到 60。
  static const _maxQueryResources = 60;

  /// 按楼栋查询的并发上限。
  static const _searchConcurrency = 3;

  final ZhjwApiService _api;
  final Map<_ClassroomQueryKey, _ClassroomQueryResource> _queryResources = {};
  String? _discoveryCampus;
  String? _discoveryToken;
  String? _discoveryDate;
  List<ClassroomInfo>? _discoveryRooms;

  List<ClassroomCampus> _campuses = const [];
  List<ClassroomBuilding> _buildings = const [];
  ClassroomLoadState _indexState = ClassroomLoadState.idle;
  LoadErrorType? _indexError;

  _ClassroomQueryKey? _currentQuery;
  int _indexGeneration = 0;
  int _queryEpoch = 0;

  String? _searchDate;
  String _searchRoomKey = '';
  ClassroomLoadState _searchState = ClassroomLoadState.idle;
  LoadErrorType? _searchError;
  List<ClassroomSearchGroup> _searchGroups = const [];
  int _searchGeneration = 0;
  int _activeAvailabilityFetches = 0;
  final List<Completer<void>> _availabilityWaiters = [];

  List<ClassroomCampus> get campuses => _campuses;
  List<ClassroomBuilding> get buildings => _buildings;
  ClassroomLoadState get indexState => _indexState;
  LoadErrorType? get indexError => _indexError;
  ClassroomLoadState get queryState => _currentQuery == null
      ? ClassroomLoadState.idle
      : _queryResources[_currentQuery]?.state ?? ClassroomLoadState.idle;
  LoadErrorType? get queryError =>
      _currentQuery == null ? null : _queryResources[_currentQuery]?.error;
  ClassroomQueryResult? get queryResult =>
      _currentQuery == null ? null : _queryResources[_currentQuery]?.result;

  ClassroomLoadState get searchState => _searchState;
  LoadErrorType? get searchError => _searchError;

  /// 已产出结果的分组（有房间或失败）。加载中页面据此逐组渲染，
  /// 不必等所有楼栋跑完；空结果分组自然不展示。
  List<ClassroomSearchGroup> get searchGroups => _searchGroups
      .where(
        (group) =>
            group.state == ClassroomLoadState.error || group.rooms.isNotEmpty,
      )
      .toList(growable: false);

  List<ClassroomBuilding> buildingsForCampus(String campusNumber) => _buildings
      .where((building) => building.campusNumber == campusNumber)
      .toList(growable: false);

  Future<void> ensureIndex() => loadIndex();

  Future<void> loadIndex({bool forceRefresh = false}) async {
    if (_indexState == ClassroomLoadState.loading) return;
    if (!forceRefresh && _indexState == ClassroomLoadState.loaded) return;

    final generation = ++_indexGeneration;
    _indexState = ClassroomLoadState.loading;
    _indexError = null;
    notifyListeners();
    try {
      final result = await _api.fetchClassroomIndex();
      if (generation != _indexGeneration) return;
      _campuses = result.campuses;
      _buildings = result.buildings;
      _indexState = ClassroomLoadState.loaded;
    } on UnauthenticatedException catch (e, logStackTrace) {
      AppLog.e(_tag, 'loadIndex 失败', error: e, stackTrace: logStackTrace);
      if (generation != _indexGeneration) return;
      _indexState = ClassroomLoadState.error;
      _indexError = zhjwAuthErrorType(e);
    } catch (error, logStackTrace) {
      AppLog.e(_tag, 'loadIndex 失败', error: error, stackTrace: logStackTrace);
      if (generation != _indexGeneration) return;

      _indexState = ClassroomLoadState.error;
      _indexError = campusNetworkErrorType(LoadErrorType.loadFailed);
    }
    notifyListeners();
  }

  Future<void> queryAvailability({
    required ClassroomBuilding building,
    required String searchDate,
    bool forceRefresh = false,
  }) {
    _currentQuery = _ClassroomQueryKey(
      campusNumber: building.campusNumber,
      buildingNumber: building.teachingBuildingNumber,
      searchDate: searchDate,
    );
    return _ensureAvailability(
      building: building,
      searchDate: searchDate,
      forceRefresh: forceRefresh,
      notifyCurrent: true,
    ).then((_) {});
  }

  /// 读取/抓取一个 (校区, 楼栋, 日期) 的完整楼栋数据。
  /// 不写 [_currentQuery]，房间视图与搜索可以安全共用。
  ///
  /// [stillWanted] 为 false 且无其他等待者时作废、不发请求。
  Future<_ClassroomQueryResource> _ensureAvailability({
    required ClassroomBuilding building,
    required String searchDate,
    bool forceRefresh = false,
    bool notifyCurrent = false,
    bool Function()? stillWanted,
  }) {
    final key = _ClassroomQueryKey(
      campusNumber: building.campusNumber,
      buildingNumber: building.teachingBuildingNumber,
      searchDate: searchDate,
    );
    final resource = _queryResources.putIfAbsent(
      key,
      _ClassroomQueryResource.new,
    );
    _evictOldestQueryResources();
    // 访问即挪到迭代序末尾（LRU），常用楼栋不会被全校区搜索挤掉。
    _queryResources
      ..remove(key)
      ..[key] = resource;

    if (!forceRefresh && resource.result != null) {
      resource.state = ClassroomLoadState.loaded;
      resource.error = null;
      if (notifyCurrent && _currentQuery == key) notifyListeners();
      return Future.value(resource);
    }

    resource.waiters++;
    Future<_ClassroomQueryResource> track(Future<void> future) =>
        future.then((_) => resource).whenComplete(() => resource.waiters--);

    final inFlight = resource.inFlight;
    if (inFlight != null) {
      if (notifyCurrent && _currentQuery == key) notifyListeners();
      return track(inFlight);
    }

    final completer = Completer<void>();
    resource.inFlight = completer.future;
    resource.state = ClassroomLoadState.loading;
    resource.error = null;
    if (notifyCurrent && _currentQuery == key) notifyListeners();
    final epoch = _queryEpoch;
    unawaited(
      _loadAvailability(
        key: key,
        building: building,
        resource: resource,
        epoch: epoch,
        stillWanted: stillWanted,
        urgent: notifyCurrent,
        completer: completer,
      ),
    );
    return track(completer.future);
  }

  /// 按 LRU 访问序淘汰最久未使用的查询缓存，保留当前房间视图查询。
  void _evictOldestQueryResources() {
    if (_queryResources.length <= _maxQueryResources) return;
    final keys = _queryResources.keys.toList();
    for (final key in keys) {
      if (_queryResources.length <= _maxQueryResources) break;
      if (key == _currentQuery) continue;
      _queryResources.remove(key);
    }
  }

  /// 全局限制同时进行的教务可用性请求数，避免搜索/发现/房间视图叠加超限。
  ///
  /// 任务闭包拿到槽位后自行决定是否作废（抛 [_CancelledFetch]）；[urgent] 让用户查询插队。
  Future<T> _withAvailabilitySlot<T>(
    Future<T> Function() task, {
    bool urgent = false,
  }) async {
    if (_activeAvailabilityFetches >= _searchConcurrency) {
      final waiter = Completer<void>();
      if (urgent) {
        _availabilityWaiters.insert(0, waiter);
      } else {
        _availabilityWaiters.add(waiter);
      }
      await waiter.future;
    }
    _activeAvailabilityFetches++;
    try {
      return await task();
    } finally {
      _activeAvailabilityFetches--;
      if (_availabilityWaiters.isNotEmpty) {
        _availabilityWaiters.removeAt(0).complete();
      }
    }
  }

  Future<void> _loadAvailability({
    required _ClassroomQueryKey key,
    required ClassroomBuilding building,
    required _ClassroomQueryResource resource,
    required int epoch,
    bool Function()? stillWanted,
    bool urgent = false,
    required Completer<void> completer,
  }) async {
    try {
      final result = await _withAvailabilitySlot(() {
        final wanted = (stillWanted?.call() ?? true) || resource.waiters > 1;
        if (epoch != _queryEpoch || !wanted) throw const _CancelledFetch();
        return _api.fetchClassroomAvailability(
          campusNumber: building.campusNumber,
          buildingNumber: building.teachingBuildingNumber,
          searchDate: key.searchDate,
        );
      }, urgent: urgent);
      if (epoch != _queryEpoch) return;
      resource.result = result;
      resource.state = ClassroomLoadState.loaded;
      resource.error = null;
    } on _CancelledFetch {
      // 已被换词/登出作废：不写缓存、不算失败；有旧结果则保持 loaded。
      resource.state = resource.result == null
          ? ClassroomLoadState.idle
          : ClassroomLoadState.loaded;
      resource.error = null;
    } on UnauthenticatedException catch (e, logStackTrace) {
      AppLog.e(
        _tag,
        '_loadAvailability 失败',
        error: e,
        stackTrace: logStackTrace,
      );
      if (epoch != _queryEpoch) return;
      resource.state = ClassroomLoadState.error;
      resource.error = zhjwAuthErrorType(e);
    } catch (error, logStackTrace) {
      AppLog.e(
        _tag,
        '_loadAvailability 失败',
        error: error,
        stackTrace: logStackTrace,
      );
      if (epoch != _queryEpoch) return;

      resource.state = ClassroomLoadState.error;
      resource.error = campusNetworkErrorType(LoadErrorType.loadFailed);
    } finally {
      if (identical(resource.inFlight, completer.future)) {
        resource.inFlight = null;
      }
      if (!completer.isCompleted) completer.complete();
      if (epoch == _queryEpoch && _currentQuery == key) {
        notifyListeners();
      }
    }
  }

  /// 关键词归一化：全角转半角、大写、去空格与标点，用于楼栋/房号匹配。
  static String normalizeSearch(String s) =>
      _toHalfWidth(s)
          .toUpperCase()
          .replaceAll(RegExp(r'(?<=基教)楼|[\s\u3000\-_·,，。.、/\\|:：()（）]'), '');

  /// 是否值得发起搜索：纯数字/连字符房号要求 ≥3 位，避免「12」直接展开
  /// 全校区几十栋楼；含字母或汉字的 2 字符仍可搜（如「A1」「一教」）。
  static bool isSearchableInput(String raw) {
    final normalized = normalizeSearch(raw);
    if (normalized.length < 2) return false;
    return normalized.length >= 3 || !RegExp(r'^[0-9]+$').hasMatch(normalized);
  }

  /// 发给教务服务端的查询值：只做全角转半角、去空白、大写，
  /// 保留 `5-101` 这类房号里的连字符。
  static String _normalizeForQuery(String s) =>
      _toHalfWidth(s).trim().replaceAll(RegExp(r'\s+'), '').toUpperCase();

  static String _toHalfWidth(String s) => String.fromCharCodes(
    s.runes.map((c) => c > 0xFF00 && c < 0xFF5F ? c - 0xFEE0 : c),
  );

  /// 从原始输入末尾提取房号，保留连字符；纯座号字母（如「一教A」）不算房号。
  static String? _trailingRoomToken(String raw) {
    final match = RegExp(
      r'([A-Za-z0-9][A-Za-z0-9._\-/]*\d[A-Za-z0-9._\-/]*)\s*$',
    ).firstMatch(_toHalfWidth(raw).trim());
    return match?.group(1);
  }

  /// 关键词搜索。所有楼栋查询都带 `jxlh`，保证服务端返回节次占用。
  ///
  /// 纯房号先做一次 `classroomName` 发现，再对命中楼栋逐栋抓取：请求量上限
  /// 即该校区楼栋数（望江 49 / 江安 41，量级约 1.5 MB），并发受
  /// [_searchConcurrency] 限制，总请求数不分页/不截断。
  Future<void> searchClassrooms(
    String raw,
    ClassroomCampus campus,
    String date, {
    bool force = false,
  }) async {
    final generation = ++_searchGeneration;
    final plan = _planSearch(raw, campus);
    final roomKey = _normalizeForQuery(plan.roomToken);
    _searchDate = date;
    _searchRoomKey = roomKey;
    _searchError = null;
    _searchGroups = const [];

    if (!isSearchableInput(raw)) {
      _searchState = ClassroomLoadState.loaded;
      notifyListeners();
      return;
    }

    _searchState = ClassroomLoadState.loading;
    notifyListeners();

    List<ClassroomBuilding> targets;
    if (plan.hits.isNotEmpty) {
      targets = plan.hits;
    } else {
      final discovery = await _discoverBuildings(
        campusNumber: campus.campusNumber,
        roomToken: plan.roomToken,
        date: date,
        force: force,
        stillWanted: () => generation == _searchGeneration,
      );
      if (generation != _searchGeneration) return;
      if (discovery.error != null) {
        _searchError = discovery.error;
        _searchState = ClassroomLoadState.error;
        notifyListeners();
        return;
      }
      targets = discovery.buildings;
    }

    final groups = <ClassroomSearchGroup>[];
    final seen = <String>{};
    for (final building in targets) {
      if (seen.add(building.teachingBuildingNumber)) {
        groups.add(ClassroomSearchGroup(building));
      }
    }
    _searchGroups = groups;
    if (groups.isEmpty) {
      _searchState = ClassroomLoadState.loaded;
      notifyListeners();
      return;
    }
    notifyListeners();

    final workerCount = groups.length < _searchConcurrency
        ? groups.length
        : _searchConcurrency;
    var next = 0;
    Future<void> worker() async {
      while (true) {
        if (generation != _searchGeneration) return;
        final index = next++;
        if (index >= groups.length) return;
        final group = groups[index];
        group.state = ClassroomLoadState.loading;
        notifyListeners();
        final outcome = await _loadSearchGroup(
          building: group.building,
          date: date,
          force: force,
          stillWanted: () => generation == _searchGeneration,
        );
        if (generation != _searchGeneration) return;
        if (outcome.error != null) {
          group.state = ClassroomLoadState.error;
          group.error = outcome.error;
        } else {
          group.result = outcome.result;
          group.rooms = _filterRooms(
            outcome.result?.classrooms ?? const <ClassroomInfo>[],
            roomKey,
          );
          group.state = ClassroomLoadState.loaded;
          group.error = null;
        }
        notifyListeners();
      }
    }

    await Future.wait(List.generate(workerCount, (_) => worker()));
    if (generation != _searchGeneration) return;
    _searchState = ClassroomLoadState.loaded;
    notifyListeners();
  }

  /// 单独重试某个楼栋分组，不影响其他分组。
  /// 重试期间按「搜索中」反馈，避免整块结果闪成「暂无数据」。
  Future<void> retrySearchGroup(ClassroomBuilding building) async {
    final date = _searchDate;
    if (date == null) return;
    final generation = _searchGeneration;
    final roomKey = _searchRoomKey;
    ClassroomSearchGroup? group;
    for (final candidate in _searchGroups) {
      final current = candidate.building;
      if (current.campusNumber == building.campusNumber &&
          current.teachingBuildingNumber == building.teachingBuildingNumber) {
        group = candidate;
        break;
      }
    }
    if (group == null) return;

    final target = group;
    target.state = ClassroomLoadState.loading;
    target.error = null;
    _searchState = ClassroomLoadState.loading;
    notifyListeners();
    final outcome = await _loadSearchGroup(
      building: target.building,
      date: date,
      force: true,
      stillWanted: () => generation == _searchGeneration,
    );
    if (generation != _searchGeneration) return;
    if (outcome.error != null) {
      target.state = ClassroomLoadState.error;
      target.error = outcome.error;
    } else {
      target.result = outcome.result;
      target.rooms = _filterRooms(
        outcome.result?.classrooms ?? const <ClassroomInfo>[],
        roomKey,
      );
      target.state = ClassroomLoadState.loaded;
      target.error = null;
      if (target.rooms.isEmpty) {
        _searchGroups = _searchGroups
            .where((candidate) => !identical(candidate, target))
            .toList(growable: false);
      }
    }
    _searchState = ClassroomLoadState.loaded;
    notifyListeners();
  }

  /// 作废进行中的搜索任务但保留已展示结果，供输入变化时立即停掉旧请求。
  void invalidateSearchTasks() {
    _searchGeneration++;
  }

  void clearSearch() {
    _searchGeneration++;
    _searchDate = null;
    _searchRoomKey = '';
    _searchState = ClassroomLoadState.idle;
    _searchError = null;
    _searchGroups = const [];
    notifyListeners();
  }

  Future<({ClassroomQueryResult? result, LoadErrorType? error})>
  _loadSearchGroup({
    required ClassroomBuilding building,
    required String date,
    required bool force,
    required bool Function() stillWanted,
  }) async {
    final resource = await _ensureAvailability(
      building: building,
      searchDate: date,
      forceRefresh: force,
      stillWanted: stillWanted,
    );
    return (result: resource.result, error: resource.error);
  }

  /// [roomKey] 由调用方传入自己那一代搜索的快照，避免跨代读 [_searchRoomKey]。
  List<ClassroomInfo> _filterRooms(List<ClassroomInfo> rooms, String roomKey) {
    if (roomKey.isEmpty) return rooms;
    // 连字符不折叠：5-101 与 5101 互不命中，按服务端原样写法过滤。
    return rooms
        .where(
          (room) => _normalizeForQuery(room.classroomName).contains(roomKey),
        )
        .toList(growable: false);
  }

  Future<({List<ClassroomBuilding> buildings, LoadErrorType? error})>
  _discoverBuildings({
    required String campusNumber,
    required String roomToken,
    required String date,
    required bool force,
    required bool Function() stillWanted,
  }) async {
    final cacheHit =
        !force &&
        _discoveryCampus == campusNumber &&
        _discoveryToken == roomToken &&
        _discoveryDate == date &&
        _discoveryRooms != null;
    var cached = cacheHit ? _discoveryRooms : null;
    if (cached == null) {
      try {
        final result = await _withAvailabilitySlot(() {
          if (!stillWanted()) throw const _CancelledFetch();
          return _api.fetchClassroomAvailability(
            campusNumber: campusNumber,
            buildingNumber: '',
            classroomName: roomToken,
            searchDate: date,
          );
        });
        cached = result.classrooms;
        _discoveryCampus = campusNumber;
        _discoveryToken = roomToken;
        _discoveryDate = date;
        _discoveryRooms = cached;
      } on _CancelledFetch {
        return (buildings: const <ClassroomBuilding>[], error: null);
      } on UnauthenticatedException catch (e, logStackTrace) {
        AppLog.e(
          _tag,
          '_discoverBuildings 失败',
          error: e,
          stackTrace: logStackTrace,
        );
        return (
          buildings: const <ClassroomBuilding>[],
          error: zhjwAuthErrorType(e),
        );
      } catch (error, logStackTrace) {
        AppLog.e(
          _tag,
          '_discoverBuildings 失败',
          error: error,
          stackTrace: logStackTrace,
        );
        return (
          buildings: const <ClassroomBuilding>[],
          error: campusNetworkErrorType(LoadErrorType.loadFailed),
        );
      }
    }
    final numbers = cached.map((room) => room.teachingBuildingNumber).toSet();
    return (
      buildings: buildingsForCampus(campusNumber)
          .where((b) => numbers.contains(b.teachingBuildingNumber))
          .toList(),
      error: null,
    );
  }

  /// 楼栋核心名：去校区/座/栋/区/院/楼/学等差异，容忍 OSM 与教务目录命名差异。
  static String _coreBuildingName(String value) => value
      .replaceAll('四川大学', '')
      .replaceAll('校区', '')
      .replaceAll(RegExp(r'[础学楼座栋区院]'), '')
      .toUpperCase();

  /// 解析关键词：命中楼栋与房号 token；未命中楼栋时整体作为发现请求的关键词。
  ({List<ClassroomBuilding> hits, String roomToken}) _planSearch(
    String raw,
    ClassroomCampus campus,
  ) {
    String titleOf(String value) => CalendarLocationMapper.resolve(
      value,
      campusName: campus.campusName,
    ).title;

    final matchInput = normalizeSearch(raw);
    final queryToken = _normalizeForQuery(raw);
    if (!isSearchableInput(raw)) {
      return (hits: const <ClassroomBuilding>[], roomToken: '');
    }

    final title = titleOf(matchInput);
    final parts = title.replaceFirst(RegExp(r' \(.+\)$'), '').split(' · ');
    final note = RegExp(r' \([^)]*[A-Z]\)$').firstMatch(title)?.group(0);
    final alias = parts[0].startsWith('四川大学') && !parts[0].endsWith('校区');

    var hits = buildingsForCampus(campus.campusNumber).where((building) {
      final buildingName = normalizeSearch(building.teachingBuildingName);
      return alias
          ? titleOf(buildingName).startsWith(parts[0]) &&
                (note == null || titleOf(buildingName).endsWith(note))
          : buildingName.length >= 2 && matchInput.contains(buildingName);
    }).toList();

    // 别名表与教务目录命名不完全一致（如 江安体育馆 ↔ 江安校区体育馆），
    // 标题串没有命中时用核心名兜底。
    if (hits.isEmpty && alias) {
      final canonicalCore = _coreBuildingName(parts[0]);
      hits = buildingsForCampus(campus.campusNumber).where((building) {
        final core = _coreBuildingName(building.teachingBuildingName);
        return core == canonicalCore ||
            core.contains(canonicalCore) ||
            canonicalCore.contains(core);
      }).toList();
    }

    final trailingRoom = _trailingRoomToken(raw);
    final roomToken = hits.isEmpty
        ? queryToken
        : trailingRoom == null
        ? ''
        : _normalizeForQuery(trailingRoom);

    return (
      hits: List<ClassroomBuilding>.unmodifiable(hits),
      roomToken: roomToken,
    );
  }

  void clearCurrentQuery() {
    _currentQuery = null;
    notifyListeners();
  }

  void clear() {
    _indexGeneration++;
    _queryEpoch++;
    _searchGeneration++;
    _campuses = const [];
    _buildings = const [];
    _queryResources.clear();
    _discoveryCampus = null;
    _discoveryToken = null;
    _discoveryDate = null;
    _discoveryRooms = null;
    _searchDate = null;
    _searchRoomKey = '';
    _searchState = ClassroomLoadState.idle;
    _searchError = null;
    _searchGroups = const [];
    _indexState = ClassroomLoadState.idle;
    _indexError = null;
    _currentQuery = null;
    notifyListeners();
  }
}

/// 一次可用性抓取在发出请求前被换词/登出作废时抛出。
class _CancelledFetch implements Exception {
  const _CancelledFetch();
}

class _ClassroomQueryResource {
  ClassroomLoadState state = ClassroomLoadState.idle;
  ClassroomQueryResult? result;
  LoadErrorType? error;
  Future<void>? inFlight;

  /// 正在等待同一次抓取的调用方数量；只有无人等待时才允许作废。
  int waiters = 0;
}

class _ClassroomQueryKey {
  const _ClassroomQueryKey({
    required this.campusNumber,
    required this.buildingNumber,
    required this.searchDate,
  });

  final String campusNumber;
  final String buildingNumber;
  final String searchDate;

  @override
  bool operator ==(Object other) =>
      other is _ClassroomQueryKey &&
      campusNumber == other.campusNumber &&
      buildingNumber == other.buildingNumber &&
      searchDate == other.searchDate;

  @override
  int get hashCode => Object.hash(campusNumber, buildingNumber, searchDate);
}
