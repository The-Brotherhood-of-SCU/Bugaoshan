import 'dart:async';
import 'dart:collection';
import 'dart:convert';

import 'package:bugaoshan/scu_backend/zhjw/models/classroom_model.dart';
import 'package:bugaoshan/services/database_service.dart';
import 'package:bugaoshan/utils/app_log.dart';
import 'package:crypto/crypto.dart';

/// 教室缓存键：校区 + 楼栋 + 日期（账号由 DB 行的 owner_key 隔离）。
class ClassroomCacheKey {
  const ClassroomCacheKey({
    required this.campusNumber,
    required this.buildingNumber,
    required this.searchDate,
  });

  final String campusNumber;
  final String buildingNumber;
  final String searchDate;

  static String formatDate(DateTime date) {
    final year = date.year.toString().padLeft(4, '0');
    final month = date.month.toString().padLeft(2, '0');
    final day = date.day.toString().padLeft(2, '0');
    return '$year-$month-$day';
  }

  @override
  bool operator ==(Object other) =>
      other is ClassroomCacheKey &&
      other.campusNumber == campusNumber &&
      other.buildingNumber == buildingNumber &&
      other.searchDate == searchDate;

  @override
  int get hashCode => Object.hash(campusNumber, buildingNumber, searchDate);

  @override
  String toString() => '$campusNumber/$buildingNumber/$searchDate';
}

/// 两级缓存条目（内存里只保留解析后的模型）。
class ClassroomCacheEntry {
  const ClassroomCacheEntry({
    required this.key,
    required this.result,
    required this.fetchedAt,
    required this.expiresAt,
    required this.ownerKey,
  });

  final ClassroomCacheKey key;
  final ClassroomQueryResult result;
  final DateTime fetchedAt;
  final DateTime expiresAt;
  final String ownerKey;

  bool isFresh(DateTime now) => now.isBefore(expiresAt);
}

/// 缓存策略常量（集中一处，便于实测后调整）。
abstract final class ClassroomCachePolicy {
  static const Duration todayFresh = Duration(minutes: 5);
  static const Duration todayMaxStale = Duration(hours: 2);
  static const Duration otherFresh = Duration(hours: 6);
  static const Duration otherMaxStale = Duration(hours: 24);
  static const int memoryCapacity = 48;
  static const int maxRows = 600;
  static const int retainPastDays = 1;
}

/// 抓取原始 jasInfo JSON 的函数。
typedef ClassroomAvailabilityFetcher = Future<Map<String, dynamic>> Function({
  required String campusNumber,
  required String buildingNumber,
  required String searchDate,
});

/// 调度器只依赖这个窄接口，便于用假实现做并发/重试单测。
abstract interface class ClassroomCacheSource {
  ClassroomCacheEntry? readMemory(ClassroomCacheKey key);

  Future<ClassroomCacheEntry> fetchAndStore(
    ClassroomCacheKey key, {
    bool forceRefresh = false,
    bool Function()? shouldStore,
  });
}

/// 搜索需要的批量读能力（与调度接口分开，避免假实现被迫实现写路径）。
abstract interface class ClassroomSearchCache {
  ClassroomCacheEntry? readMemory(ClassroomCacheKey key);

  Future<Map<ClassroomCacheKey, ClassroomCacheEntry>> readMany(
    Iterable<ClassroomCacheKey> keys,
  );
}

/// 教室结果两级缓存：内存 LRU + SQLite（原始 JSON）。
///
/// DB 不可用（Web / 打不开）时自动降级为纯内存；不抛出 DB 异常。
class ClassroomCacheRepository
    implements ClassroomCacheSource, ClassroomSearchCache {
  ClassroomCacheRepository(
    this._db, {
    required this.fetch,
    String Function()? ownerKey,
    DateTime Function()? clock,
  }) : _ownerKeyProvider = ownerKey ?? _emptyOwnerKey,
       _clock = clock ?? DateTime.now;

  static const String _tag = 'ClassroomCacheRepository';

  static String _emptyOwnerKey() => '';

  final DatabaseService _db;
  final ClassroomAvailabilityFetcher fetch;
  final String Function() _ownerKeyProvider;
  final DateTime Function() _clock;

  final LinkedHashMap<ClassroomCacheKey, ClassroomCacheEntry> _memory =
      LinkedHashMap<ClassroomCacheKey, ClassroomCacheEntry>();

  bool _dbAvailable = true;
  String? _ownerScope;
  var _writeCount = 0;

  String get _ownerKey {
    final principal = _ownerKeyProvider().trim();
    final key = principal.isEmpty
        ? ''
        : sha256
              .convert(utf8.encode('classroom:$principal'))
              .toString()
              .substring(0, 16);
    if (_ownerScope != null && _ownerScope != key) {
      // 换账号（含未正常登出的边界）时内存缓存也必须失效，不能只清 DB。
      _memory.clear();
    }
    _ownerScope = key;
    return key;
  }

  Future<void> init() => prune();

  @override
  ClassroomCacheEntry? readMemory(ClassroomCacheKey key) {
    _ownerScope = _ownerKey; // 触发账号切换时的内存失效
    final entry = _memory.remove(key);
    if (entry == null) return null;
    if (!_isUsable(entry, _clock())) return null;
    _memory[key] = entry;
    return entry;
  }

  Future<ClassroomCacheEntry?> read(ClassroomCacheKey key) async {
    final memory = readMemory(key);
    if (memory != null) return memory;
    if (!_dbAvailable) return null;
    final row = await _guardDb(
      () => _db.getClassroomCacheRow(
        campusNumber: key.campusNumber,
        buildingNumber: key.buildingNumber,
        searchDate: key.searchDate,
        ownerKey: _ownerKey,
      ),
    );
    if (row == null) return null;
    final entry = _parseRow(key, row);
    if (entry == null) return null;
    _putMemory(entry);
    return entry;
  }

  @override
  Future<Map<ClassroomCacheKey, ClassroomCacheEntry>> readMany(
    Iterable<ClassroomCacheKey> keys,
  ) async {
    final result = <ClassroomCacheKey, ClassroomCacheEntry>{};
    final missing = <ClassroomCacheKey>[];
    for (final key in keys) {
      final entry = readMemory(key);
      if (entry != null) {
        result[key] = entry;
      } else {
        missing.add(key);
      }
    }
    if (missing.isEmpty || !_dbAvailable) return result;

    final groups = <String, List<ClassroomCacheKey>>{};
    for (final key in missing) {
      final scope = '$key.campusNumber|$key.searchDate';
      groups.putIfAbsent(scope, () => <ClassroomCacheKey>[]).add(key);
    }
    for (final group in groups.values) {
      final scope = group.first;
      final rows = await _guardDb(
        () => _db.getClassroomCacheRowsForScope(
          campusNumber: scope.campusNumber,
          searchDate: scope.searchDate,
          ownerKey: _ownerKey,
        ),
      );
      if (rows == null) continue;
      final byBuilding = <String, ClassroomCacheKey>{
        for (final key in group) key.buildingNumber: key,
      };
      for (final row in rows) {
        final buildingNumber = row['building_number']?.toString() ?? '';
        final key = byBuilding[buildingNumber];
        if (key == null) continue;
        final entry = _parseRow(key, row);
        if (entry != null) {
          result[key] = entry;
          _putMemory(entry);
        }
      }
      await _guardDb(
        () => _db.touchClassroomCacheScope(
          campusNumber: scope.campusNumber,
          searchDate: scope.searchDate,
          ownerKey: _ownerKey,
          accessedAt: _clock().millisecondsSinceEpoch,
        ),
      );
    }
    return result;
  }

  @override
  Future<ClassroomCacheEntry> fetchAndStore(
    ClassroomCacheKey key, {
    bool forceRefresh = false,
    bool Function()? shouldStore,
  }) async {
    if (!forceRefresh) {
      final existing = await read(key);
      if (existing != null && existing.isFresh(_clock())) return existing;
    }
    final payload = await fetch(
      campusNumber: key.campusNumber,
      buildingNumber: key.buildingNumber,
      searchDate: key.searchDate,
    );
    final result = ClassroomQueryResult.fromJson(payload);
    final resultDate = result.date;
    if (resultDate.isNotEmpty && resultDate != key.searchDate) {
      throw FormatException('jasInfo 返回日期不一致：$resultDate != $key.searchDate');
    }
    final fetchedAt = _clock();
    final ttl = _isToday(key, fetchedAt)
        ? ClassroomCachePolicy.todayFresh
        : ClassroomCachePolicy.otherFresh;
    final entry = ClassroomCacheEntry(
      key: key,
      result: result,
      fetchedAt: fetchedAt,
      expiresAt: fetchedAt.add(ttl),
      ownerKey: _ownerKey,
    );
    if (shouldStore == null || shouldStore()) {
      _putMemory(entry);
      await _writeRow(entry, payload);
      _writeCount++;
      if (_writeCount % 20 == 0) unawaited(prune());
    }
    return entry;
  }

  Future<void> clear() async {
    _memory.clear();
    if (!_dbAvailable) return;
    await _guardDb(_db.clearClassroomCache);
  }

  Future<void> prune() async {
    _evictMemory();
    if (!_dbAvailable) return;
    final now = _clock();
    final cutoff = ClassroomCacheKey.formatDate(
      now.subtract(const Duration(days: ClassroomCachePolicy.retainPastDays)),
    );
    await _guardDb(() => _db.deleteClassroomCacheBefore(cutoff));
    await _guardDb(
      () => _db.deleteClassroomCacheExceptRecent(ClassroomCachePolicy.maxRows),
    );
  }

  Future<int> rowCount() async {
    final count = await _guardDb(_db.countClassroomCache);
    return count ?? 0;
  }

  void dispose() {
    _memory.clear();
  }

  bool _isToday(ClassroomCacheKey key, DateTime now) =>
      key.searchDate == ClassroomCacheKey.formatDate(now);

  bool _isUsable(ClassroomCacheEntry entry, DateTime now) {
    final maxStale = _isToday(entry.key, now)
        ? ClassroomCachePolicy.todayMaxStale
        : ClassroomCachePolicy.otherMaxStale;
    return now.difference(entry.fetchedAt) <= maxStale;
  }

  ClassroomCacheEntry? _parseRow(
    ClassroomCacheKey key,
    Map<String, Object?> row,
  ) {
    final payload = row['payload_json']?.toString() ?? '';
    try {
      final json = jsonDecode(payload) as Map<String, dynamic>;
      final result = ClassroomQueryResult.fromJson(json);
      final fetchedAt = DateTime.fromMillisecondsSinceEpoch(
        (row['fetched_at'] as int?) ?? 0,
      );
      final expiresAt = DateTime.fromMillisecondsSinceEpoch(
        (row['expires_at'] as int?) ?? 0,
      );
      final entry = ClassroomCacheEntry(
        key: key,
        result: result,
        fetchedAt: fetchedAt,
        expiresAt: expiresAt,
        ownerKey: row['owner_key']?.toString() ?? '',
      );
      if (!_isUsable(entry, _clock())) {
        _deleteRowQuietly(key);
        return null;
      }
      return entry;
    } catch (error, stackTrace) {
      AppLog.w(
        _tag,
        '教室缓存解析失败，按缺失处理：$key',
        error: error,
        stackTrace: stackTrace,
      );
      _deleteRowQuietly(key);
      return null;
    }
  }

  Future<void> _writeRow(
    ClassroomCacheEntry entry,
    Map<String, dynamic> payload,
  ) async {
    await _guardDb(
      () => _db.putClassroomCache(<String, Object?>{
        'campus_number': entry.key.campusNumber,
        'building_number': entry.key.buildingNumber,
        'search_date': entry.key.searchDate,
        'owner_key': entry.ownerKey,
        'payload_json': jsonEncode(payload),
        'fetched_at': entry.fetchedAt.millisecondsSinceEpoch,
        'expires_at': entry.expiresAt.millisecondsSinceEpoch,
        'last_accessed_at': entry.fetchedAt.millisecondsSinceEpoch,
      }),
    );
  }

  void _deleteRowQuietly(ClassroomCacheKey key) {
    if (!_dbAvailable) return;
    unawaited(
      _guardDb(
        () => _db.deleteClassroomCacheRow(
          campusNumber: key.campusNumber,
          buildingNumber: key.buildingNumber,
          searchDate: key.searchDate,
          ownerKey: _ownerKey,
        ),
      ),
    );
  }

  void _putMemory(ClassroomCacheEntry entry) {
    _memory.remove(entry.key);
    _memory[entry.key] = entry;
    while (_memory.length > ClassroomCachePolicy.memoryCapacity) {
      _memory.remove(_memory.keys.first);
    }
  }

  void _evictMemory() {
    final now = _clock();
    _memory.removeWhere((_, entry) => !_isUsable(entry, now));
  }

  Future<T?> _guardDb<T>(Future<T> Function() action) async {
    if (!_dbAvailable) return null;
    try {
      return await action();
    } catch (error, stackTrace) {
      _dbAvailable = false;
      AppLog.e(
        _tag,
        '教室缓存 DB 操作失败，降级为内存缓存',
        error: error,
        stackTrace: stackTrace,
      );
      return null;
    }
  }
}
