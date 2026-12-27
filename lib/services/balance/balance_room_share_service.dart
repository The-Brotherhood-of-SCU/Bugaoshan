import 'package:bugaoshan/scu_backend/payapp/balance_query_service.dart'
    show BalanceQueryException;
import 'package:bugaoshan/services/balance/balance_room_share_codec.dart';
import 'package:bugaoshan/services/database_service.dart';

/// 寝室电费共享。调用方传入操作开始时选定的房间和电费类型。
class BalanceRoomShareService {
  const BalanceRoomShareService(this._db);

  final DatabaseService _db;

  /// 仅导出已上账的充值，保留原始订单号供舍友回传时去重。
  Future<String> exportData({
    required String roomKey,
    required int balanceType,
    required DateTime since,
    bool compress = false,
  }) async {
    final records = await _db.getBalanceRecords(
      roomKey: roomKey,
      balanceType: balanceType,
      since: since,
    );
    final recharges = await _db.getBalanceRecharges(
      roomKey: roomKey,
      balanceType: balanceType,
      since: since,
      onlyCredited: true,
    );
    final encode = compress
        ? BalanceRoomShareCodec.encodeGzip
        : BalanceRoomShareCodec.encodeJson;
    return encode(
      roomKey: roomKey,
      balanceType: balanceType,
      records: records,
      recharges: recharges,
    );
  }

  Future<BalanceRoomImportResult> importData({
    required String roomKey,
    required int balanceType,
    required String rawJson,
  }) async {
    final BalanceRoomSharePayload payload;
    try {
      payload = BalanceRoomShareCodec.decode(rawJson, localRoomKey: roomKey);
    } on FormatException catch (e) {
      throw BalanceQueryException(e.message);
    }
    if (payload.roomKey != roomKey || payload.balanceType != balanceType) {
      throw BalanceQueryException('导入数据的房间或电费类型与当前页面不一致');
    }
    return _db.mergeBalanceRoomShare(payload);
  }
}
