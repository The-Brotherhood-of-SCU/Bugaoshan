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

    final segments = [
      for (var i = 0; i < segmentCount; i++)
        _UsageSegment(points[i], points[i + 1]),
    ];
    _assignRecharges(segments, recharges);

    double totalCost = 0;
    double totalKwh = 0;
    double totalDays = 0;
    double knownRechargeYuan = 0;
    int matchedRechargeCount = 0;
    int skippedRechargeSegments = 0;

    for (final segment in segments) {
      final netKwh = segment.netKwh;
      if (netKwh < -_eps) {
        skippedRechargeSegments++;
        continue;
      }
      totalKwh += netKwh < 0 ? 0.0 : netKwh;
      totalCost += segment.netCost < 0 ? 0.0 : segment.netCost;
      final dt = segment.end.timestamp.difference(segment.start.timestamp);
      totalDays += dt.inMicroseconds / Duration.microsecondsPerDay;
      knownRechargeYuan += segment.rechargeYuan;
      matchedRechargeCount += segment.rechargeCount;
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

  /// 先按 (起点, 终点] 入账，再逐笔处理延迟到账和时钟偏差。
  /// 即使窗口中连续刷新多次，也只把一笔订单移到一个余额上涨的区间。
  static void _assignRecharges(
    List<_UsageSegment> segments,
    List<BalanceRecharge> recharges,
  ) {
    final credited = recharges.where((r) => r.isCredited).toList()
      ..sort((a, b) => a.timestamp.compareTo(b.timestamp));
    final assignments = <(BalanceRecharge, _UsageSegment?)>[];
    var cursor = 0;
    for (final order in credited) {
      while (cursor < segments.length &&
          order.timestamp.isAfter(segments[cursor].end.timestamp)) {
        cursor++;
      }
      // 采样范围外的订单也可能在边界附近到账，仅在能匹配上涨段时计入。
      final source =
          cursor < segments.length &&
              order.timestamp.isAfter(segments[cursor].start.timestamp)
          ? segments[cursor]
          : null;
      source?.add(order);
      assignments.add((order, source));
    }

    var first = 0;
    for (final (order, source) in assignments) {
      // 原段已经用这笔充值解释了余额上涨，不能再挪给其他段。
      if (source != null &&
          source.kwhWith(source.rechargeYuan - order.amountYuan) < -_eps) {
        continue;
      }
      while (first < segments.length &&
          order.timestamp.difference(segments[first].end.timestamp) >
              creditDelayTolerance) {
        first++;
      }
      _UsageSegment? target;
      var nearest = creditDelayTolerance;
      for (var i = first; i < segments.length; i++) {
        final candidate = segments[i];
        final delay = candidate.start.timestamp.difference(order.timestamp);
        if (delay > nearest) break;
        if (candidate == source || candidate.netKwh >= -_eps) continue;
        // 按订单到区间最近端点的距离匹配，优先解释下单后才到账的情形。
        final distance = delay.isNegative
            ? order.timestamp.difference(candidate.end.timestamp)
            : delay;
        if (distance <= nearest) {
          nearest = distance;
          target = candidate;
        }
      }
      if (target != null) {
        source?.remove(order);
        target.add(order);
      }
    }
  }
}

class _UsageSegment {
  _UsageSegment(this.start, this.end)
    : price = start.price > 0 && end.price > 0
          ? (start.price + end.price) / 2
          : (start.price > 0 ? start.price : end.price);

  final BalanceRecord start;
  final BalanceRecord end;
  final double price;
  double rechargeYuan = 0;
  int rechargeCount = 0;

  double kwhWith(double yuan) =>
      start.balance - end.balance + (price > 0 ? yuan / price : 0.0);
  double get netKwh => kwhWith(rechargeYuan);
  double get netCost => (start.balance - end.balance) * price + rechargeYuan;

  void add(BalanceRecharge order) {
    rechargeYuan += order.amountYuan;
    rechargeCount++;
  }

  void remove(BalanceRecharge order) {
    rechargeYuan -= order.amountYuan;
    rechargeCount--;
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
