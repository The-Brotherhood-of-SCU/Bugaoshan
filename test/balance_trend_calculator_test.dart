import 'package:flutter_test/flutter_test.dart';
import 'package:bugaoshan/models/balance_recharge.dart';
import 'package:bugaoshan/models/balance_record.dart';
import 'package:bugaoshan/services/balance/balance_trend_calculator.dart';

BalanceRecord _rec(DateTime t, double balance, double price) => BalanceRecord(
  roomKey: 'r',
  balanceType: 1,
  timestamp: t,
  balance: balance,
  price: price,
);

BalanceRecharge _chg(
  String orderNo,
  DateTime t,
  double amountYuan, {
  int orderState = BalanceRecharge.stateCredited,
}) => BalanceRecharge(
  orderNo: orderNo,
  roomKey: 'r',
  balanceType: 1,
  timestamp: t,
  amountYuan: amountYuan,
  orderState: orderState,
  source: BalanceRecharge.sourceApiSelf,
);

void main() {
  group('BalanceTrendCalculator', () {
    test('empty list → empty result', () {
      final r = BalanceTrendCalculator.calculate(const []);
      expect(r.dailyPoints, isEmpty);
      expect(r.dailyAvgCost, 0);
      expect(r.totalKwh, 0);
      expect(r.skippedRechargeSegments, 0);
      expect(r.knownRechargeYuan, 0);
      expect(r.recordCount, 0);
    });

    test('single point → no segments, zero stats', () {
      final t = DateTime.utc(2026, 1, 1, 10);
      final r = BalanceTrendCalculator.calculate([_rec(t, 100, 0.5)]);
      expect(r.dailyPoints.length, 1);
      expect(r.totalDays, 0);
      expect(r.currentPrice, 0.5);
    });

    test('normal consumption & price interpolation', () {
      final r = BalanceTrendCalculator.calculate([
        _rec(DateTime.utc(2026, 1, 1, 10), 100, 0.5),
        _rec(DateTime.utc(2026, 1, 3, 10), 94, 0.7),
      ]);
      expect(r.totalKwh, closeTo(6, 1e-9));
      expect(r.totalCost, closeTo(3.6, 1e-9));
      expect(r.dailyAvgCost, closeTo(1.8, 1e-9));
    });

    test('unknown recharge segment (netKwh<0) is skipped', () {
      final r = BalanceTrendCalculator.calculate([
        _rec(DateTime.utc(2026, 1, 1, 10), 100, 0.5),
        _rec(DateTime.utc(2026, 1, 3, 10), 94, 0.5),
        _rec(DateTime.utc(2026, 1, 5, 10), 150, 0.5),
        _rec(DateTime.utc(2026, 1, 7, 10), 140, 0.5),
      ]);
      expect(r.skippedRechargeSegments, 1);
      expect(r.totalKwh, closeTo(16, 1e-9));
      expect(r.totalCost, closeTo(8, 1e-9));
      expect(r.totalDays, closeTo(4, 1e-9));
    });

    test('same-day records integrate raw segments while keeping daily chart points', () {
      final r = BalanceTrendCalculator.calculate([
        _rec(DateTime.utc(2026, 1, 1, 0), 100, 0.5),
        _rec(DateTime.utc(2026, 1, 1, 6), 95, 0.5),
        _rec(DateTime.utc(2026, 1, 1, 12), 90, 0.5),
        _rec(DateTime.utc(2026, 1, 2, 2), 85, 0.5),
      ]);
      expect(r.dailyPoints.length, 2);
      expect(r.dailyPoints[0].balance, 90);
      expect(r.totalKwh, closeTo(15, 1e-9));
    });

    test(
      'self recharge back to exact original balance computes exact usage',
      () {
        final r = BalanceTrendCalculator.calculate(
          [
            _rec(DateTime.utc(2026, 1, 1, 2), 100, 0.5),
            _rec(DateTime.utc(2026, 1, 2, 2), 100, 0.5),
          ],
          recharges: [
            _chg('E1', DateTime.utc(2026, 1, 1, 12), 5.0),
            // 支付成功(2) 与 未支付(3) 不计入
            _chg(
              'E2',
              DateTime.utc(2026, 1, 1, 13),
              10.0,
              orderState: BalanceRecharge.statePaidPending,
            ),
            _chg(
              'E3',
              DateTime.utc(2026, 1, 1, 14),
              20.0,
              orderState: BalanceRecharge.stateUnpaid,
            ),
          ],
        );
        expect(r.totalKwh, closeTo(10, 1e-9));
        expect(r.totalCost, closeTo(5, 1e-9));
        expect(r.knownRechargeYuan, closeTo(5, 1e-9));
        expect(r.matchedRechargeCount, 1);
        expect(r.skippedRechargeSegments, 0);
      },
    );

    test('meter credit delay across snapshot boundary is re-associated', () {
      final r = BalanceTrendCalculator.calculate(
        [
          _rec(DateTime.utc(2026, 1, 1, 0, 0, 0), 100, 0.5),
          _rec(DateTime.utc(2026, 1, 1, 0, 23, 0), 99, 0.5),
          _rec(DateTime.utc(2026, 1, 1, 12, 0, 0), 114, 0.5),
        ],
        recharges: [_chg('E_DELAY', DateTime.utc(2026, 1, 1, 0, 22, 44), 10.0)],
      );
      expect(r.skippedRechargeSegments, 0);
      expect(r.totalKwh, closeTo(6, 1e-9));
      expect(r.totalCost, closeTo(3, 1e-9));

      // 反向时钟偏差：手机时钟比服务端慢 10 秒，刚充完电刷新时订单时间略晚于末次采样点
      final slowClock = BalanceTrendCalculator.calculate(
        [
          _rec(DateTime.utc(2026, 1, 1, 0, 0, 0), 100, 0.5),
          _rec(DateTime.utc(2026, 1, 1, 11, 59, 50), 114, 0.5),
        ],
        recharges: [_chg('E_SKEW', DateTime.utc(2026, 1, 1, 12, 0, 0), 10.0)],
      );
      expect(slowClock.skippedRechargeSegments, 0);
      expect(slowClock.totalKwh, closeTo(6, 1e-9));
    });

    test('到账前连续刷新，5 分钟内跨多个采样点只补偿一次', () {
      final start = DateTime.utc(2026, 12, 24, 10);
      DateTime at(int minutes) => start.add(Duration(minutes: minutes));
      final trend = BalanceTrendCalculator.calculate(
        [
          _rec(at(0), 100, .5),
          _rec(at(60), 99, .5),
          _rec(at(61), 99, .5),
          _rec(at(62), 119, .5),
        ],
        recharges: [_chg('delayed', at(59), 10)],
      );
      expect(trend.totalKwh, 1);
      expect(trend.totalCost, .5);
      expect(trend.matchedRechargeCount, 1);
      expect(trend.skippedRechargeSegments, 0);
    });

    test('反向时钟偏差可跨多次采样，超过 5 分钟不能再匹配', () {
      final start = DateTime.utc(2026, 12, 24, 10);
      DateTime at(int minutes) => start.add(Duration(minutes: minutes));
      final records = [
        _rec(at(0), 100, .5),
        _rec(at(60), 119, .5),
        _rec(at(61), 119, .5),
        _rec(at(62), 118, .5),
      ];
      final trend = BalanceTrendCalculator.calculate(
        records,
        recharges: [_chg('skew', at(65), 10)],
      );
      expect(trend.totalKwh, 2);
      expect(trend.matchedRechargeCount, 1);
      final late = BalanceTrendCalculator.calculate(
        records,
        recharges: [_chg('late', at(66), 10)],
      );
      expect(late.skippedRechargeSegments, 1);
      expect(late.matchedRechargeCount, 0);
    });

    test('已用于解释原段余额上涨的订单不能再次补偿', () {
      final start = DateTime.utc(2026, 12, 24, 10);
      DateTime at(int minutes) => start.add(Duration(minutes: minutes));
      final trend = BalanceTrendCalculator.calculate(
        [
          _rec(at(0), 100, .5),
          _rec(at(60), 119, .5),
          _rec(at(61), 119, .5),
          _rec(at(62), 139, .5),
        ],
        recharges: [_chg('credited', at(59), 10)],
      );
      expect(trend.totalKwh, 1);
      expect(trend.knownRechargeYuan, 10);
      expect(trend.skippedRechargeSegments, 1);
    });

    test('Beijing day boundary splits chart points properly', () {
      final sameDay = BalanceTrendCalculator.calculate([
        _rec(DateTime.utc(2026, 7, 19, 18), 100, 0.5),
        _rec(DateTime.utc(2026, 7, 20, 15, 30), 94, 0.5),
      ]);
      expect(sameDay.dailyPoints.length, 1);
      expect(sameDay.totalKwh, closeTo(6, 1e-9));

      final twoDays = BalanceTrendCalculator.calculate([
        _rec(DateTime.utc(2026, 7, 20, 15, 30), 100, 0.5),
        _rec(DateTime.utc(2026, 7, 20, 18), 94, 0.5),
      ]);
      expect(twoDays.dailyPoints.length, 2);
      expect(twoDays.totalKwh, closeTo(6, 1e-9));
    });
  });
}
