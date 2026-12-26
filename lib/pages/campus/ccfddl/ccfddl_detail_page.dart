import 'dart:async';

import 'package:bugaoshan/injection/injector.dart';
import 'package:bugaoshan/l10n/app_localizations.dart';
import 'package:bugaoshan/third_party/ccfddl/ccfddl.dart';
import 'package:bugaoshan/pages/campus/ccfddl/ccfddl_widgets.dart';
import 'package:bugaoshan/providers/ccfddl_provider.dart';
import 'package:bugaoshan/theme_shape.dart';
import 'package:bugaoshan/utils/calendar_export_utils.dart';
import 'package:bugaoshan/utils/open_link.dart';
import 'package:bugaoshan/widgets/common/icon_info_row.dart';
import 'package:bugaoshan/widgets/common/styled_card.dart';
import 'package:bugaoshan/widgets/navigation/home_dock_insets.dart';
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

class CcfddlDetailPage extends StatefulWidget {
  const CcfddlDetailPage({
    super.key,
    required this.conferenceKey,
    this.initialConference,
    this.initialYear,
  });

  final String conferenceKey;
  final CcfddlConference? initialConference;
  final int? initialYear;

  @override
  State<CcfddlDetailPage> createState() => _CcfddlDetailPageState();
}

class _CcfddlDetailPageState extends State<CcfddlDetailPage> {
  final CcfddlProvider _provider = getIt<CcfddlProvider>();
  late final ValueNotifier<DateTime> _nowUtcNotifier;
  late final AppLifecycleListener _lifecycleListener;
  Timer? _countdownTimer;
  int? _selectedYear;

  @override
  void initState() {
    super.initState();
    _selectedYear = widget.initialYear;
    _nowUtcNotifier = ValueNotifier<DateTime>(DateTime.now().toUtc());
    _startCountdownTimer();
    _lifecycleListener = AppLifecycleListener(
      onResume: _startCountdownTimer,
      onShow: _startCountdownTimer,
      onHide: _stopCountdownTimer,
      onPause: _stopCountdownTimer,
    );
    if (_provider.conferences.isEmpty) {
      unawaited(_provider.ensureLoaded());
    }
  }

  void _startCountdownTimer() {
    if (!mounted) return;
    _nowUtcNotifier.value = DateTime.now().toUtc();
    if (_countdownTimer?.isActive ?? false) return;
    _countdownTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) {
        _nowUtcNotifier.value = DateTime.now().toUtc();
      }
    });
  }

  void _stopCountdownTimer() {
    _countdownTimer?.cancel();
    _countdownTimer = null;
  }

  @override
  void dispose() {
    _stopCountdownTimer();
    _lifecycleListener.dispose();
    _nowUtcNotifier.dispose();
    super.dispose();
  }

  CcfddlConference? _resolveConference() {
    for (final CcfddlConference item in _provider.conferences) {
      if (item.conferenceKey == widget.conferenceKey) return item;
    }
    return widget.initialConference;
  }

  CcfddlEdition? _resolveEdition(CcfddlConference conference) {
    if (conference.editions.isEmpty) return null;
    if (_selectedYear != null) {
      for (final CcfddlEdition edition in conference.editions) {
        if (edition.year == _selectedYear) return edition;
      }
    }
    return conference.latestEdition ?? conference.editions.first;
  }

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
  ) async {
    final AppLocalizations l10n = AppLocalizations.of(context)!;
    final payload = _provider.service.buildCalendarPayload(
      items: <({CcfddlConference conference, CcfddlEdition edition})>[
        (conference: conference, edition: edition),
      ],
      nowUtc: DateTime.now().toUtc(),
      fileBaseName: '${conference.title}_${edition.year}',
    );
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

    final CalendarExportAction? action =
        await CalendarExportUtils.showActionSheet(
          context,
          l10n,
          title: l10n.ccfddlExportCalendarTitle,
        );
    if (action == null || !mounted) return;
    await CalendarExportUtils.handleExportAction(
      context: context,
      l10n: l10n,
      action: action,
      copyToClipboard: () async => false,
      copySuccessMessage: '',
      copyFailedMessage: '',
      buildCalendarPayload: () => payload,
      logTag: 'CcfddlDetailPage',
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
        final CcfddlConference? conference = _resolveConference();
        if (conference == null) {
          return Scaffold(
            appBar: AppBar(title: Text(l10n.ccfddlTitle)),
            body: Center(child: Text(l10n.noData)),
          );
        }

        final CcfddlEdition? edition = _resolveEdition(conference);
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
                _buildTimelineSection(edition, utc8, l10n, theme, scheme),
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
                      onSelected: (_) =>
                          setState(() => _selectedYear = item.year),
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
    final bool multipleRounds = edition.timeline.length > 1;
    return Column(
      children: milestones.map((CcfddlMilestone m) {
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
                nowUtcListenable: _nowUtcNotifier,
                milestone: m,
                isTbd: m.isTbd,
              ),
            ],
          ),
        );
      }).toList(),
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
