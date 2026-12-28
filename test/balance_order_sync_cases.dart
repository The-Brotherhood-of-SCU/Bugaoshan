part of 'balance_query_provider_test.dart';

void _registerOrderSyncTests() {
  group('充值订单同步', () {
    const type = kBalanceTypeElectric;
    const room = 'school_building_unit_A';
    final start = DateTime.utc(2026, 12, 24, 12);
    final week = start.subtract(const Duration(days: 7));
    final month = start.subtract(const Duration(days: 30));
    late DateTime now;
    late _FakePayAppApiService api;
    late _ProviderHarness harness;
    late BalanceQueryProvider provider;

    OrderPage page(
      String orderNo, {
      String cusNo = 'student-a',
      int state = BalanceRecharge.stateCredited,
      int index = 1,
      int pages = 1,
    }) => OrderPage(
      pageIndex: index,
      pageSize: 1,
      pages: pages,
      total: pages,
      rows: [
        RechargeOrderItem(
          orderNo: orderNo,
          feeName: '校区-楼栋-单元-A',
          rechargeAmt: 10,
          orderState: state,
          rechargeDateRaw: '',
          timestamp: start.subtract(Duration(hours: index)),
          cusNo: cusNo,
          cusName: '',
        ),
      ],
    );

    setUp(() async {
      now = start;
      api = _FakePayAppApiService();
      harness = await _createProvider(fakeApi: api, now: () => now);
      addTearDown(harness.dispose);
      provider = harness.provider;
      for (final time in [start.subtract(const Duration(days: 1)), start]) {
        await harness.dbService.insertBalanceRecord(
          BalanceRecord(
            roomKey: room,
            balanceType: type,
            timestamp: time,
            balance: 100,
            price: .5,
          ),
        );
      }
    });

    test('切换范围时合并订单请求，两个范围都保留加载结果', () async {
      final pending = api.pendingOrders = Completer<OrderPage>();
      final first = provider.ensureTrend(balanceType: type, since: week);
      await api.orderStarted.future;
      final second = provider.ensureTrend(balanceType: type, since: month);
      pending.complete(page('A1'));
      await Future.wait([first, second]);
      expect(api.orderCalls, 1);
      for (final since in [week, month]) {
        final state = provider.trendStateFor(balanceType: type, since: since);
        expect(state.records, hasLength(2));
        expect(state.trend.totalKwh, 20);
        expect(state.isLoading, isFalse);
      }
    });

    test('相同范围的趋势缓存不影响订单到期刷新和跨页待上账追踪', () async {
      api.orderPages = {
        1: page('A1', pages: 2),
        2: page(
          'A2',
          index: 2,
          pages: 2,
          state: BalanceRecharge.statePaidPending,
        ),
      };
      await provider.ensureTrend(balanceType: type, since: week);
      expect(api.orderCalls, 2);
      now = start.add(const Duration(minutes: 29));
      await provider.ensureTrend(balanceType: type, since: week);
      expect(api.orderCalls, 2);
      api.orderPages[2] = page('A2', index: 2, pages: 2);
      now = start.add(const Duration(minutes: 30));
      await provider.ensureTrend(balanceType: type, since: week);
      expect(api.orderCalls, 4);
      expect(
        provider
            .trendStateFor(balanceType: type, since: week)
            .trend
            .knownRechargeYuan,
        20,
      );
      // 已没有待上账的订单，增量同步可在已知的第一页结束。
      now = start.add(const Duration(hours: 1));
      await provider.ensureTrend(balanceType: type, since: week);
      expect(api.orderCalls, 5);
    });

    test('换号后自动补齐同一房间的两笔充值，导出后回传不重复计入', () async {
      api.orderPages = {1: page('A1')};
      await provider.ensureTrend(balanceType: type, since: week);
      await harness.prefs.setString(kScuUserNumber, 'student-b');
      api.orderPages = {1: page('B1', cusNo: 'student-b')};
      await provider.ensureTrend(balanceType: type, since: week);
      expect(api.orderUsers, ['student-a', 'student-b']);
      final state = provider.trendStateFor(balanceType: type, since: week);
      expect(state.trend.knownRechargeYuan, 20);
      expect(state.trend.totalKwh, 40);
      final data = await provider.exportRoomShareJson(type);
      expect(data, contains('A1'));
      expect(data, contains('B1'));
      final result = await provider.importRoomShareJson(
        balanceType: type,
        rawJson: data,
      );
      expect(result.addedRecharges, 0);
    });

    test('首个账号的订单请求未结束时换号，同一范围也会补齐新账号订单', () async {
      final pending = api.pendingOrders = Completer<OrderPage>();
      final first = provider.ensureTrend(balanceType: type, since: week);
      await api.orderStarted.future;
      await harness.prefs.setString(kScuUserNumber, 'student-b');
      api.orderPages = {1: page('B1', cusNo: 'student-b')};
      final second = provider.ensureTrend(balanceType: type, since: week);
      pending.complete(page('A1'));
      await Future.wait([first, second]);
      expect(api.orderUsers, ['student-a', 'student-b']);
      final state = provider.trendStateFor(balanceType: type, since: week);
      expect(state.trend.matchedRechargeCount, 2);
    });

    test('删除房间后迟到的订单请求不能恢复记录或占用重新绑定后的冷却期', () async {
      final pending = api.pendingOrders = Completer<OrderPage>();
      final request = provider.ensureTrend(balanceType: type);
      await api.orderStarted.future;
      await provider.removeBinding(0);
      await provider.addBinding(_binding('A'));
      await Future.wait([
        provider.ensureBalance(type),
        provider.ensureBalance(kBalanceTypeAc),
      ]);
      pending.complete(page('old'));
      await request;
      api.orderPages = {1: page('new')};
      await provider.ensureTrend(balanceType: type);
      final stored = await harness.dbService.getBalanceRecharges(
        roomKey: room,
        balanceType: type,
      );
      expect(stored.map((r) => r.orderNo), ['new']);
    });

    test('仅有新增数据时才通知界面并使对应电费类型的缓存失效', () async {
      final data = jsonEncode({
        'v': 1,
        'roomKey': room,
        'balanceType': type,
        'recharges': [
          ['shared', start.millisecondsSinceEpoch, 10],
        ],
      });
      Future<void> load(int balanceType) =>
          provider.ensureTrend(balanceType: balanceType, syncOrders: false);
      Future<BalanceRoomImportResult> importData(String raw) =>
          provider.importRoomShareJson(balanceType: type, rawJson: raw);
      await load(type);
      await load(kBalanceTypeAc);
      var notifications = 0;
      provider.addListener(() => notifications++);

      await expectLater(importData('['), throwsA(isA<BalanceQueryException>()));
      expect(notifications, 0);
      expect(provider.trendStateFor(balanceType: type).hasValue, isTrue);

      await importData(data);
      expect(notifications, 1);
      expect(provider.trendStateFor(balanceType: type).hasValue, isFalse);
      expect(
        provider.trendStateFor(balanceType: kBalanceTypeAc).hasValue,
        isTrue,
      );

      await load(type);
      notifications = 0;
      await importData(data);
      expect(notifications, 0);
      expect(provider.trendStateFor(balanceType: type).hasValue, isTrue);
    });

    test('仅导入了第一页，首次同步和强制刷新仍能找回后续订单', () async {
      final order = page('A1').rows.single;
      await provider.importRoomShareJson(
        balanceType: type,
        rawJson: jsonEncode({
          'v': 1,
          'roomKey': room,
          'balanceType': type,
          'recharges': [
            [
              order.orderNo,
              order.timestamp!.millisecondsSinceEpoch,
              order.rechargeAmt,
            ],
          ],
        }),
      );
      api.orderPages = {
        1: page('A1', pages: 2),
        2: page('A2', index: 2, pages: 2),
      };
      await provider.ensureTrend(balanceType: type);
      expect(api.orderCalls, 2);
      expect(
        provider.trendStateFor(balanceType: type).trend.knownRechargeYuan,
        20,
      );
      await provider.ensureTrend(balanceType: type, force: true);
      expect(api.orderCalls, 4);
    });
  });

  test('舍友房号大小写不同，导入仍沿用本机房间标识，其他房间不匹配', () async {
    final now = DateTime.utc(2026, 12, 24);
    final harness = await _createProvider(
      bindings: [_binding('501c')],
      now: () => now,
    );
    addTearDown(harness.dispose);
    const type = kBalanceTypeElectric;
    final provider = harness.provider;
    await provider.ensureBalance(type);
    final time = now.subtract(const Duration(hours: 1)).millisecondsSinceEpoch;
    Future<BalanceRoomImportResult> importRoom(String key) =>
        provider.importRoomShareJson(
          balanceType: type,
          rawJson: jsonEncode({
            'v': 1,
            'roomKey': key,
            'balanceType': type,
            'records': [
              [time, 100, .5],
            ],
            'recharges': [
              ['A1', time, 10],
            ],
          }),
        );
    await expectLater(
      importRoom('school_building_other_501C'),
      throwsA(isA<BalanceQueryException>()),
    );
    await expectLater(
      importRoom('school_building_unit_501A'),
      throwsA(isA<BalanceQueryException>()),
    );
    await importRoom('school_building_unit_501C');
    final exported = jsonDecode(await provider.exportRoomShareJson(type));
    expect(exported['roomKey'], 'school_building_unit_501C');
    expect(exported['records'], hasLength(2));
    expect(exported['recharges'], hasLength(1));
    final result = await importRoom('school_building_unit_501c');
    expect(result.addedRecharges, 0);
    expect(result.addedRecords, 0);
  });

  testWidgets('横屏同步弹窗可滚动至导入按钮', (tester) async {
    tester.view.physicalSize = const Size(800, 300);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final harness = (await tester.runAsync(
      () => _createProvider(bindings: []),
    ))!;
    addTearDown(harness.dispose);
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('zh'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: BalanceTrendPage(
          provider: harness.provider,
          balanceType: kBalanceTypeElectric,
          title: '照明',
          themeColor: Colors.amber,
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byIcon(Icons.sync_alt));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    final button = find.text('从剪贴板导入');
    await tester.ensureVisible(button);
    await tester.pumpAndSettle();
    expect(button.hitTestable(), findsOneWidget);
  });
}
