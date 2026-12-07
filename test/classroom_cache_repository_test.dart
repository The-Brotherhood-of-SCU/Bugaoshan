import 'package:bugaoshan/services/classroom/classroom_cache_repository.dart';
import 'package:bugaoshan/services/database_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  sqfliteFfiInit();
  databaseFactory = databaseFactoryFfi;

  late Database db;
  late DatabaseService dbService;
  late DateTime now;

  setUp(() async {
    now = DateTime(2026, 12, 7, 8);
    db = await openDatabase(inMemoryDatabasePath, version: 1);
    dbService = DatabaseService.forTesting(db);
    await dbService.ensureClassroomCacheTableForTesting();
  });

  tearDown(() async {
    await db.close();
  });

  ClassroomCacheRepository createRepository({
    String owner = '2025000000000',
    Future<Map<String, dynamic>> Function({
      required String campusNumber,
      required String buildingNumber,
      required String searchDate,
    })?
    fetcher,
  }) {
    return ClassroomCacheRepository(
      dbService,
      fetch:
          fetcher ??
          ({
            required campusNumber,
            required buildingNumber,
            required searchDate,
          }) async => payload(searchDate: searchDate),
      ownerKey: () => owner,
      clock: () => now,
    );
  }

  test('写入后可跨仓库实例从 SQLite 读回', () async {
    final repository = createRepository();
    final key = const ClassroomCacheKey(
      campusNumber: '03',
      buildingNumber: '301',
      searchDate: '2026-12-07',
    );
    await repository.fetchAndStore(key);
    expect(repository.readMemory(key), isNotNull);

    final reopened = createRepository();
    final entry = await reopened.read(key);
    expect(entry, isNotNull);
    expect(entry!.result.classrooms.single.classroomName, 'A101');
    expect(entry.result.date, '2026-12-07');
  });

  test('缓存键包含日期，不同日期不串', () async {
    final repository = createRepository();
    await repository.fetchAndStore(
      const ClassroomCacheKey(
        campusNumber: '03',
        buildingNumber: '301',
        searchDate: '2026-12-07',
      ),
    );
    final other = await repository.read(
      const ClassroomCacheKey(
        campusNumber: '03',
        buildingNumber: '301',
        searchDate: '2026-12-08',
      ),
    );
    expect(other, isNull);
  });

  test('账号 owner 隔离：不同 owner 不命中', () async {
    final key = const ClassroomCacheKey(
      campusNumber: '03',
      buildingNumber: '301',
      searchDate: '2026-12-07',
    );
    await createRepository(owner: '2025000000000').fetchAndStore(key);
    final other = await createRepository(owner: '2026000000000').read(key);
    expect(other, isNull);
  });

  test('TTL：5 分钟内 fresh，过期后仍可读，超过 2 小时视为缺失', () async {
    final repository = createRepository();
    final key = const ClassroomCacheKey(
      campusNumber: '03',
      buildingNumber: '301',
      searchDate: '2026-12-07',
    );
    final entry = await repository.fetchAndStore(key);
    expect(entry.isFresh(now), isTrue);

    now = now.add(const Duration(minutes: 4));
    expect((await repository.read(key))?.isFresh(now), isTrue);

    now = now.add(const Duration(minutes: 6));
    final stale = await repository.read(key);
    expect(stale, isNotNull);
    expect(stale!.isFresh(now), isFalse);

    now = now.add(const Duration(hours: 3));
    expect(await repository.read(key), isNull);
  });

  test('缓存命中不再发起网络请求（除非 forceRefresh）', () async {
    var calls = 0;
    final repository = createRepository(
      fetcher:
          ({
            required campusNumber,
            required buildingNumber,
            required searchDate,
          }) async {
            calls++;
            return payload(searchDate: searchDate);
          },
    );
    final key = const ClassroomCacheKey(
      campusNumber: '03',
      buildingNumber: '301',
      searchDate: '2026-12-07',
    );
    await repository.fetchAndStore(key);
    await repository.fetchAndStore(key);
    expect(calls, 1);

    await repository.fetchAndStore(key, forceRefresh: true);
    expect(calls, 2);
  });

  test('返回日期与缓存键不一致时抛错且不写入', () async {
    final repository = createRepository(
      fetcher: ({
        required campusNumber,
        required buildingNumber,
        required searchDate,
      }) async => payload(searchDate: '2026-12-01'),
    );
    final key = const ClassroomCacheKey(
      campusNumber: '03',
      buildingNumber: '301',
      searchDate: '2026-12-07',
    );
    await expectLater(repository.fetchAndStore(key), throwsFormatException);
    expect(await repository.rowCount(), 0);
  });

  test('损坏 payload 视为缺失并删除该行', () async {
    await dbService.putClassroomCache(<String, Object?>{
      'campus_number': '03',
      'building_number': '301',
      'search_date': '2026-12-07',
      'owner_key': '',
      'payload_json': 'not-json',
      'fetched_at': now.millisecondsSinceEpoch,
      'expires_at': now.add(const Duration(minutes: 5)).millisecondsSinceEpoch,
      'last_accessed_at': now.millisecondsSinceEpoch,
    });
    final repository = createRepository(owner: '');
    final entry = await repository.read(
      const ClassroomCacheKey(
        campusNumber: '03',
        buildingNumber: '301',
        searchDate: '2026-12-07',
      ),
    );
    expect(entry, isNull);
    expect(await repository.rowCount(), 0);
  });

  test('readMany 命中 DB 并换行读到多条', () async {
    final repository = createRepository();
    await repository.fetchAndStore(
      const ClassroomCacheKey(
        campusNumber: '03',
        buildingNumber: '301',
        searchDate: '2026-12-07',
      ),
    );
    await repository.fetchAndStore(
      const ClassroomCacheKey(
        campusNumber: '03',
        buildingNumber: '302',
        searchDate: '2026-12-07',
      ),
    );
    final reopened = createRepository();
    final entries = await reopened.readMany(const [
      ClassroomCacheKey(
        campusNumber: '03',
        buildingNumber: '301',
        searchDate: '2026-12-07',
      ),
      ClassroomCacheKey(
        campusNumber: '03',
        buildingNumber: '302',
        searchDate: '2026-12-07',
      ),
      ClassroomCacheKey(
        campusNumber: '03',
        buildingNumber: '999',
        searchDate: '2026-12-07',
      ),
    ]);
    expect(entries.keys.map((key) => key.buildingNumber).toSet(), {
      '301',
      '302',
    });
  });

  test('同一仓库实例换 owner 后内存缓存失效', () async {
    var owner = '2025000000000';
    final repository = ClassroomCacheRepository(
      dbService,
      fetch: ({
        required campusNumber,
        required buildingNumber,
        required searchDate,
      }) async => payload(searchDate: searchDate),
      ownerKey: () => owner,
      clock: () => now,
    );
    final key = const ClassroomCacheKey(
      campusNumber: '03',
      buildingNumber: '301',
      searchDate: '2026-12-07',
    );
    await repository.fetchAndStore(key);
    expect(repository.readMemory(key), isNotNull);

    owner = '2026000000000';
    expect(repository.readMemory(key), isNull);
    expect(await repository.read(key), isNull);
  });

  test('prune 删除过期日期并限制总行数', () async {
    final repository = createRepository();
    await dbService.putClassroomCache(<String, Object?>{
      'campus_number': '03',
      'building_number': '999',
      'search_date': '2026-11-01',
      'owner_key': '',
      'payload_json': '{}',
      'fetched_at': now.millisecondsSinceEpoch,
      'expires_at': now.millisecondsSinceEpoch,
      'last_accessed_at': now.millisecondsSinceEpoch,
    });
    await repository.prune();
    expect(await repository.rowCount(), 0);
  });
}

Map<String, dynamic> payload({required String searchDate}) => <String, dynamic>{
  'classrooms': <Map<String, dynamic>>[
    <String, dynamic>{
      'id': <String, dynamic>{
        'campusNumber': '03',
        'classroomNumber': 'A101',
        'teachingBuildingNumber': '301',
      },
      'classroomName': 'A101',
      'classroomStatusCode': '01',
      'classroomTypeCode': '1',
      'placeNum': '83',
      'remark': '',
      'sfkjy': '0',
    },
  ],
  'classroomTime': <Map<String, dynamic>>[
    <String, dynamic>{
      'id': <String, dynamic>{
        'campusNumber': '03',
        'teachingBuildingNumber': '301',
        'classroomNumber': 'A101',
        'xq': 1,
        'sessionstart': 1,
      },
      'continuingsession': 1,
      'timestatenumber': '02',
      'occupancymoduleId': '06',
    },
  ],
  'date': searchDate,
  'jxzc': 15,
};
