import 'package:bugaoshan/l10n/app_localizations.dart';
import 'package:bugaoshan/third_party/ccfddl/ccfddl.dart';
import 'package:bugaoshan/third_party/ccfddl/ccfddl_service.dart';
import 'package:bugaoshan/theme_shape.dart';
import 'package:bugaoshan/widgets/common/styled_card.dart';
import 'package:bugaoshan/utils/calendar_export_utils.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

CcfddlCalendarLabels ccfddlCalendarLabels(AppLocalizations l10n) =>
    CcfddlCalendarLabels(
      abstractDeadline: l10n.ccfddlMilestoneAbstract,
      submissionDeadline: l10n.ccfddlMilestoneSubmission,
      rebuttalDeadline: l10n.ccfddlMilestoneRebuttal,
      notification: l10n.ccfddlMilestoneDecision,
      originalDeadline: l10n.ccfddlCalendarOriginalDeadline,
      note: l10n.ccfddlCalendarNote,
      conferenceDate: l10n.ccfddlCalendarConferenceDate,
      website: l10n.ccfddlCalendarWebsite,
    );

Future<void> exportCcfddlCalendar(
  BuildContext context,
  CalendarExportPayload payload,
  String title,
) async {
  final l10n = AppLocalizations.of(context)!;
  if (payload.events.isEmpty) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(l10n.ccfddlNoUpcomingToExport),
          behavior: SnackBarBehavior.floating,
        ),
      );
    return;
  }

  final action = await CalendarExportUtils.showActionSheet(
    context,
    l10n,
    title: title,
  );
  if (action == null || !context.mounted) return;
  await CalendarExportUtils.handleExportAction(
    context: context,
    l10n: l10n,
    action: action,
    copyToClipboard: () async => false,
    copySuccessMessage: '',
    copyFailedMessage: '',
    buildCalendarPayload: () => payload,
    logTag: 'CcfddlPage',
  );
}

String ccfddlCategoryName(CcfddlCategory category, BuildContext context) {
  final String lang = Localizations.localeOf(context).languageCode;
  return lang == 'zh' ? category.nameZh : category.nameEn;
}

String ccfddlMilestoneLabel(CcfddlMilestoneKind kind, AppLocalizations l10n) {
  switch (kind) {
    case CcfddlMilestoneKind.abstractDeadline:
      return l10n.ccfddlMilestoneAbstract;
    case CcfddlMilestoneKind.submissionDeadline:
      return l10n.ccfddlMilestoneSubmission;
    case CcfddlMilestoneKind.rebuttalDeadline:
      return l10n.ccfddlMilestoneRebuttal;
    case CcfddlMilestoneKind.decisionDeadline:
      return l10n.ccfddlMilestoneDecision;
  }
}

String formatCcfddlMilestoneTime(
  CcfddlMilestone milestone,
  bool displayUtc8,
  AppLocalizations l10n,
) {
  if (milestone.isTbd) {
    return l10n.ccfddlTbd;
  }
  final DateTime? utc = milestone.utcTime;
  if (displayUtc8 && utc != null) {
    return '${CcfddlTimezoneParser.formatUtc8(utc)} (UTC+8)';
  }
  return '${milestone.rawLocalTime} (${milestone.timezone})';
}

class CcfddlTimezoneChip extends StatelessWidget {
  const CcfddlTimezoneChip({
    super.key,
    required this.displayUtc8,
    required this.onToggle,
  });

  final bool displayUtc8;
  final VoidCallback onToggle;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final duration = MediaQuery.disableAnimationsOf(context)
        ? Duration.zero
        : const Duration(milliseconds: 200);
    const thumbSize = 24.0;
    // 两种文案共用一段宽度，切换时不挤动标题和其他操作。
    final labelWidth = (MediaQuery.textScalerOf(context).scale(12) * 4).clamp(
      48.0,
      68.0,
    );
    final label = displayUtc8 ? 'UTC+8' : l10n.ccfddlTimezoneOrigShort;
    final thumb = AnimatedAlign(
      duration: duration,
      curve: AppCurves.ease,
      alignment: displayUtc8 ? Alignment.centerRight : Alignment.centerLeft,
      child: CircleAvatar(
        radius: thumbSize / 2,
        backgroundColor: scheme.primary,
        child: Icon(
          displayUtc8 ? Icons.schedule_rounded : Icons.language_rounded,
          size: 16,
          color: scheme.onPrimary,
        ),
      ),
    );
    final caption = AnimatedSwitcher(
      duration: duration,
      switchInCurve: const Interval(0.5, 1),
      switchOutCurve: const Interval(0.5, 1),
      child: Align(
        key: ValueKey(displayUtc8),
        alignment: displayUtc8 ? Alignment.centerLeft : Alignment.centerRight,
        child: SizedBox(
          width: labelWidth,
          child: FittedBox(fit: BoxFit.scaleDown, child: Text(label)),
        ),
      ),
    );

    return Padding(
      padding: const EdgeInsets.only(right: 4),
      child: Tooltip(
        message: displayUtc8
            ? l10n.ccfddlTimezoneUtc8
            : l10n.ccfddlTimezoneOriginal,
        child: FilledButton.tonal(
          onPressed: onToggle,
          style: FilledButton.styleFrom(
            backgroundColor: displayUtc8
                ? scheme.primaryContainer
                : scheme.surfaceContainerHighest,
            foregroundColor: displayUtc8
                ? scheme.onPrimaryContainer
                : scheme.onSurfaceVariant,
            textStyle: theme.textTheme.labelMedium?.copyWith(
              fontWeight: FontWeight.w700,
            ),
            minimumSize: Size.zero,
            padding: const EdgeInsets.all(4),
            visualDensity: VisualDensity.standard,
            tapTargetSize: MaterialTapTargetSize.padded,
            animationDuration: duration,
          ),
          child: SizedBox(
            width: labelWidth + thumbSize,
            height: thumbSize,
            child: Stack(children: [caption, thumb]),
          ),
        ),
      ),
    );
  }
}

class CcfddlRankBadge extends StatelessWidget {
  const CcfddlRankBadge({super.key, required this.label, required this.color});

  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(AppShapes.xs),
        border: Border.all(color: color.withValues(alpha: 0.35), width: 0.8),
      ),
      child: Text(
        label,
        style: Theme.of(context).textTheme.labelSmall
            ?.copyWith(color: color, fontWeight: FontWeight.w700),
      ),
    );
  }
}

class CcfddlRankBadgesRow extends StatelessWidget {
  const CcfddlRankBadgesRow({
    super.key,
    required this.conference,
    this.showCategory = true,
  });

  final CcfddlConference conference;
  final bool showCategory;

  Color _ccfColor(String rank, ColorScheme scheme) {
    switch (rank.toUpperCase()) {
      case 'A':
        return scheme.error;
      case 'B':
        return scheme.primary;
      case 'C':
        return scheme.tertiary;
      default:
        return scheme.outline;
    }
  }

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final CcfddlRank rank = conference.rank;
    final CcfddlCategory? category = conference.category;

    return Wrap(
      spacing: 6,
      runSpacing: 4,
      children: <Widget>[
        CcfddlRankBadge(
          label: 'CCF ${rank.ccf}',
          color: _ccfColor(rank.ccf, scheme),
        ),
        if (rank.core != null && rank.core!.isNotEmpty)
          CcfddlRankBadge(label: 'CORE ${rank.core}', color: scheme.secondary),
        if (rank.thcpl != null && rank.thcpl!.isNotEmpty)
          CcfddlRankBadge(
            label: 'TH-CPL ${rank.thcpl}',
            color: scheme.tertiary,
          ),
        if (showCategory && category != null)
          CcfddlRankBadge(
            label:
                '${category.code} · ${ccfddlCategoryName(category, context)}',
            color: scheme.onSurfaceVariant,
          ),
      ],
    );
  }
}

class CcfddlCountdownBadge extends StatelessWidget {
  const CcfddlCountdownBadge({
    super.key,
    required this.nowUtcListenable,
    required this.milestone,
    required this.isTbd,
  });

  final ValueListenable<DateTime> nowUtcListenable;
  final CcfddlMilestone? milestone;
  final bool isTbd;

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context)!;
    final ColorScheme scheme = Theme.of(context).colorScheme;

    if (isTbd || (milestone?.isTbd ?? false)) {
      return _buildPill(
        context: context,
        text: l10n.ccfddlTbd,
        color: scheme.outline,
      );
    }

    if (milestone?.isUnresolved ?? false) {
      return const SizedBox.shrink();
    }

    final DateTime? utc = milestone?.utcTime;
    if (utc == null) {
      return _buildPill(
        context: context,
        text: l10n.ccfddlExpired,
        color: scheme.outline,
      );
    }

    return ValueListenableBuilder<DateTime>(
      valueListenable: nowUtcListenable,
      builder: (BuildContext context, DateTime nowUtc, Widget? child) {
        final Duration diff = utc.difference(nowUtc);
        if (diff <= Duration.zero) {
          return _buildPill(
            context: context,
            text: l10n.ccfddlExpired,
            color: scheme.outline,
          );
        }

        final int days = diff.inDays;
        final int hours = diff.inHours % 24;
        final int minutes = diff.inMinutes % 60;
        final int seconds = diff.inSeconds % 60;
        final String hms =
            '${hours.toString().padLeft(2, '0')}:'
            '${minutes.toString().padLeft(2, '0')}:'
            '${seconds.toString().padLeft(2, '0')}';
        final String text = days > 0
            ? l10n.ccfddlCountdownDays(days, hms)
            : hms;

        final Color color;
        if (days <= 7) {
          color = scheme.error;
        } else if (days <= 30) {
          color = scheme.tertiary;
        } else {
          color = scheme.primary;
        }

        return _buildPill(context: context, text: text, color: color);
      },
    );
  }

  Widget _buildPill({
    required BuildContext context,
    required String text,
    required Color color,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(AppShapes.small),
      ),
      child: Text(
        text,
        style: Theme.of(context).textTheme.labelMedium?.copyWith(
          color: color,
          fontWeight: FontWeight.w700,
          fontFeatures: const <FontFeature>[FontFeature.tabularFigures()],
        ),
      ),
    );
  }
}

class CcfddlConferenceCard extends StatelessWidget {
  const CcfddlConferenceCard({
    super.key,
    required this.conference,
    required this.edition,
    required this.milestone,
    required this.isTbd,
    required this.isFavorite,
    required this.displayUtc8,
    required this.nowUtcListenable,
    required this.onTap,
    required this.onToggleFavorite,
  });

  final CcfddlConference conference;
  final CcfddlEdition? edition;
  final CcfddlMilestone? milestone;
  final bool isTbd;
  final bool isFavorite;
  final bool displayUtc8;
  final ValueListenable<DateTime> nowUtcListenable;
  final VoidCallback onTap;
  final VoidCallback onToggleFavorite;

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context)!;
    final ThemeData theme = Theme.of(context);
    final ColorScheme scheme = theme.colorScheme;
    final CcfddlAcceptanceRecord? acceptance = conference.latestAcceptance;
    final double? ratePercent = acceptance?.ratePercent;
    final place = edition?.place ?? '';
    final date = edition?.date ?? '';
    final hasPlace = place.isNotEmpty && place.toUpperCase() != 'TBD';
    final venue = [
      if (hasPlace) place,
      if (date.isNotEmpty && date.toUpperCase() != 'TBD') date,
    ].join(' · ');

    return StyledCard(
      margin: const EdgeInsets.only(bottom: AppShapes.medium),
      padding: const EdgeInsets.all(14),
      onTap: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Row(
                      children: <Widget>[
                        Flexible(
                          child: Text(
                            conference.title,
                            style: theme.textTheme.titleMedium?.copyWith(
                              fontWeight: FontWeight.w700,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        if (edition != null) ...<Widget>[
                          const SizedBox(width: 6),
                          Text(
                            '${edition!.year}',
                            style: theme.textTheme.labelMedium?.copyWith(
                              color: scheme.primary,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ],
                      ],
                    ),
                    if (conference.description.isNotEmpty) ...[
                      const SizedBox(height: 4),
                      Text(
                        conference.description,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: scheme.onSurfaceVariant,
                        ),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ],
                ),
              ),
              IconButton(
                visualDensity: VisualDensity.compact,
                tooltip: isFavorite
                    ? l10n.ccfddlUnfavorite
                    : l10n.ccfddlFavorite,
                icon: Icon(
                  isFavorite ? Icons.star_rounded : Icons.star_outline_rounded,
                  color: isFavorite ? Colors.amber : scheme.outline,
                ),
                onPressed: onToggleFavorite,
              ),
            ],
          ),
          const SizedBox(height: 8),
          CcfddlRankBadgesRow(conference: conference),
          if (venue.isNotEmpty) ...<Widget>[
            const SizedBox(height: 10),
            Row(
              children: <Widget>[
                Icon(
                  hasPlace
                      ? Icons.place_outlined
                      : Icons.calendar_today_outlined,
                  size: 14,
                  color: scheme.onSurfaceVariant,
                ),
                const SizedBox(width: 4),
                Expanded(
                  child: Text(
                    venue,
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: scheme.onSurfaceVariant,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ),
          ],
          const SizedBox(height: 10),
          OverflowBar(
            alignment: MainAxisAlignment.spaceBetween,
            spacing: 8,
            overflowSpacing: 6,
            children: <Widget>[
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    milestone != null
                        ? ccfddlMilestoneLabel(milestone!.kind, l10n)
                        : l10n.ccfddlMilestoneSubmission,
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                  if (milestone != null) ...[
                    const SizedBox(height: 2),
                    Text(
                      formatCcfddlMilestoneTime(milestone!, displayUtc8, l10n),
                      style: theme.textTheme.bodySmall?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ],
              ),
              CcfddlCountdownBadge(
                nowUtcListenable: nowUtcListenable,
                milestone: milestone,
                isTbd: isTbd,
              ),
            ],
          ),
          if (ratePercent != null) ...<Widget>[
            const SizedBox(height: 8),
            Text(
              '${l10n.ccfddlAcceptanceRate} (${acceptance!.year}): '
              '${ratePercent.toStringAsFixed(1)}%',
              style: theme.textTheme.labelSmall?.copyWith(
                color: scheme.secondary,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ],
      ),
    );
  }
}
