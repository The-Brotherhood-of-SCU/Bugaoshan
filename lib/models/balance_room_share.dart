import 'package:bugaoshan/models/balance_recharge.dart';
import 'package:bugaoshan/models/balance_record.dart';

/// 单个房间、单种电费的共享快照。
class BalanceRoomSharePayload {
  final String roomKey;
  final int balanceType;
  final List<BalanceRecord> records;
  final List<BalanceRecharge> recharges;

  const BalanceRoomSharePayload({
    required this.roomKey,
    required this.balanceType,
    required this.records,
    required this.recharges,
  });
}

class BalanceRoomImportResult {
  final int addedRecords;
  final int addedRecharges;

  const BalanceRoomImportResult({
    required this.addedRecords,
    required this.addedRecharges,
  });

  bool get hasChanges => addedRecords > 0 || addedRecharges > 0;
}
