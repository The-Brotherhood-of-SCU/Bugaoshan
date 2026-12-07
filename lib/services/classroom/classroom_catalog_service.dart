import 'package:bugaoshan/scu_backend/zhjw/models/classroom_model.dart';
import 'package:bugaoshan/utils/app_log.dart';
import 'package:flutter/foundation.dart';

/// 教室目录加载状态。
enum ClassroomCatalogState { idle, loading, loaded, error }

/// 当前教务返回的校区/教学楼快照（内存缓存，不持久化）。
class ClassroomCatalog {
  const ClassroomCatalog({
    required this.campuses,
    required this.buildings,
    required this.loaded,
  });

  final List<ClassroomCampus> campuses;
  final List<ClassroomBuilding> buildings;
  final bool loaded;

  List<ClassroomBuilding> forCampus(String campusNumber) => <ClassroomBuilding>[
    for (final building in buildings)
      if (building.campusNumber == campusNumber) building,
  ];

  ClassroomCampus? campusForKeyword(String keyword) {
    if (keyword.isEmpty) return null;
    for (final campus in campuses) {
      if (campus.campusName.contains(keyword) ||
          keyword.contains(campus.campusName)) {
        return campus;
      }
    }
    return null;
  }
}

/// 教室目录服务：单飞加载、代际丢弃、登出清空。
///
/// 只负责 `classroomUseStatus/index`，供搜索、预热与页面共用，避免多处
/// 重复请求。错误保留为原始异常，由 Provider 映射成 `LoadErrorType`。
class ClassroomCatalogService extends ChangeNotifier {
  ClassroomCatalogService(this._loader);

  static const String _tag = 'ClassroomCatalogService';

  final Future<CatalogResult> Function() _loader;
  final ValueNotifier<ClassroomCatalog> _catalog = ValueNotifier(
    const ClassroomCatalog(
      campuses: <ClassroomCampus>[],
      buildings: <ClassroomBuilding>[],
      loaded: false,
    ),
  );

  ClassroomCatalogState _state = ClassroomCatalogState.idle;
  Object? _lastError;
  Future<void>? _inFlight;
  int _generation = 0;

  ValueListenable<ClassroomCatalog> get catalog => _catalog;
  ClassroomCatalogState get state => _state;
  Object? get lastError => _lastError;

  List<ClassroomCampus> get campuses => _catalog.value.campuses;
  List<ClassroomBuilding> get buildings => _catalog.value.buildings;
  List<ClassroomBuilding> buildingsForCampus(String campusNumber) =>
      _catalog.value.forCampus(campusNumber);

  Future<void> ensure() {
    if (_state == ClassroomCatalogState.loaded) {
      return Future<void>.value();
    }
    final existing = _inFlight;
    if (existing != null) return existing;
    return _startLoad();
  }

  Future<void> refresh() => _startLoad(force: true);

  Future<void> _startLoad({bool force = false}) {
    final existing = _inFlight;
    if (!force && existing != null) return existing;
    final future = _load();
    _inFlight = future;
    return future.whenComplete(() {
      if (identical(_inFlight, future)) _inFlight = null;
    });
  }

  Future<void> _load() async {
    final generation = ++_generation;
    _state = ClassroomCatalogState.loading;
    _lastError = null;
    notifyListeners();
    try {
      final result = await _loader();
      if (generation != _generation) return;
      _catalog.value = ClassroomCatalog(
        campuses: List<ClassroomCampus>.unmodifiable(result.campuses),
        buildings: List<ClassroomBuilding>.unmodifiable(result.buildings),
        loaded: true,
      );
      _state = ClassroomCatalogState.loaded;
    } catch (error, stackTrace) {
      AppLog.e(_tag, '加载教室目录失败', error: error, stackTrace: stackTrace);
      if (generation != _generation) return;
      _state = ClassroomCatalogState.error;
      _lastError = error;
    } finally {
      if (generation == _generation) notifyListeners();
    }
  }

  void clear() {
    _generation++;
    _inFlight = null;
    _lastError = null;
    _state = ClassroomCatalogState.idle;
    _catalog.value = const ClassroomCatalog(
      campuses: <ClassroomCampus>[],
      buildings: <ClassroomBuilding>[],
      loaded: false,
    );
    notifyListeners();
  }

  @override
  void dispose() {
    _catalog.dispose();
    super.dispose();
  }
}

/// 与 `ZhjwApiService.fetchClassroomIndex` 返回结构一致的目录结果。
typedef CatalogResult = ({
  List<ClassroomCampus> campuses,
  List<ClassroomBuilding> buildings,
});
