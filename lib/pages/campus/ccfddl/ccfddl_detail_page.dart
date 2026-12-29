import 'dart:async';

import 'package:bugaoshan/injection/injector.dart';
import 'package:bugaoshan/l10n/app_localizations.dart';
import 'package:bugaoshan/third_party/ccfddl/ccfddl.dart';
import 'package:bugaoshan/pages/campus/ccfddl/ccfddl_widgets.dart';
import 'package:bugaoshan/providers/ccfddl_provider.dart';
import 'package:bugaoshan/theme_shape.dart';
import 'package:bugaoshan/utils/open_link.dart';
import 'package:bugaoshan/widgets/common/icon_info_row.dart';
import 'package:bugaoshan/widgets/common/styled_card.dart';
import 'package:bugaoshan/widgets/navigation/home_dock_insets.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

class CcfddlDetailPage extends StatefulWidget {
  const CcfddlDetailPage({
    super.key,
    required this.nowUtcListenable,
    required this.initialConference,
    this.initialYear,
  });

  final ValueListenable<DateTime> nowUtcListenable;
  final CcfddlConference initialConference;
  final int? initialYear;

  @override
  State<CcfddlDetailPage> createState() => _CcfddlDetailPageState();
}

class _CcfddlDetailPageState extends State<CcfddlDetailPage> {
  final CcfddlProvider _provider = getIt<CcfddlProvider>();
  late int? _selectedYear = widget.initialYear;
  bool _showPastMilestones = false;

  Future<void> _openExternalUrl(String rawUrl) async {
    final AppLocalizations l10n = AppLocalizations.of(context)!;
    final Uri? uri = Uri.tryParse(rawUrl.trim());
    final bool validHttp =
        uri != null &&
        (uri.scheme == 'http' || uri.scheme == 'https') &&
        uri.host.isNotEmpty;
    if (validHttp) {
      try {
        if (await openUri(uri, mode: LaunchMode.externalApplication)) {
          return;
        }
      } catch (_) {
        // openUri 已记录失败原因。
      }
    }
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(l10n.ccfddlOpenLinkFailed),
          behavior: SnackBarBehavior.floating,
        ),
      );
  }

  Future<void> _exportEditionCalendar(
    CcfddlConference conference,
    CcfddlEdition edition,
  ) {
    final AppLocalizations l10n = AppLocalizations.of(context)!;
    final payload = _provider.service.buildCalendarPayload(
      items: [(conference: conference, edition: edition)],
      nowUtc: widget.nowUtcListenable.value,
      fileBaseName: '${conference.title}_${edition.year}',
      labels: ccfddlCalendarLabels(l10n),
    );
    return exportCcfddlCalendar(
      context,
      payload,
      l10n.ccfddlExportCalendarTitle,
    );
  }

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context)!;
    final ThemeData theme = Theme.of(context);
    final ColorScheme scheme = theme.colorScheme;

    return ListenableBuilder(
      listenable: _provider,
      builder: (BuildContext context, Widget? child) {
        final conference = _provider.conferences.firstWhere(
          (item) =>
              item.conferenceKey == widget.initialConference.conferenceKey,
          orElse: () => widget.initialConference,
        );
        final edition =
            conference.editions
                .where((e) => e.year == _selectedYear)
                .firstOrNull ??
            conference.latestEdition;
        final bool isFavorite = _provider.isFavorite(conference.conferenceKey);
        final bool utc8 = _provider.displayUtc8;

        return Scaffold(
          appBar: AppBar(
            title: Text(conference.title),
            actions: <Widget>[
              CcfddlTimezoneChip(
                displayUtc8: utc8,
                onToggle: () => unawaited(_provider.setDisplayUtc8(!utc8)),
              ),
              if (edition != null)
                IconButton(
                  tooltip: l10n.ccfddlExportCalendarTitle,
                  icon: const Icon(Icons.event_available_rounded),
                  onPressed: () =>
                      unawaited(_exportEditionCalendar(conference, edition)),
                ),
              IconButton(
                tooltip: isFavorite
                    ? l10n.ccfddlUnfavorite
                    : l10n.ccfddlFavorite,
                icon: Icon(
                  isFavorite ? Icons.star_rounded : Icons.star_outline_rounded,
                  color: isFavorite ? Colors.amber : null,
                ),
                onPressed: () => unawaited(
                  _provider.toggleFavorite(conference.conferenceKey),
                ),
              ),
            ],
          ),
          body: ListView(
            padding: EdgeInsets.fromLTRB(
              16,
              12,
              16,
              HomeDockInsets.bottomOf(context) + 24,
            ),
            children: <Widget>[
              _buildOverviewCard(conference, edition, l10n, theme),
              const SizedBox(height: 16),
              if (edition != null) ...<Widget>[
                _buildSectionHeader(l10n.ccfddlTimelineSection, theme),
                const SizedBox(height: 8),
                _buildTimelineSection(
                  edition,
                  utc8,
                  widget.nowUtcListenable.value,
                  l10n,
                  theme,
                  scheme,
                ),
                const SizedBox(height: 16),
              ],
              _buildSectionHeader(l10n.ccfddlAcceptanceSection, theme),
              const SizedBox(height: 8),
              _buildAcceptanceSection(conference, l10n, theme, scheme),
            ],
          ),
        );
      },
    );
  }

  Widget _buildOverviewCard(
    CcfddlConference conference,
    CcfddlEdition? edition,
    AppLocalizations l10n,
    ThemeData theme,
  ) {
    // conference.editions 已在模型构造时按年份降序冻结，无需每次 build 重新拷贝排序。
    final List<CcfddlEdition> editions = conference.editions;
    final String? venueUrl = edition != null
        ? (conference.venueUrlFor(edition) ?? conference.seriesUrl)
        : conference.seriesUrl;
    final String? dblpUrl = conference.dblpUrl;

    return StyledCard(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            conference.description,
            style: theme.textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 10),
          CcfddlRankBadgesRow(conference: conference),
          if (editions.length > 1) ...<Widget>[
            const SizedBox(height: 14),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: editions.map((CcfddlEdition item) {
                  return Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: ChoiceChip(
                      label: Text('${item.year}'),
                      selected: edition?.year == item.year,
                      onSelected: (_) => setState(() {
                        _selectedYear = item.year;
                        _showPastMilestones = false;
                      }),
                    ),
                  );
                }).toList(),
              ),
            ),
          ],
          if (edition != null) ...<Widget>[
            const SizedBox(height: 10),
            IconInfoRow(
              icon: Icons.calendar_today_rounded,
              label: l10n.ccfddlConferenceDate,
              value: edition.date,
            ),
            IconInfoRow(
              icon: Icons.place_outlined,
              label: l10n.ccfddlConferencePlace,
              value: '${edition.place} (${edition.timezone})',
            ),
          ],
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: <Widget>[
              if (edition != null && edition.link.isNotEmpty)
                ActionChip(
                  avatar: const Icon(Icons.public_rounded, size: 16),
                  label: Text(l10n.ccfddlOfficialWebsite),
                  onPressed: () => unawaited(_openExternalUrl(edition.link)),
                ),
              if (venueUrl != null && venueUrl.isNotEmpty)
                ActionChip(
                  avatar: const Icon(Icons.article_outlined, size: 16),
                  label: Text(l10n.ccfddlVenuePage),
                  onPressed: () => unawaited(_openExternalUrl(venueUrl)),
                ),
              if (dblpUrl != null && dblpUrl.isNotEmpty)
                ActionChip(
                  avatar: const Icon(Icons.menu_book_rounded, size: 16),
                  label: Text(l10n.ccfddlDblpPage),
                  onPressed: () => unawaited(_openExternalUrl(dblpUrl)),
                ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildSectionHeader(String title, ThemeData theme) => Text(
    title,
    style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700),
  );

  Widget _buildTimelineSection(
    CcfddlEdition edition,
    bool utc8,
    DateTime nowUtc,
    AppLocalizations l10n,
    ThemeData theme,
    ColorScheme scheme,
  ) {
    final List<CcfddlMilestone> milestones = edition.milestones;
    if (milestones.isEmpty) {
      return StyledCard(
        padding: const EdgeInsets.all(16),
        child: Text(l10n.noData, style: theme.textTheme.bodyMedium),
      );
    }
    final bool multipleRounds = edition.roundCount > 1;
    final active = <CcfddlMilestone>[];
    final past = <CcfddlMilestone>[];
    for (final m in milestones) {
      final utc = m.utcTime;
      if (utc != null && !utc.isAfter(nowUtc)) {
        past.add(m);
      } else {
        active.add(m);
      }
    }

    Widget buildMilestoneCard(CcfddlMilestone m) {
      return StyledCard(
        margin: const EdgeInsets.only(bottom: 10),
        padding: const EdgeInsets.all(14),
        child: Row(
          children: <Widget>[
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Row(
                    children: <Widget>[
                      Flexible(
                        child: Text(
                          ccfddlMilestoneLabel(m.kind, l10n),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.titleSmall?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      if (multipleRounds) ...<Widget>[
                        const SizedBox(width: 8),
                        CcfddlRankBadge(
                          label: l10n.ccfddlRoundLabel(m.round),
                          color: scheme.secondary,
                        ),
                      ],
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(
                    formatCcfddlMilestoneTime(m, utc8, l10n),
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                  if (m.comment != null && m.comment!.isNotEmpty) ...<Widget>[
                    const SizedBox(height: 4),
                    Text(
                      m.comment!,
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: scheme.tertiary,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(width: 8),
            CcfddlCountdownBadge(
              nowUtcListenable: widget.nowUtcListenable,
              milestone: m,
              isTbd: m.isTbd,
            ),
          ],
        ),
      );
    }

    if (past.isEmpty) {
      return Column(children: [for (final m in active) buildMilestoneCard(m)]);
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        for (final m in active) buildMilestoneCard(m),
        Center(
          child: TextButton.icon(
            onPressed: () =>
                setState(() => _showPastMilestones = !_showPastMilestones),
            icon: Icon(
              _showPastMilestones
                  ? Icons.expand_less_rounded
                  : Icons.history_rounded,
              size: 18,
            ),
            label: Text(
              _showPastMilestones
                  ? l10n.ccfddlHidePastDeadlines
                  : l10n.ccfddlShowPastDeadlines(past.length),
            ),
          ),
        ),
        if (_showPastMilestones)
          for (final m in past) buildMilestoneCard(m),
      ],
    );
  }

  Widget _buildAcceptanceSection(
    CcfddlConference conference,
    AppLocalizations l10n,
    ThemeData theme,
    ColorScheme scheme,
  ) {
    final List<CcfddlAcceptanceRecord> records = conference.acceptanceRates;
    if (records.isEmpty) {
      return StyledCard(
        padding: const EdgeInsets.all(16),
        child: Text(
          l10n.ccfddlNoAcceptanceData,
          style: theme.textTheme.bodyMedium?.copyWith(
            color: scheme.onSurfaceVariant,
          ),
        ),
      );
    }
    return StyledCard(
      padding: const EdgeInsets.all(16),
      child: Column(
        children: records.map((CcfddlAcceptanceRecord record) {
          final double? ratePercent = record.ratePercent;
          final double progress = ratePercent != null
              ? (ratePercent / 100.0).clamp(0.0, 1.0)
              : 0.0;
          return Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Row(
                  children: <Widget>[
                    Text(
                      '${record.year}',
                      style: theme.textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    if (record.label != null &&
                        record.label!.isNotEmpty) ...<Widget>[
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          record.label!,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.labelSmall?.copyWith(
                            color: scheme.onSurfaceVariant,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                    ] else
                      const Spacer(),
                    if (ratePercent != null)
                      Text(
                        '${ratePercent.toStringAsFixed(1)}%',
                        style: theme.textTheme.titleSmall?.copyWith(
                          color: scheme.primary,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 6),
                LinearProgressIndicator(
                  value: progress,
                  minHeight: 6,
                  borderRadius: BorderRadius.circular(AppShapes.xs),
                ),
                if (record.accepted != null &&
                    record.submitted != null) ...<Widget>[
                  const SizedBox(height: 4),
                  Text(
                    l10n.ccfddlAcceptanceDetail(
                      record.accepted!,
                      record.submitted!,
                    ),
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ],
            ),
          );
        }).toList(),
      ),
    );
  }
}
