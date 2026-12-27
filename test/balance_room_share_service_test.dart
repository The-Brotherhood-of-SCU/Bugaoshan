import 'dart:convert';

import 'package:bugaoshan/injection/injector.dart';
import 'package:bugaoshan/models/balance_recharge.dart';
import 'package:bugaoshan/scu_backend/payapp/balance_query_service.dart';
import 'package:bugaoshan/services/balance/balance_room_share_codec.dart';
import 'package:bugaoshan/services/balance/balance_room_share_service.dart';
import 'package:bugaoshan/services/database_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  sqfliteFfiInit();
  databaseFactory = databaseFactoryFfi;

  const room = 'campus_building_unit_501C';
  const type = 1;
  final time = DateTime.utc(2026, 12, 24);
  final ts = time.millisecondsSinceEpoch;
  late Database db;
  late DatabaseService database;
  late BalanceRoomShareService service;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await getIt.reset();
    db = await openDatabase(inMemoryDatabasePath);
    database = DatabaseService.forTesting(db);
    await database.ensureBalanceRecordsTableForTesting();
    service = BalanceRoomShareService(database);
  });

  tearDown(() async {
    await db.close();
    await getIt.reset();
  });

  String share({int balanceType = type}) => jsonEncode({
    'v': 1,
    'roomKey': room,
    'balanceType': balanceType,
    'records': [
      [ts, 100, .5],
      [ts, 99, .5],
    ],
    'recharges': [
      ['first', ts, 10],
      ['first', ts, 10],
      ['second', ts, 5],
    ],
  });

  Future<BalanceRoomImportResult> importData(String data) =>
      service.importData(roomKey: room, balanceType: type, rawJson: data);

  test('同一份数据并发导入，包内重复项和已入库项都只计一次', () async {
    final results = await Future.wait([
      importData(share()),
      importData(share()),
    ]);
    final added = results.singleWhere((result) => result.hasChanges);
    expect(added.addedRecords, 1);
    expect(added.addedRecharges, 2);
    expect((await db.query('balance_records')).single['balance'], 100);
    expect(await db.query('balance_recharges'), hasLength(2));
  });

  test('写入第二笔订单失败时回滚采样和第一笔订单，修复后可重试', () async {
    await db.execute('''
      CREATE TRIGGER fail_second BEFORE INSERT ON balance_recharges
      WHEN NEW.order_no = 'second'
      BEGIN SELECT RAISE(ABORT, 'test rollback'); END
    ''');
    await expectLater(importData(share()), throwsA(isA<DatabaseException>()));
    expect(await db.query('balance_records'), isEmpty);
    expect(await db.query('balance_recharges'), isEmpty);

    await db.execute('DROP TRIGGER fail_second');
    final retry = await importData(share());
    expect(retry.addedRecords, 1);
    expect(retry.addedRecharges, 2);
  });

  test('其他房间的同号订单保留原来的归属、金额和来源', () async {
    const other = 'campus_building_unit_501D';
    await database.upsertBalanceRecharges([
      BalanceRecharge(
        orderNo: 'first',
        roomKey: other,
        balanceType: type,
        timestamp: time,
        amountYuan: 20,
        orderState: BalanceRecharge.stateCredited,
        source: BalanceRecharge.sourceApiSelf,
      ),
    ]);
    final result = await importData(share());
    expect(result.addedRecharges, 1);
    final existing = await database.getBalanceRecharges(
      roomKey: other,
      balanceType: type,
    );
    expect(existing.single.amountYuan, 20);
    expect(existing.single.source, BalanceRecharge.sourceApiSelf);
  });

  test('格式错误和电费类型不匹配在写入前拒绝', () async {
    for (final data in ['[', share(balanceType: 2)]) {
      await expectLater(
        importData(data),
        throwsA(isA<BalanceQueryException>()),
      );
    }
    expect(await db.query('balance_records'), isEmpty);
    expect(await db.query('balance_recharges'), isEmpty);
  });

  test('压缩导出按起始时间筛选，只包含已上账订单', () async {
    await importData(share());
    await database.upsertBalanceRecharges([
      for (final pending in [true, false])
        BalanceRecharge(
          orderNo: pending ? 'pending' : 'earlier',
          roomKey: room,
          balanceType: type,
          timestamp: pending ? time : time.subtract(const Duration(days: 1)),
          amountYuan: 20,
          orderState: pending
              ? BalanceRecharge.statePaidPending
              : BalanceRecharge.stateCredited,
          source: BalanceRecharge.sourceApiSelf,
        ),
    ]);
    final data = await service.exportData(
      roomKey: room,
      balanceType: type,
      since: time,
      compress: true,
    );
    expect(data, startsWith(BalanceRoomShareCodec.gzipPrefix));
    final decoded = BalanceRoomShareCodec.decode(data);
    expect(decoded.records.single.timestamp, time);
    expect(
      decoded.recharges.map((r) => r.orderNo),
      unorderedEquals(['first', 'second']),
    );
  });
}
