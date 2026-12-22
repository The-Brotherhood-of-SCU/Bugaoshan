import 'package:bugaoshan/models/balance_recharge.dart';
import 'package:bugaoshan/models/balance_record.dart';
import 'package:bugaoshan/utils/beijing_time.dart';

/// 电费/空调余额趋势计算纯函数工具。
///
/// - 折线图按北京日历日（UTC+8）取每日最后一条作为 [TrendResult.dailyPoints]；
/// - 消耗统计基于**原始相邻采样点**逐段积分，并将区间内已上账充值（`orderState == 1`）
///   补偿回消耗：`kwh = (b_a - b_b) + M / p_avg`、`cost = (b_a - b_b) * p_avg + M`；
/// - 对落在采样点 ±5 分钟边界内的充值做上账延迟重对齐；
/// - 扣完已知充值后仍为负的段视为未知充值段（多为舍友充值），跳过不计入统计。
class BalanceTrendCalculator {
  static const Duration creditDelayTolerance = Duration(minutes: 5);
  static const double _eps = 1e-6;

  static TrendResult calculate(
    List<BalanceRecord> records, {
    List<BalanceRecharge> recharges = const [],
  }) {
    if (records.isEmpty) return const TrendResult.empty();

    final sorted = List<BalanceRecord>.of(records)
      ..sort((a, b) => a.timestamp.compareTo(b.timestamp));
    final points = <BalanceRecord>[];
    for (final r in sorted) {
      if (points.isNotEmpty && points.last.timestamp == r.timestamp) {
        points[points.length - 1] = r;
      } else {
        points.add(r);
      }
    }

    final dailyMap = <DateTime, BalanceRecord>{};
    for (final r in points) {
      final day = beijingDayBucket(r.timestamp);
      final existing = dailyMap[day];
      if (existing == null || r.timestamp.isAfter(existing.timestamp)) {
        dailyMap[day] = r;
      }
    }
    final dailyPoints = dailyMap.values.toList()
      ..sort((a, b) => a.timestamp.compareTo(b.timestamp));

    final segmentCount = points.length - 1;
    if (segmentCount <= 0) {
      return TrendResult(
        dailyPoints: dailyPoints,
        dailyAvgCost: 0,
        dailyAvgKwh: 0,
        totalCost: 0,
        totalKwh: 0,
        totalDays: 0,
        skippedRechargeSegments: 0,
        recordCount: records.length,
        firstRecordTime: sorted.first.timestamp,
        lastRecordTime: sorted.last.timestamp,
        currentPrice: dailyPoints.last.price,
      );
    }

    final credited = recharges.where((r) => r.isCredited).toList()
      ..sort((a, b) => a.timestamp.compareTo(b.timestamp));
    final segRecharges = List.generate(segmentCount, (_) => <BalanceRecharge>[]);
    final leading = <BalanceRecharge>[];
    final trailing = <BalanceRecharge>[];
    final firstTime = points.first.timestamp;
    final lastTime = points.last.timestamp;

    var segCursor = 0;
    for (final r in credited) {
      if (r.timestamp.isAfter(lastTime)) {
        if (r.timestamp.difference(lastTime) <= creditDelayTolerance) {
          trailing.add(r);
        }
        continue;
      }
      if (!r.timestamp.isAfter(firstTime)) {
        if (firstTime.difference(r.timestamp) <= creditDelayTolerance) {
          leading.add(r);
        }
        continue;
      }
      while (segCursor < segmentCount - 1 &&
          r.timestamp.isAfter(points[segCursor + 1].timestamp)) {
        segCursor++;
      }
      segRecharges[segCursor].add(r);
    }

    _reassociateBoundaryRecharges(points, segRecharges, leading, trailing);

    double totalCost = 0;
    double totalKwh = 0;
    double totalDays = 0;
    double knownRechargeYuan = 0;
    int matchedRechargeCount = 0;
    int skippedRechargeSegments = 0;

    for (int i = 0; i < segmentCount; i++) {
      final a = points[i];
      final b = points[i + 1];
      final dt = b.timestamp.difference(a.timestamp).inSeconds / 86400.0;
      if (dt <= 0) continue;

      final pAvg = _segmentPrice(a, b);
      final yuan = _sumYuan(segRecharges[i]);
      final db = a.balance - b.balance;
      final netKwh = db + (pAvg > 0 ? yuan / pAvg : 0.0);
      if (netKwh < -_eps) {
        skippedRechargeSegments++;
        continue;
      }
      final netCost = db * pAvg + yuan;
      totalKwh += netKwh < 0 ? 0.0 : netKwh;
      totalCost += netCost < 0 ? 0.0 : netCost;
      totalDays += dt;
      knownRechargeYuan += yuan;
      matchedRechargeCount += segRecharges[i].length;
    }

    return TrendResult(
      dailyPoints: dailyPoints,
      dailyAvgCost: totalDays > 0 ? totalCost / totalDays : 0,
      dailyAvgKwh: totalDays > 0 ? totalKwh / totalDays : 0,
      totalCost: totalCost,
      totalKwh: totalKwh,
      totalDays: totalDays,
      skippedRechargeSegments: skippedRechargeSegments,
      recordCount: records.length,
      firstRecordTime: sorted.first.timestamp,
      lastRecordTime: sorted.last.timestamp,
      currentPrice: dailyPoints.last.price,
      knownRechargeYuan: knownRechargeYuan,
      matchedRechargeCount: matchedRechargeCount,
    );
  }

  static void _reassociateBoundaryRecharges(
    List<BalanceRecord> points,
    List<List<BalanceRecharge>> segRecharges,
    List<BalanceRecharge> leading,
    List<BalanceRecharge> trailing,
  ) {
    final m = segRecharges.length;
    for (int k = leading.length - 1;
        k >= 0 && _netKwh(points[0], points[1], segRecharges[0]) < -_eps;
        k--) {
      segRecharges[0].add(leading[k]);
    }
    for (int k = 0;
        k < trailing.length &&
            _netKwh(points[m - 1], points[m], segRecharges[m - 1]) < -_eps;
        k++) {
      segRecharges[m - 1].add(trailing[k]);
    }
    // 前向顺延：下单早于采样，电表上账晚于采样
    for (int i = 0; i < m - 1; i++) {
      if (_netKwh(points[i + 1], points[i + 2], segRecharges[i + 1]) >= -_eps) {
        continue;
      }
      final boundary = points[i + 1].timestamp;
      final cur = segRecharges[i];
      for (int k = cur.length - 1; k >= 0; k--) {
        if (boundary.difference(cur[k].timestamp) > creditDelayTolerance) break;
        final moved = cur.removeAt(k);
        if (_netKwh(points[i], points[i + 1], cur) >= -_eps) {
          segRecharges[i + 1].insert(0, moved);
          if (_netKwh(points[i + 1], points[i + 2], segRecharges[i + 1]) >=
              -_eps) {
            break;
          }
        } else {
          cur.insert(k, moved);
        }
      }
    }
    // 后向回拉：手机时钟略慢于服务端，到账已体现在前一段采样中
    for (int i = m - 1; i >= 1; i--) {
      if (_netKwh(points[i - 1], points[i], segRecharges[i - 1]) >= -_eps) {
        continue;
      }
      final boundary = points[i].timestamp;
      final cur = segRecharges[i];
      for (int k = 0; k < cur.length;) {
        if (cur[k].timestamp.difference(boundary) > creditDelayTolerance) break;
        final moved = cur.removeAt(k);
        if (_netKwh(points[i], points[i + 1], cur) >= -_eps) {
          segRecharges[i - 1].add(moved);
          if (_netKwh(points[i - 1], points[i], segRecharges[i - 1]) >= -_eps) {
            break;
          }
        } else {
          cur.insert(k, moved);
          k++;
        }
      }
    }
  }

  static double _segmentPrice(BalanceRecord a, BalanceRecord b) {
    if (a.price > 0 && b.price > 0) return (a.price + b.price) / 2;
    return a.price > 0 ? a.price : b.price;
  }

  static double _sumYuan(List<BalanceRecharge> list) {
    var sum = 0.0;
    for (final r in list) {
      sum += r.amountYuan;
    }
    return sum;
  }

  static double _netKwh(
    BalanceRecord a,
    BalanceRecord b,
    List<BalanceRecharge> list,
  ) {
    final p = _segmentPrice(a, b);
    return (a.balance - b.balance) + (p > 0 ? _sumYuan(list) / p : 0.0);
  }
}

class TrendResult {
  final List<BalanceRecord> dailyPoints;
  final double dailyAvgCost;
  final double dailyAvgKwh;
  final double totalCost;
  final double totalKwh;
  final double totalDays;
  final int skippedRechargeSegments;
  final int recordCount;
  final DateTime? firstRecordTime;
  final DateTime? lastRecordTime;
  final double currentPrice;
  final double knownRechargeYuan;
  final int matchedRechargeCount;

  const TrendResult({
    required this.dailyPoints,
    required this.dailyAvgCost,
    required this.dailyAvgKwh,
    required this.totalCost,
    required this.totalKwh,
    required this.totalDays,
    required this.skippedRechargeSegments,
    required this.recordCount,
    required this.firstRecordTime,
    required this.lastRecordTime,
    required this.currentPrice,
    this.knownRechargeYuan = 0,
    this.matchedRechargeCount = 0,
  });

  const TrendResult.empty()
    : dailyPoints = const [],
      dailyAvgCost = 0,
      dailyAvgKwh = 0,
      totalCost = 0,
      totalKwh = 0,
      totalDays = 0,
      skippedRechargeSegments = 0,
      recordCount = 0,
      firstRecordTime = null,
      lastRecordTime = null,
      currentPrice = 0,
      knownRechargeYuan = 0,
      matchedRechargeCount = 0;
}
