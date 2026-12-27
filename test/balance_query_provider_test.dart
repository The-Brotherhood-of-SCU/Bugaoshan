import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get_it/get_it.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:bugaoshan/l10n/app_localizations.dart';
import 'package:bugaoshan/models/balance_recharge.dart';
import 'package:bugaoshan/models/balance_record.dart';
import 'package:bugaoshan/models/balance_room_share.dart';
import 'package:bugaoshan/pages/campus/balance_query/balance_trend_page.dart';
import 'package:bugaoshan/pages/campus/balance_query/widgets/balance_list.dart';
import 'package:bugaoshan/providers/app_config_provider.dart';
import 'package:bugaoshan/providers/balance_query_provider.dart';
import 'package:bugaoshan/scu_backend/payapp/balance_query_service.dart';
import 'package:bugaoshan/scu_backend/payapp/payapp_api_service.dart';
import 'package:bugaoshan/scu_backend/payapp/payapp_auth.dart';
import 'package:bugaoshan/scu_backend/core/scu_auth.dart';
import 'package:bugaoshan/scu_backend/wfw/wfw_auth.dart';
import 'package:bugaoshan/services/balance/balance_room_share_service.dart';
import 'package:bugaoshan/services/database_service.dart';
import 'package:bugaoshan/utils/app_logger.dart';
import 'package:bugaoshan/utils/storage_keys.dart';

part 'balance_order_sync_cases.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  sqfliteFfiInit();
  databaseFactory = databaseFactoryFfi;

  test('余额在 30 分钟内复用，到期后重新请求', () async {
    var now = DateTime(2026, 8, 10, 12);
    final fakeApi = _FakePayAppApiService();
    final harness = await _createProvider(fakeApi: fakeApi, now: () => now);
    addTearDown(harness.dispose);

    expect(
      (await harness.provider.ensureBalance(kBalanceTypeElectric)).balance,
      '1',
    );
    now = now.add(const Duration(minutes: 29, seconds: 59));
    expect(
      (await harness.provider.ensureBalance(kBalanceTypeElectric)).balance,
      '1',
    );
    expect(fakeApi.queryCalls, 1);

    now = now.add(const Duration(seconds: 1));
    expect(
      (await harness.provider.ensureBalance(kBalanceTypeElectric)).balance,
      '2',
    );
    expect(fakeApi.queryCalls, 2);
  });

  test('手动刷新清空旧值并绕过缓存', () async {
    final pending = Completer<RoomInfo>();
    final fakeApi = _FakePayAppApiService();
    final harness = await _createProvider(fakeApi: fakeApi);
    addTearDown(harness.dispose);

    await harness.provider.ensureBalance(kBalanceTypeElectric);
    fakeApi.pendingQuery = pending;
    final refresh = harness.provider.refreshBalance(kBalanceTypeElectric);

    final loading = harness.provider.balanceStateFor(kBalanceTypeElectric);
    expect(loading.value, isNull);
    expect(loading.isLoading, isTrue);

    pending.complete(_roomInfo(balance: '99'));
    expect((await refresh).balance, '99');
    expect(harness.provider.electricInfo?.balance, '99');
    expect(fakeApi.queryCalls, 2);
  });

  test('同一余额资源的并发加载会合并成一个请求', () async {
    final pending = Completer<RoomInfo>();
    final fakeApi = _FakePayAppApiService()..pendingQuery = pending;
    final harness = await _createProvider(fakeApi: fakeApi);
    addTearDown(harness.dispose);

    final first = harness.provider.ensureBalance(kBalanceTypeElectric);
    final second = harness.provider.ensureBalance(kBalanceTypeElectric);
    expect(fakeApi.queryCalls, 1);

    pending.complete(_roomInfo(balance: '42'));
    final results = await Future.wait([first, second]);
    expect(results.map((result) => result.balance), ['42', '42']);
  });

  test('查询失败不缓存，下一次可恢复', () async {
    final fakeApi = _FakePayAppApiService()..remainingQueryFailures = 1;
    final harness = await _createProvider(fakeApi: fakeApi);
    addTearDown(harness.dispose);

    await expectLater(
      harness.provider.ensureBalance(kBalanceTypeElectric),
      throwsA(isA<BalanceQueryException>()),
    );
    final failed = harness.provider.balanceStateFor(kBalanceTypeElectric);
    expect(failed.value, isNull);
    expect(failed.error, isA<BalanceQueryException>());

    expect(
      (await harness.provider.ensureBalance(kBalanceTypeElectric)).balance,
      '2',
    );
    expect(
      harness.provider.balanceStateFor(kBalanceTypeElectric).error,
      isNull,
    );
    expect(fakeApi.queryCalls, 2);
  });

  test('删除房间只驱逐该房间缓存，保留当前剩余房间', () async {
    final bindings = [_binding('A'), _binding('B'), _binding('C')];
    final harness = await _createProvider(bindings: bindings, currentIndex: 1);
    addTearDown(harness.dispose);

    await harness.provider.ensureBalance(kBalanceTypeElectric);
    await harness.provider.ensureBalance(kBalanceTypeAc);
    expect(harness.provider.electricInfo, isNotNull);
    expect(harness.provider.acInfo, isNotNull);

    await harness.provider.removeBinding(0);

    expect(harness.provider.currentIndex, 0);
    expect(harness.provider.currentBinding?.roomNo, 'B');
    expect(harness.provider.electricInfo, isNotNull);
    expect(harness.provider.acInfo, isNotNull);
  });

  test('校区、楼栋和单元选项在 Provider 生命周期内缓存', () async {
    final fakeApi = _FakePayAppApiService();
    final harness = await _createProvider(fakeApi: fakeApi);
    addTearDown(harness.dispose);

    await harness.provider.getCampusList();
    await harness.provider.getCampusList();
    await harness.provider.getArchitectureList('jiangAn');
    await harness.provider.getArchitectureList('jiangAn');
    await harness.provider.getUnitList('jiangAn', 'west');
    await harness.provider.getUnitList('jiangAn', 'west');

    expect(fakeApi.campusCalls, 1);
    expect(fakeApi.architectureCalls, 1);
    expect(fakeApi.unitCalls, 1);
    expect(harness.provider.campusState.value, isNotEmpty);
    expect(harness.provider.buildingState('jiangAn').value, isNotEmpty);
    expect(harness.provider.unitState('jiangAn', 'west').value, isNotEmpty);
  });

  test('趋势缓存会在记录新余额后失效并重新读取历史', () async {
    var now = DateTime(2026, 8, 10, 12);
    final harness = await _createProvider(now: () => now);
    addTearDown(harness.dispose);
    final since = now.toUtc().subtract(const Duration(days: 1));

    await harness.provider.ensureTrend(
      balanceType: kBalanceTypeElectric,
      since: since,
      until: null,
    );
    expect(
      harness.provider
          .trendStateFor(
            balanceType: kBalanceTypeElectric,
            since: since,
            until: null,
          )
          .records,
      isEmpty,
    );

    await harness.provider.refreshBalance(kBalanceTypeElectric);
    await harness.provider.ensureTrend(
      balanceType: kBalanceTypeElectric,
      since: since,
      until: null,
    );

    final trend = harness.provider.trendStateFor(
      balanceType: kBalanceTypeElectric,
      since: since,
      until: null,
    );
    expect(trend.hasValue, isTrue);
    expect(trend.records, hasLength(1));
  });

  testWidgets('余额列表在首帧后才发起首次加载', (tester) async {
    final fakeApi = _FakePayAppApiService();
    // _createProvider 内部有真实的异步 I/O（SharedPreferences、sqflite），
    // 必须用 runAsync 执行，否则在 testWidgets 的 FakeAsync 区里永远不会完成。
    final harness = (await tester.runAsync(
      () => _createProvider(fakeApi: fakeApi),
    ))!;
    addTearDown(harness.dispose);

    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(body: BalanceList(provider: harness.provider)),
      ),
    );

    expect(fakeApi.queryCalls, 2);
    expect(tester.takeException(), isNull);

    // 加载链路会写历史记录到真实数据库，同样需要在真实异步区等待完成。
    await tester.runAsync(() async {
      await Future.wait([
        harness.provider.ensureBalance(kBalanceTypeElectric),
        harness.provider.ensureBalance(kBalanceTypeAc),
      ]);
    });
    await tester.pump();
    expect(tester.takeException(), isNull);
  });

  test('趋势加载自动同步 queryOrder 并按 feeName 过滤且补偿充回原值耗电', () async {
    final now = DateTime.utc(2026, 12, 18, 2);
    final fakeApi = _FakePayAppApiService()
      ..orderPages = {
        1: OrderPage(
          pageIndex: 1,
          pageSize: 20,
          total: 3,
          pages: 1,
          rows: [
            // 属于当前房间（校区-楼栋-单元-A）且上账成功：5元 = 5度(单价1)
            RechargeOrderItem(
              orderNo: 'E_SELF_1',
              feeName: '校区-楼栋-单元-A',
              rechargeAmt: 5.0,
              orderState: BalanceRecharge.stateCredited,
              rechargeDateRaw: '2026-12-17 12:00:00',
              timestamp: DateTime.utc(2026, 12, 17, 4),
              cusNo: 'student-a',
              cusName: 'name-student-a',
            ),
            // 支付成功但未上账：不应计入
            RechargeOrderItem(
              orderNo: 'E_SELF_PENDING',
              feeName: '校区-楼栋-单元-A',
              rechargeAmt: 10.0,
              orderState: BalanceRecharge.statePaidPending,
              rechargeDateRaw: '2026-12-17 13:00:00',
              timestamp: DateTime.utc(2026, 12, 17, 5),
              cusNo: 'student-a',
              cusName: 'name-student-a',
            ),
            // 其他房间的订单：应被 feeName 过滤掉
            RechargeOrderItem(
              orderNo: 'E_OTHER_ROOM',
              feeName: '校区-楼栋-单元-OTHER',
              rechargeAmt: 50.0,
              orderState: BalanceRecharge.stateCredited,
              rechargeDateRaw: '2026-12-17 14:00:00',
              timestamp: DateTime.utc(2026, 12, 17, 6),
              cusNo: 'student-a',
              cusName: 'name-student-a',
            ),
          ],
        ),
      };
    final harness = await _createProvider(fakeApi: fakeApi, now: () => now);
    addTearDown(harness.dispose);

    // 写入两条余额完全相同的记录（充回原值）
    final roomKey = 'school_building_unit_A';
    await harness.dbService.insertBalanceRecord(
      BalanceRecord(
        roomKey: roomKey,
        balanceType: kBalanceTypeElectric,
        timestamp: DateTime.utc(2026, 12, 17, 0),
        balance: 100.0,
        price: 1.0,
      ),
    );
    await harness.dbService.insertBalanceRecord(
      BalanceRecord(
        roomKey: roomKey,
        balanceType: kBalanceTypeElectric,
        timestamp: DateTime.utc(2026, 12, 18, 0),
        balance: 100.0,
        price: 1.0,
      ),
    );

    final since = DateTime.utc(2026, 12, 16, 0);
    await harness.provider.ensureTrend(
      balanceType: kBalanceTypeElectric,
      since: since,
      until: null,
    );

    final state = harness.provider.trendStateFor(
      balanceType: kBalanceTypeElectric,
      since: since,
      until: null,
    );
    expect(fakeApi.orderCalls, 1);
    expect(state.trend.totalKwh, closeTo(5.0, 1e-9));
    expect(state.trend.totalCost, closeTo(5.0, 1e-9));
    expect(state.trend.knownRechargeYuan, closeTo(5.0, 1e-9));
    final stored = await harness.dbService.getBalanceRecharges(
      roomKey: roomKey,
      balanceType: kBalanceTypeElectric,
    );
    expect(stored.map((e) => e.orderNo), ['E_SELF_1', 'E_SELF_PENDING']);
  });

  test('寝室 JSON 双向互相导入保留原始订单号并严格幂等去重', () async {
    final now = DateTime.utc(2026, 12, 18, 2);
    final harnessA = await _createProvider(now: () => now);
    addTearDown(harnessA.dispose);

    const roomKey = 'school_building_unit_A';
    await harnessA.dbService.insertBalanceRecord(
      BalanceRecord(
        roomKey: roomKey,
        balanceType: kBalanceTypeElectric,
        timestamp: DateTime.utc(2026, 12, 17, 0),
        balance: 100.0,
        price: 1.0,
      ),
    );
    await harnessA.dbService.upsertBalanceRecharges([
      BalanceRecharge(
        orderNo: 'E_ROOMMATE_A_01',
        roomKey: roomKey,
        balanceType: kBalanceTypeElectric,
        timestamp: DateTime.utc(2026, 12, 17, 4),
        amountYuan: 5.0,
        orderState: BalanceRecharge.stateCredited,
        source: BalanceRecharge.sourceApiSelf,
      ),
    ]);

    // A 导出 JSON（应包含原始订单号 E_ROOMMATE_A_01，不含学号姓名）
    final exportedFromA = await harnessA.provider.exportRoomShareJson(
      kBalanceTypeElectric,
    );
    expect(exportedFromA, contains('E_ROOMMATE_A_01'));
    expect(exportedFromA, isNot(contains('student-a')));
    expect(exportedFromA, isNot(contains('name-student-a')));

    // 模拟舍友 B 也有自己的采样点和充值，并把合并后的 JSON 发回给 A
    final incomingFromB = jsonEncode({
      'v': 1,
      'roomKey': roomKey,
      'balanceType': kBalanceTypeElectric,
      'records': [
        [DateTime.utc(2026, 12, 17, 0).millisecondsSinceEpoch, 100.0, 1.0],
        [DateTime.utc(2026, 12, 18, 0).millisecondsSinceEpoch, 100.0, 1.0],
      ],
      'recharges': [
        [
          'E_ROOMMATE_A_01',
          DateTime.utc(2026, 12, 17, 4).millisecondsSinceEpoch,
          5.0,
        ],
        [
          'E_ROOMMATE_B_02',
          DateTime.utc(2026, 12, 17, 8).millisecondsSinceEpoch,
          3.0,
        ],
      ],
    });

    final firstImport = await harnessA.provider.importRoomShareJson(
      balanceType: kBalanceTypeElectric,
      rawJson: incomingFromB,
    );
    expect(firstImport.addedRecords, 1);
    expect(firstImport.addedRecharges, 1);

    // 重复导入应完全幂等（新增 0 条）
    final secondImport = await harnessA.provider.importRoomShareJson(
      balanceType: kBalanceTypeElectric,
      rawJson: incomingFromB,
    );
    expect(secondImport.addedRecords, 0);
    expect(secondImport.addedRecharges, 0);

    final allRecharges = await harnessA.dbService.getBalanceRecharges(
      roomKey: roomKey,
      balanceType: kBalanceTypeElectric,
    );
    expect(allRecharges, hasLength(2));
    // A 自己原有订单保留 api_self 来源不被覆盖
    expect(
      allRecharges.firstWhere((r) => r.orderNo == 'E_ROOMMATE_A_01').source,
      BalanceRecharge.sourceApiSelf,
    );
    expect(
      allRecharges.firstWhere((r) => r.orderNo == 'E_ROOMMATE_B_02').source,
      BalanceRecharge.sourceShared,
    );

    // 验证开启 Gzip 压缩导出后，导入端可自动识别 BGS-ELEC-GZ 串并幂等去重
    final gzExport = await harnessA.provider.exportRoomShareJson(
      kBalanceTypeElectric,
      compress: true,
    );
    expect(gzExport, startsWith('BGS-ELEC-GZ:'));
    final repeatImport = await harnessA.provider.importRoomShareJson(
      balanceType: kBalanceTypeElectric,
      rawJson: gzExport,
    );
    expect(repeatImport.addedRecords, 0);
    expect(repeatImport.addedRecharges, 0);
  });

  _registerOrderSyncTests();

  test('matchesFeeName 兼容房间号大小写、校区后缀与无单元双横杠', () {
    final withUnit = RoomBinding(
      cusNo: '',
      cusName: '',
      schoolCode: '01',
      schoolName: '江安',
      regCode: '07',
      regName: '西园7舍',
      unitCode: '06',
      unitName: '6单元',
      roomNo: '501c',
    );
    expect(withUnit.matchesFeeName('江安校区-西园7舍-6单元-501C'), isTrue);
    expect(withUnit.matchesFeeName('江安校区-西园7舍-6单元-501A'), isFalse);

    final noUnit = RoomBinding(
      cusNo: '',
      cusName: '',
      schoolCode: '02',
      schoolName: '望江校区',
      regCode: '03',
      regName: '东三舍',
      unitCode: '',
      unitName: '',
      roomNo: '301',
    );
    expect(noUnit.matchesFeeName('望江校区-东三舍--301'), isTrue);
    expect(noUnit.matchesFeeName('望江-东三舍-301'), isTrue);
  });
}

Future<_ProviderHarness> _createProvider({
  _FakePayAppApiService? fakeApi,
  List<RoomBinding>? bindings,
  int currentIndex = 0,
  DateTime Function()? now,
}) async {
  final getIt = GetIt.instance;
  await getIt.reset();
  final storedBindings = bindings ?? [_binding('A')];
  SharedPreferences.setMockInitialValues({
    'balance_query_binding': jsonEncode(
      storedBindings.map((binding) => binding.toJson()).toList(),
    ),
    'balance_query_current_room': currentIndex,
  });
  final prefs = await SharedPreferences.getInstance();
  final db = await openDatabase(inMemoryDatabasePath, version: 1);
  final dbService = DatabaseService.forTesting(db);
  await dbService.ensureBalanceRecordsTableForTesting();
  getIt.registerSingleton<AppLogger>(AppLogger());
  final scuAuth = ScuAuth(prefs);
  final wfwAuth = WfwAuth(scuAuth);
  final payAppAuth = PayAppAuth(scuAuth, wfwAuth);
  final appConfig = AppConfigProvider(prefs);
  await appConfig.init();
  getIt.registerSingleton<AppConfigProvider>(appConfig);
  final provider = BalanceQueryProvider(
    prefs,
    fakeApi ?? _FakePayAppApiService(),
    dbService,
    BalanceRoomShareService(dbService),
    payAppAuth,
    appConfig,
    now: now,
  );
  return _ProviderHarness(provider, prefs, db, dbService, getIt);
}

class _ProviderHarness {
  const _ProviderHarness(
    this.provider,
    this.prefs,
    this.db,
    this.dbService,
    this._getIt,
  );

  final BalanceQueryProvider provider;
  final SharedPreferences prefs;
  final Database db;
  final DatabaseService dbService;
  final GetIt _getIt;

  Future<void> dispose() async {
    provider.dispose();
    await db.close();
    await _getIt.reset();
  }
}

RoomBinding _binding(String roomNo, {String cusNo = 'student-a'}) =>
    RoomBinding(
      cusNo: cusNo,
      cusName: 'name-$cusNo',
      schoolCode: 'school',
      schoolName: '校区',
      regCode: 'building',
      regName: '楼栋',
      unitCode: 'unit',
      unitName: '单元',
      roomNo: roomNo,
    );

RoomInfo _roomInfo({required String balance}) => RoomInfo(
  cusNo: 'cus',
  cusName: 'name',
  roomNo: 'room',
  schoolName: '校区',
  regName: '楼栋',
  unitName: '单元',
  price: '1',
  balance: balance,
);

class _FakePayAppApiService implements PayAppApiService {
  int queryCalls = 0;
  int campusCalls = 0;
  int architectureCalls = 0;
  int unitCalls = 0;
  final orderStarted = Completer<void>();
  Completer<OrderPage>? pendingOrders;
  final orderUsers = <String>[];
  int get orderCalls => orderUsers.length;
  int remainingQueryFailures = 0;
  Completer<RoomInfo>? pendingQuery;
  Map<int, OrderPage> orderPages = const {};

  @override
  Future<List<CampusItem>> getCampus() async {
    campusCalls++;
    return [CampusItem(name: '江安', code: 'jiangAn')];
  }

  @override
  Future<List<BuildingItem>> getArchitecture(String schoolCode) async {
    architectureCalls++;
    return [BuildingItem(name: '西园', code: 'west')];
  }

  @override
  Future<List<UnitItem>> getUnit(String schoolCode, String regCode) async {
    unitCalls++;
    return [UnitItem(name: '一单元', code: 'one')];
  }

  @override
  Future<RoomInfo> queryRoomInfo({
    required String cusNo,
    required int type,
    required String cusName,
  }) {
    queryCalls++;
    final pending = pendingQuery;
    if (pending != null) {
      pendingQuery = null;
      return pending.future;
    }
    if (remainingQueryFailures > 0) {
      remainingQueryFailures--;
      return Future<RoomInfo>.error(BalanceQueryException('查询失败'));
    }
    return Future.value(_roomInfo(balance: '$queryCalls'));
  }

  @override
  Future<bool> verificationRoom({
    required String cusNo,
    required int type,
    required String cusName,
    required String schoolCode,
    required String regCode,
    required String unitCode,
    required String roomNo,
  }) async => true;

  @override
  Future<OrderPage> queryOrder({
    required String cusNo,
    required int type,
    int pageIndex = 1,
    int pageSize = 20,
  }) async {
    orderUsers.add(cusNo);
    if (!orderStarted.isCompleted) orderStarted.complete();
    final pending = pendingOrders;
    if (pending != null) {
      pendingOrders = null;
      return pending.future;
    }
    return orderPages[pageIndex] ??
        OrderPage(
          pageIndex: pageIndex,
          pageSize: pageSize,
          total: 0,
          pages: 0,
          rows: const [],
        );
  }
}
