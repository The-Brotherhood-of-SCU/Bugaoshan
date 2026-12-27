import 'dart:convert';
import 'dart:io';

import 'package:bugaoshan/models/balance_recharge.dart';
import 'package:bugaoshan/models/balance_record.dart';
import 'package:bugaoshan/utils/json_utils.dart';

/// 寝室电费快照 JSON / Gzip 编解码器（保留原始 `orderNo` 幂等去重，不含学号姓名）。
class BalanceRoomShareCodec {
  static const String gzipPrefix = 'BGS-ELEC-GZ:';
  static const int currentVersion = 1;
  static final RegExp _gzipPattern = RegExp(r'BGS-ELEC-GZ:[A-Za-z0-9_\-=]+');

  /// 只规范化手输的房间号，保留校区、楼栋和单元编码的大小写。
  static String _shareRoomKey(String key) {
    final start = key.lastIndexOf('_') + 1;
    return key.substring(0, start) + key.substring(start).trim().toUpperCase();
  }

  static String encodeJson({
    required String roomKey,
    required int balanceType,
    required List<BalanceRecord> records,
    required List<BalanceRecharge> recharges,
  }) => jsonEncode({
    'v': currentVersion,
    'roomKey': _shareRoomKey(roomKey),
    'balanceType': balanceType,
    'records': [
      for (final r in records)
        [r.timestamp.millisecondsSinceEpoch, r.balance, r.price],
    ],
    'recharges': [
      for (final c in recharges)
        if (c.isCredited)
          [c.orderNo, c.timestamp.millisecondsSinceEpoch, c.amountYuan],
    ],
  });

  static String encodeGzip({
    required String roomKey,
    required int balanceType,
    required List<BalanceRecord> records,
    required List<BalanceRecharge> recharges,
  }) {
    final raw = encodeJson(
      roomKey: roomKey,
      balanceType: balanceType,
      records: records,
      recharges: recharges,
    );
    return '$gzipPrefix${base64Url.encode(gzip.encode(utf8.encode(raw)))}';
  }

  /// 自动识别明文 JSON 与 `BGS-ELEC-GZ:` 压缩串。
  /// 同一房间的大小写可能不同，匹配后使用本机原有的 key 写入采样与订单，
  /// 以便和升级前保存的历史记录一起查询、去重。
  static BalanceRoomSharePayload decode(
    String rawInput, {
    String? localRoomKey,
  }) {
    final trimmed = rawInput.trim();
    if (trimmed.isEmpty) throw const FormatException('导入内容为空');

    final gzMatch = _gzipPattern.firstMatch(trimmed);
    final String jsonText;
    if (gzMatch != null) {
      final encoded = gzMatch.group(0)!.substring(gzipPrefix.length);
      try {
        jsonText = utf8.decode(gzip.decode(base64Url.decode(encoded)));
      } catch (_) {
        throw const FormatException('Gzip 压缩数据损坏或无法解压');
      }
    } else {
      jsonText = trimmed;
    }

    final Object? decoded;
    try {
      decoded = jsonDecode(jsonText);
    } catch (_) {
      throw const FormatException('未识别到有效 JSON 或 Gzip 同步数据');
    }
    if (decoded is! Map) throw const FormatException('导入数据结构无效');

    final map = Map<String, dynamic>.from(decoded);
    final version = safeInt(map['v']);
    if (version != currentVersion) {
      throw FormatException('不支持的数据版本: $version');
    }
    final sharedKey = safeString(map['roomKey']).trim();
    final balanceType = safeInt(map['balanceType']);
    if (sharedKey.isEmpty || (balanceType != 1 && balanceType != 2)) {
      throw const FormatException('房间标识或电费类型无效');
    }

    final roomKey =
        localRoomKey != null &&
            _shareRoomKey(localRoomKey) == _shareRoomKey(sharedKey)
        ? localRoomKey
        : sharedKey;
    final records = <BalanceRecord>[
      for (final item in (map['records'] as List? ?? const []))
        if (item is List && item.length >= 3 && safeInt(item[0]) > 0)
          if (safeDouble(item[1], fallback: double.nan).isFinite &&
              safeDouble(item[2], fallback: double.nan).isFinite &&
              safeDouble(item[2]) >= 0)
            BalanceRecord(
              roomKey: roomKey,
              balanceType: balanceType,
              timestamp: DateTime.fromMillisecondsSinceEpoch(
                safeInt(item[0]),
                isUtc: true,
              ),
              balance: safeDouble(item[1]),
              price: safeDouble(item[2]),
            ),
    ];

    final recharges = <BalanceRecharge>[
      for (final item in (map['recharges'] as List? ?? const []))
        if (item is List &&
            item.length >= 3 &&
            safeString(item[0]).trim().isNotEmpty &&
            safeInt(item[1]) > 0)
          if (safeDouble(item[2], fallback: double.nan).isFinite &&
              safeDouble(item[2]) > 0)
            BalanceRecharge(
              orderNo: safeString(item[0]).trim(),
              roomKey: roomKey,
              balanceType: balanceType,
              timestamp: DateTime.fromMillisecondsSinceEpoch(
                safeInt(item[1]),
                isUtc: true,
              ),
              amountYuan: safeDouble(item[2]),
              orderState: BalanceRecharge.stateCredited,
              source: BalanceRecharge.sourceShared,
            ),
    ];

    return BalanceRoomSharePayload(
      roomKey: roomKey,
      balanceType: balanceType,
      records: List.unmodifiable(records),
      recharges: List.unmodifiable(recharges),
    );
  }
}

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
}
