part of 'balance_query_provider.dart';

/// 订单查询按账号合并请求，已上账记录仍由同一房间共享。
extension _BalanceOrderSync on BalanceQueryProvider {
  _OrderSyncKey? _orderSyncKeyFor(RoomBinding binding, int balanceType) {
    final active = (_prefs.getString(kScuUserNumber) ?? '').trim();
    final cusNo = active.isNotEmpty ? active : binding.cusNo.trim();
    if (cusNo.isEmpty) return null;
    return _OrderSyncKey(_roomKeyFor(binding), balanceType, cusNo);
  }

  /// 返回 null 表示仍在冷却期，可直接复用已有趋势。
  Future<void>? _syncOrdersIfNeeded(
    RoomBinding binding,
    _OrderSyncKey key, {
    required bool force,
  }) {
    final entry = _orderSyncEntries.putIfAbsent(key, _OrderSyncEntry.new);
    if (entry.inFlight != null) return entry.inFlight;
    final lastUpdated = entry.updatedAt;
    if (!force &&
        lastUpdated != null &&
        _now().difference(lastUpdated) < _orderSyncCacheDuration) {
      return null;
    }
    return entry.inFlight = _syncOrders(
      binding,
      key,
      entry,
      incremental: !force && lastUpdated != null,
    );
  }

  Future<void> _syncOrders(
    RoomBinding binding,
    _OrderSyncKey key,
    _OrderSyncEntry entry, {
    required bool incremental,
  }) async {
    // 删除绑定会驱逐条目。即使随后重新绑定同一房间，旧请求也不能回写。
    bool isCurrent() => identical(_orderSyncEntries[key], entry);
    try {
      final nowUtc = _now().toUtc();
      final cutoff = nowUtc.subtract(_balanceHistoryRetention);
      final pendingCutoff = nowUtc.subtract(_orderPendingTrackWindow);
      final existing = incremental
          ? await _db.getBalanceRecharges(
              roomKey: key.roomKey,
              balanceType: key.balanceType,
            )
          : const <BalanceRecharge>[];
      // 舍友导入的订单可能只覆盖部分历史，不能用来判定已同步到哪一页。
      final knownTerminal = {
        for (final r in existing)
          if (r.source == BalanceRecharge.sourceApiSelf &&
              (r.orderState == BalanceRecharge.stateCredited ||
                  r.orderState == BalanceRecharge.stateUnpaid))
            r.orderNo,
      };
      final pendingOrderNos = {
        for (final r in existing)
          if (r.orderState == BalanceRecharge.statePaidPending &&
              !r.timestamp.isBefore(pendingCutoff))
            r.orderNo,
      };

      final toUpsert = <BalanceRecharge>[];
      var totalPages = 1;
      for (
        int page = 1;
        page <= totalPages && page <= _orderSyncMaxPages;
        page++
      ) {
        if (!isCurrent()) return;
        final orderPage = await _payappApi.queryOrder(
          cusNo: key.cusNo,
          type: key.balanceType,
          pageIndex: page,
          pageSize: _orderSyncPageSize,
        );
        if (!isCurrent()) return;
        if (orderPage.pages > 0) totalPages = orderPage.pages;
        if (orderPage.rows.isEmpty) break;

        var allOlderThanCutoff = true;
        var sawMatchingRow = false;
        var allMatchingAlreadyTerminal = true;
        for (final item in orderPage.rows) {
          final ts = item.timestamp;
          if (ts == null || item.orderNo.isEmpty) {
            allOlderThanCutoff = false;
            continue;
          }
          if (ts.isBefore(cutoff)) continue;
          allOlderThanCutoff = false;
          if (!binding.matchesFeeName(item.feeName)) continue;
          sawMatchingRow = true;
          if (!knownTerminal.contains(item.orderNo)) {
            allMatchingAlreadyTerminal = false;
          }
          pendingOrderNos.remove(item.orderNo);
          toUpsert.add(
            BalanceRecharge(
              orderNo: item.orderNo,
              roomKey: key.roomKey,
              balanceType: key.balanceType,
              timestamp: ts,
              amountYuan: item.rechargeAmt,
              orderState: item.orderState,
              source: BalanceRecharge.sourceApiSelf,
            ),
          );
        }

        if (allOlderThanCutoff) break;
        if (incremental &&
            sawMatchingRow &&
            allMatchingAlreadyTerminal &&
            pendingOrderNos.isEmpty) {
          break;
        }
      }

      if (toUpsert.isNotEmpty) {
        await _db.upsertBalanceRecharges(toUpsert);
        if (!isCurrent()) return;
        _invalidateTrendCache(key.roomKey, key.balanceType);
      }
      await _db.deleteBalanceRechargesBefore(cutoff);
      entry.updatedAt = _now();
    } catch (e, stackTrace) {
      AppLog.e(
        BalanceQueryProvider._tag,
        '同步充值记录失败',
        error: e,
        stackTrace: stackTrace,
      );
    } finally {
      entry.inFlight = null;
    }
  }
}
