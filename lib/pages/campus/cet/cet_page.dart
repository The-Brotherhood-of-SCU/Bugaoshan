import 'dart:async';

import 'package:bugaoshan/injection/injector.dart';
import 'package:bugaoshan/l10n/app_localizations.dart';
import 'package:bugaoshan/models/cet_exam.dart';
import 'package:bugaoshan/models/reminder_plan.dart';
import 'package:bugaoshan/providers/app_config_provider.dart';
import 'package:bugaoshan/services/reminder/reminder_service.dart';
import 'package:bugaoshan/services/reminder/reminder_transport.dart';
import 'package:bugaoshan/utils/app_log.dart';
import 'package:bugaoshan/utils/open_link.dart';
import 'package:bugaoshan/utils/system_insets.dart';
import 'package:bugaoshan/widgets/adaptive/adaptive_glass_controls.dart';
import 'package:bugaoshan/widgets/common/section_title.dart';
import 'package:bugaoshan/widgets/common/styled_card.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:url_launcher/url_launcher.dart';

class CetPage extends StatefulWidget {
  const CetPage({super.key});

  @override
  State<CetPage> createState() => _CetPageState();
}

class _CetPageState extends State<CetPage> {
  static const String _tag = 'CetPage';
  final _exam = getIt<AppConfigProvider>().cetExam;
  final _service = getIt<ReminderService>();
  late final AppLifecycleListener _lifecycle;
  ReminderPermissionStatus? _permission;
  bool _requesting = false;

  @override
  void initState() {
    super.initState();
    _lifecycle = AppLifecycleListener(onResume: _refreshPermission);
    unawaited(_refreshPermission());
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    super.dispose();
  }

  Future<void> _refreshPermission() async {
    final status = await _service.permissionStatus();
    if (!mounted) return;
    final restored =
        status.isGranted &&
        !_requesting &&
        (_permission?.isGranted == false || _service.needsPermission.value);
    setState(() => _permission = status);
    if (restored) await _service.onPermissionGranted();
  }

  Future<void> _save(CetExam? exam) async {
    _exam.value = exam;
    await _service.reschedule(force: true);
  }

  Future<void> _pickDate(CetLevel level) async {
    final today = DateUtils.dateOnly(
      DateTime.now().toUtc().add(CetExam.beijingOffset),
    );
    final lastDay = DateTime(today.year + 1, 12, 31);
    final previous = _exam.value?.date;
    final date = await showDatePicker(
      context: context,
      firstDate: today,
      lastDate: lastDay,
      currentDate: today,
      initialDate:
          previous != null &&
              !previous.isBefore(today) &&
              !previous.isAfter(lastDay)
          ? previous
          : null,
      helpText: AppLocalizations.of(context)!.cetPickDate,
    );
    if (date == null || !mounted) return;
    if (_exam.value?.level == level && DateUtils.isSameDay(previous, date)) {
      return;
    }
    // 新场次默认不提醒，替换场次时先撤销旧提醒。
    await _save(CetExam(level: level, date: date));
  }

  Future<void> _toggle(CetExam exam, bool enabled) async {
    if (enabled && _permission?.isGranted != true) {
      setState(() => _requesting = true);
      try {
        if (!await _service.requestPermission()) return;
      } catch (error, stack) {
        AppLog.e(_tag, '请求通知权限失败', error: error, stackTrace: stack);
        if (mounted) {
          _message(AppLocalizations.of(context)!.reminderPermissionFailed);
        }
        return;
      } finally {
        await _refreshPermission();
        if (mounted) setState(() => _requesting = false);
      }
    }
    if (mounted && _exam.value == exam) {
      await _save(exam.copyWith(notify: enabled));
    }
  }

  void _message(String text) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  }

  Future<void> _open(String url) async {
    try {
      if (await openUri(Uri.parse(url), mode: LaunchMode.externalApplication)) {
        return;
      }
    } catch (_) {
      // openUri 已记录启动失败原因。
    }
    if (mounted) {
      _message('${AppLocalizations.of(context)!.operationFailed} · $url');
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return Scaffold(
      appBar: AppBar(title: Text(l10n.cetTitle)),
      body: ListView(
        padding: withSystemBottomInset(context, const EdgeInsets.all(16)),
        children: [
          SectionTitle(title: l10n.cetSchedule),
          StyledCard(
            child: ListenableBuilder(
              listenable: Listenable.merge([
                _exam,
                _service.lastPlan,
                _service.lastError,
                _service.needsPermission,
              ]),
              builder: (context, _) => _schedule(l10n, _exam.value),
            ),
          ),
          TextButton.icon(
            onPressed: () => _open('https://cet.neea.edu.cn/'),
            icon: const Icon(Icons.open_in_new),
            label: Text(l10n.cetAnnouncements),
          ),
          FilledButton.icon(
            onPressed: () => _open('https://cet-bm.neea.edu.cn/'),
            icon: const Icon(Icons.open_in_browser),
            label: Text(l10n.cetRegister),
          ),
          const SizedBox(height: 20),
          SectionTitle(title: l10n.cetGuideTitle),
          StyledCard(
            padding: const EdgeInsets.all(16),
            child: Text(l10n.cetGuide),
          ),
          const SizedBox(height: 16),
          SectionTitle(title: l10n.tips),
          StyledCard(
            padding: const EdgeInsets.all(16),
            child: Text(l10n.cetTips),
          ),
        ],
      ),
    );
  }

  Widget _schedule(AppLocalizations l10n, CetExam? exam) {
    final now = DateTime.now();
    final late = exam != null && !exam.canRemindAt(now);
    final unsupported = _permission == ReminderPermissionStatus.unsupported;
    final enabled = exam?.notify ?? false;
    final denied =
        _permission == ReminderPermissionStatus.denied ||
        (enabled &&
            _service.needsPermission.value &&
            _permission?.isGranted == true);
    final canEnable = !late && _permission != null && !unsupported && !denied;
    final format = DateFormat('yyyy-MM-dd HH:mm');
    final times =
        _service.lastPlan.value?.reminders
            .where(
              (item) =>
                  item.kind == ReminderKind.cetExam && item.fireAt.isAfter(now),
            )
            .map(
              (item) =>
                  format.format(item.fireAt.toUtc().add(CetExam.beijingOffset)),
            )
            .join(' · ') ??
        '';
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.all(16),
          child: Text(l10n.cetScheduleHint),
        ),
        for (final level in CetLevel.values)
          ListTile(
            title: Text('${level.label} · ${level.timeRange}'),
            subtitle: Text(
              exam?.level == level ? exam!.dateLabel : l10n.cetPickDate,
            ),
            selected: exam?.level == level,
            trailing: const Icon(Icons.edit_calendar_outlined),
            onTap: () => _pickDate(level),
          ),
        const Divider(height: 1),
        AdaptiveGlassSwitchListTile(
          title: Text(l10n.cetRemind),
          subtitle: Text(
            unsupported
                ? l10n.reminderPermissionUnsupportedHint
                : late
                ? l10n.cetTooLate
                : l10n.cetRemindHint,
          ),
          value: enabled,
          onChanged: exam == null || _requesting || (!enabled && !canEnable)
              ? null
              : (value) => _toggle(exam, value),
        ),
        if (denied && !unsupported)
          TextButton(
            onPressed: () async {
              if (!await _service.openNotificationSettings() && mounted) {
                _message(l10n.reminderPermissionOpenFailed);
              }
            },
            child: Text(
              '${l10n.reminderPermissionTitle} · ${l10n.reminderPermissionOpenSettings}',
            ),
          )
        else if (_service.lastError.value != null)
          TextButton(
            onPressed: () => _service.reschedule(force: true),
            child: Text('${l10n.reminderHostProbeFailed} · ${l10n.retry}'),
          )
        else if (enabled && !late && _permission?.isGranted == true)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Text(
              times.isEmpty
                  ? l10n.cetNotScheduled
                  : '${l10n.cetPending}\n$times',
            ),
          ),
        if (exam != null)
          TextButton(onPressed: () => _save(null), child: Text(l10n.cetClear)),
      ],
    );
  }
}
