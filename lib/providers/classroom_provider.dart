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
  List<ClassroomSearchGroup> get searchGroups => _searchGroups;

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
  Future<_ClassroomQueryResource> _ensureAvailability({
    required ClassroomBuilding building,
    required String searchDate,
    bool forceRefresh = false,
    bool notifyCurrent = false,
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

    if (!forceRefresh && resource.result != null) {
      resource.state = ClassroomLoadState.loaded;
      resource.error = null;
      if (notifyCurrent && _currentQuery == key) notifyListeners();
      return Future.value(resource);
    }
    final inFlight = resource.inFlight;
    if (inFlight != null) {
      if (notifyCurrent && _currentQuery == key) notifyListeners();
      return inFlight.then((_) => resource);
    }

    final completer = Completer<void>();
    resource.inFlight = completer.future;
    resource.state = ClassroomLoadState.loading;
    resource.error = null;
    if (notifyCurrent && _currentQuery == key) notifyListeners();
    unawaited(
      _loadAvailability(
        key: key,
        building: building,
        resource: resource,
        epoch: _queryEpoch,
        completer: completer,
      ),
    );
    return completer.future.then((_) => resource);
  }

  /// 按插入序淘汰最旧的查询缓存，但保留当前房间视图查询。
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
  Future<T> _withAvailabilitySlot<T>(Future<T> Function() task) async {
    if (_activeAvailabilityFetches >= _searchConcurrency) {
      final waiter = Completer<void>();
      _availabilityWaiters.add(waiter);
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
    required Completer<void> completer,
  }) async {
    try {
      final result = await _withAvailabilitySlot(
        () => _api.fetchClassroomAvailability(
          campusNumber: building.campusNumber,
          buildingNumber: building.teachingBuildingNumber,
          searchDate: key.searchDate,
        ),
      );
      if (epoch != _queryEpoch) return;
      resource.result = result;
      resource.state = ClassroomLoadState.loaded;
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
  Future<void> searchClassrooms(
    String raw,
    ClassroomCampus campus,
    String date, {
    bool force = false,
  }) async {
    final generation = ++_searchGeneration;
    final plan = _planSearch(raw, campus);
    _searchDate = date;
    _searchRoomKey = _normalizeForQuery(plan.roomToken);
    _searchError = null;
    _searchGroups = const [];

    if (normalizeSearch(raw).length < 2) {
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
        final index = next++;
        if (index >= groups.length) return;
        final group = groups[index];
        group.state = ClassroomLoadState.loading;
        notifyListeners();
        final outcome = await _loadSearchGroup(
          building: group.building,
          date: date,
          force: force,
        );
        if (generation != _searchGeneration) return;
        if (outcome.error != null) {
          group.state = ClassroomLoadState.error;
          group.error = outcome.error;
        } else {
          group.result = outcome.result;
          group.rooms = _filterRooms(
            outcome.result?.classrooms ?? const <ClassroomInfo>[],
          );
          group.state = ClassroomLoadState.loaded;
          group.error = null;
        }
        notifyListeners();
      }
    }

    await Future.wait(List.generate(workerCount, (_) => worker()));
    if (generation != _searchGeneration) return;
    _searchGroups = groups
        .where(
          (group) =>
              group.state == ClassroomLoadState.error || group.rooms.isNotEmpty,
        )
        .toList(growable: false);
    _searchState = ClassroomLoadState.loaded;
    notifyListeners();
  }

  /// 单独重试某个楼栋分组，不影响其他分组。
  Future<void> retrySearchGroup(ClassroomBuilding building) async {
    final date = _searchDate;
    if (date == null) return;
    final generation = _searchGeneration;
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
    notifyListeners();
    final outcome = await _loadSearchGroup(
      building: target.building,
      date: date,
      force: true,
    );
    if (generation != _searchGeneration) return;
    if (outcome.error != null) {
      target.state = ClassroomLoadState.error;
      target.error = outcome.error;
    } else {
      target.result = outcome.result;
      target.rooms = _filterRooms(
        outcome.result?.classrooms ?? const <ClassroomInfo>[],
      );
      target.state = ClassroomLoadState.loaded;
      target.error = null;
      if (target.rooms.isEmpty) {
        _searchGroups = _searchGroups
            .where((candidate) => !identical(candidate, target))
            .toList(growable: false);
      }
    }
    notifyListeners();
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
  }) async {
    final resource = await _ensureAvailability(
      building: building,
      searchDate: date,
      forceRefresh: force,
    );
    return (result: resource.result, error: resource.error);
  }

  List<ClassroomInfo> _filterRooms(List<ClassroomInfo> rooms) {
    if (_searchRoomKey.isEmpty) return rooms;
    return rooms
        .where(
          (room) =>
              _normalizeForQuery(room.classroomName).contains(_searchRoomKey),
        )
        .toList(growable: false);
  }

  Future<({List<ClassroomBuilding> buildings, LoadErrorType? error})>
  _discoverBuildings({
    required String campusNumber,
    required String roomToken,
    required String date,
    required bool force,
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
        final result = await _withAvailabilitySlot(
          () => _api.fetchClassroomAvailability(
            campusNumber: campusNumber,
            buildingNumber: '',
            classroomName: roomToken,
            searchDate: date,
          ),
        );
        cached = result.classrooms;
        _discoveryCampus = campusNumber;
        _discoveryToken = roomToken;
        _discoveryDate = date;
        _discoveryRooms = cached;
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
    if (matchInput.length < 2) {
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

class _ClassroomQueryResource {
  ClassroomLoadState state = ClassroomLoadState.idle;
  ClassroomQueryResult? result;
  LoadErrorType? error;
  Future<void>? inFlight;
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
