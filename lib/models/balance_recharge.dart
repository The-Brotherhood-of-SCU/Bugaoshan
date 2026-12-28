import 'package:bugaoshan/utils/json_utils.dart';

/// 电费/空调充值记录（持久化于 `balance_recharges` 表）。
///
/// 订单状态码与 SCU 缴费平台前端一致：
/// - `1`：上账成功（唯一已写入电表余额、参与耗电补偿的状态）
/// - `2`：支付成功（待上账，不参与补偿，下次同步继续更新）
/// - `3`：未支付（终态，不参与补偿）
class BalanceRecharge {
  static const int stateCredited = 1;
  static const int statePaidPending = 2;
  static const int stateUnpaid = 3;

  static const String sourceApiSelf = 'api_self';
  static const String sourceShared = 'shared';

  final String orderNo;
  final String roomKey;
  final int balanceType;
  final DateTime timestamp;
  final double amountYuan;
  final int orderState;
  final String source;

  const BalanceRecharge({
    required this.orderNo,
    required this.roomKey,
    required this.balanceType,
    required this.timestamp,
    required this.amountYuan,
    required this.orderState,
    required this.source,
  });

  bool get isCredited => orderState == stateCredited && amountYuan > 0;

  factory BalanceRecharge.fromRow(Map<String, dynamic> row) => BalanceRecharge(
    orderNo: safeString(row['order_no']),
    roomKey: safeString(row['room_key']),
    balanceType: safeInt(row['balance_type']),
    timestamp: DateTime.fromMillisecondsSinceEpoch(
      safeInt(row['timestamp']),
      isUtc: true,
    ),
    amountYuan: safeDouble(row['amount_yuan']),
    orderState: safeInt(row['order_state']),
    source: safeString(row['source'], fallback: sourceApiSelf),
  );

  Map<String, dynamic> toRow() => {
    'order_no': orderNo,
    'room_key': roomKey,
    'balance_type': balanceType,
    'timestamp': timestamp.millisecondsSinceEpoch,
    'amount_yuan': amountYuan,
    'order_state': orderState,
    'source': source,
  };
}
