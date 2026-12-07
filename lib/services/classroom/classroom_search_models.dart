import 'package:bugaoshan/scu_backend/zhjw/models/classroom_model.dart';
import 'package:bugaoshan/utils/classroom_search_parser.dart';
import 'package:bugaoshan/utils/load_error_type.dart';

/// 搜索页面状态。
enum ClassroomSearchStatus {
  idle,
  tooShort,
  unsupportedBuilding,
  loading,
  ready,
  empty,
  partialFailure,
  failure,
}

/// 单栋楼分组状态。
enum ClassroomSearchGroupStatus { loading, ready, stale, error }

/// 搜索作用域（不做跨校区）。
class ClassroomSearchScope {
  const ClassroomSearchScope({
    required this.campusNumber,
    required this.searchDate,
  });

  final String campusNumber;
  final String searchDate;

  @override
  bool operator ==(Object other) =>
      other is ClassroomSearchScope &&
      other.campusNumber == campusNumber &&
      other.searchDate == searchDate;

  @override
  int get hashCode => Object.hash(campusNumber, searchDate);
}

/// 按楼栋分组的搜索结果。
class ClassroomSearchGroup {
  const ClassroomSearchGroup({
    required this.building,
    required this.result,
    required this.rooms,
    required this.status,
    required this.isStale,
    this.error,
  });

  final ClassroomBuilding building;
  final ClassroomQueryResult? result;
  final List<ClassroomInfo> rooms;
  final ClassroomSearchGroupStatus status;
  final bool isStale;
  final LoadErrorType? error;
}

/// 搜索服务对外的不可变快照。
class ClassroomSearchState {
  const ClassroomSearchState({
    required this.query,
    required this.scope,
    required this.status,
    required this.groups,
    required this.candidates,
    required this.pendingGroups,
    required this.isRefreshing,
    required this.error,
  });

  static const ClassroomSearchState idle = ClassroomSearchState(
    query: null,
    scope: null,
    status: ClassroomSearchStatus.idle,
    groups: <ClassroomSearchGroup>[],
    candidates: <ClassroomBuilding>[],
    pendingGroups: 0,
    isRefreshing: false,
    error: null,
  );

  final ClassroomSearchQuery? query;
  final ClassroomSearchScope? scope;
  final ClassroomSearchStatus status;
  final List<ClassroomSearchGroup> groups;

  /// 零命中时给 UI 的候选楼栋。
  final List<ClassroomBuilding> candidates;
  final int pendingGroups;
  final bool isRefreshing;
  final LoadErrorType? error;
}
