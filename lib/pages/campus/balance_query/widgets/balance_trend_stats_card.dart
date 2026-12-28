import 'package:flutter/material.dart';
import 'package:bugaoshan/l10n/app_localizations.dart';
import 'package:bugaoshan/pages/campus/balance_query/widgets/balance_trend_format.dart';
import 'package:bugaoshan/services/balance/balance_trend_calculator.dart';
import 'package:bugaoshan/widgets/common/styled_card.dart';

/// 趋势统计卡片:日均电费主指标 + 累计明细 + 充值段提示。
///
/// 加载中([isLoading] = true)时所有数值位置显示 `—`,
/// 避免加载完成后 UI 结构跳变闪烁。
class BalanceTrendStatsCard extends StatelessWidget {
  final TrendResult trend;
  final bool isLoading;
  final Color themeColor;

  const BalanceTrendStatsCard({
    super.key,
    required this.trend,
    required this.isLoading,
    required this.themeColor,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final l10n = AppLocalizations.of(context)!;

    if (!isLoading && trend.recordCount == 0) {
      return StyledCard(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            children: [
              Icon(
                Icons.insights_outlined,
                size: 48,
                color: theme.colorScheme.outline,
              ),
              const SizedBox(height: 12),
              Text(
                l10n.balanceTrendNoData,
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
                textAlign: TextAlign.center,
              ),
            ],
          ),
        ),
      );
    }

    const placeholder = 'N/A';
    return StyledCard(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // 主指标:日均电费
            Center(
              child: Column(
                children: [
                  Text(
                    l10n.balanceTrendDailyAvgCost,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    isLoading ? placeholder : formatMoney(trend.dailyAvgCost),
                    style: theme.textTheme.displaySmall?.copyWith(
                      fontWeight: FontWeight.bold,
                      color: themeColor,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    isLoading
                        ? placeholder
                        : '${formatNumber(trend.dailyAvgKwh, decimals: 3)} ${l10n.unitKwh}',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
            const Divider(height: 32),
            _infoRow(
              context,
              l10n.balanceTrendTotalCost,
              isLoading ? placeholder : formatMoney(trend.totalCost),
            ),
            _infoRow(
              context,
              l10n.balanceTrendTotalKwh,
              isLoading
                  ? placeholder
                  : '${formatNumber(trend.totalKwh, decimals: 3)} ${l10n.unitKwh}',
            ),
            _infoRow(
              context,
              l10n.balanceTrendTotalDays,
              isLoading
                  ? placeholder
                  : formatNumber(trend.totalDays, decimals: 1),
            ),
            _infoRow(
              context,
              l10n.balanceTrendCurrentPrice,
              isLoading
                  ? placeholder
                  : '${formatNumber(trend.currentPrice, decimals: 4)} ${l10n.balanceTrendUnitYuanPerKwh}',
            ),
            _infoRow(
              context,
              l10n.balanceTrendRecordCount,
              isLoading ? placeholder : '${trend.recordCount}',
            ),
            if (!isLoading && trend.knownRechargeYuan > 0)
              _infoRow(
                context,
                l10n.balanceTrendKnownRecharges,
                '${formatMoney(trend.knownRechargeYuan)} (${trend.matchedRechargeCount})',
              ),
            if (!isLoading && trend.skippedRechargeSegments > 0)
              _infoRow(
                context,
                l10n.balanceTrendSkippedRecharge,
                '${trend.skippedRechargeSegments}',
              ),
            if (!isLoading &&
                trend.firstRecordTime != null &&
                trend.lastRecordTime != null)
              _infoRow(
                context,
                l10n.balanceTrendRecordRange,
                '${formatDate(trend.firstRecordTime!)} ~ ${formatDate(trend.lastRecordTime!)}',
              ),
          ],
        ),
      ),
    );
  }

  Widget _infoRow(BuildContext context, String label, String value) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // label 占固有宽度(不参与弹性分配),不换行只省略。
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: theme.textTheme.bodyMedium?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(width: 12),
          // 值文本占满 label 右侧的剩余空间(利用 label 短时的空白),
          // 允许换行,避免长值(如记录时间范围)被单行省略截断。
          Expanded(
            child: Text(
              value,
              textAlign: TextAlign.right,
              style: theme.textTheme.bodyMedium?.copyWith(
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
