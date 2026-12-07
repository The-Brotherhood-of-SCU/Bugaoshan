import 'package:bugaoshan/l10n/app_localizations.dart';
import 'package:bugaoshan/scu_backend/zhjw/models/classroom_model.dart';
import 'package:bugaoshan/services/classroom/classroom_search_models.dart';
import 'package:bugaoshan/services/classroom/classroom_warmup_controller.dart';
import 'package:bugaoshan/services/classroom/classroom_warmup_planner.dart';
import 'package:bugaoshan/widgets/common/retryable_error_widget.dart';
import 'package:bugaoshan/widgets/common/styled_card.dart';
import 'package:flutter/material.dart';

/// 节次状态图标（教室列表与搜索结果共用，保证视觉一致）。
IconData classroomPeriodIcon(ClassroomPeriodStatus status) => switch (status) {
  ClassroomPeriodStatus.free => Icons.check_circle_outline,
  ClassroomPeriodStatus.inClass => Icons.school,
  ClassroomPeriodStatus.exam => Icons.assignment,
  ClassroomPeriodStatus.experiment => Icons.science,
  ClassroomPeriodStatus.borrowed => Icons.lock_outline,
};

/// 节次状态颜色。
Color classroomPeriodColor(ClassroomPeriodStatus status) => switch (status) {
  ClassroomPeriodStatus.free => Colors.green,
  ClassroomPeriodStatus.inClass => Colors.red,
  ClassroomPeriodStatus.exam => Colors.orange,
  ClassroomPeriodStatus.experiment => Colors.purple,
  ClassroomPeriodStatus.borrowed => Colors.amber,
};

/// 节次状态文案。
String classroomPeriodStatusText(
  ClassroomPeriodStatus status,
  AppLocalizations l10n,
) => switch (status) {
  ClassroomPeriodStatus.free => l10n.free,
  ClassroomPeriodStatus.inClass => l10n.inClass,
  ClassroomPeriodStatus.exam => l10n.classroomPeriodExam,
  ClassroomPeriodStatus.experiment => l10n.classroomPeriodExperiment,
  ClassroomPeriodStatus.borrowed => l10n.borrowed,
};

/// 教室搜索的分组结果展示（无状态）。
///
/// 只吃 [ClassroomSearchState] 快照并回调 retry / refresh / 点房间，不持有
/// 任何业务状态；页面状态机仍留在 `classroom_page.dart`。
class ClassroomSearchResults extends StatelessWidget {
  const ClassroomSearchResults({
    super.key,
    required this.state,
    required this.isTooShort,
    required this.onRetryGroup,
    required this.onRefresh,
    required this.onRoomTap,
    required this.onCandidateTap,
  });

  final ClassroomSearchState state;

  /// 页面本地判断的有效字符不足（先于 400ms 防抖给出即时提示）。
  final bool isTooShort;
  final ValueChanged<String> onRetryGroup;
  final VoidCallback onRefresh;
  final void Function(ClassroomSearchGroup group, ClassroomInfo room) onRoomTap;
  final ValueChanged<String> onCandidateTap;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    if (isTooShort || state.status == ClassroomSearchStatus.tooShort) {
      return _Message(text: l10n.classroomSearchTooShort);
    }
    switch (state.status) {
      case ClassroomSearchStatus.tooShort:
        return _Message(text: l10n.classroomSearchTooShort);
      case ClassroomSearchStatus.unsupportedBuilding:
        return _buildUnsupported(context, l10n);
      case ClassroomSearchStatus.failure:
        return RetryableErrorWidget(
          errorType: state.error ?? LoadErrorType.loadFailed,
          onRetry: onRefresh,
        );
      case ClassroomSearchStatus.idle:
        return const SizedBox.shrink();
      case ClassroomSearchStatus.empty:
        return _Message(text: l10n.classroomSearchEmpty);
      case ClassroomSearchStatus.loading:
        if (state.groups.isEmpty) {
          return const Center(child: CircularProgressIndicator());
        }
        return _buildGroups(context, l10n);
      case ClassroomSearchStatus.ready:
      case ClassroomSearchStatus.partialFailure:
        if (state.groups.isEmpty) {
          return _Message(text: l10n.classroomSearchEmpty);
        }
        return _buildGroups(context, l10n);
    }
  }

  Widget _buildUnsupported(BuildContext context, AppLocalizations l10n) {
    final theme = Theme.of(context);
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(24, 24, 24, 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            l10n.classroomSearchUnsupportedBuilding,
            style: theme.textTheme.titleSmall,
          ),
          if (state.candidates.isNotEmpty) ...[
            const SizedBox(height: 12),
            Text(
              l10n.classroomSearchCandidates,
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final building in state.candidates)
                  ActionChip(
                    label: Text(building.teachingBuildingName),
                    onPressed: () =>
                        onCandidateTap(building.teachingBuildingName),
                  ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildGroups(BuildContext context, AppLocalizations l10n) {
    return Column(
      children: [
        if (state.status == ClassroomSearchStatus.loading &&
            state.pendingGroups > 0 &&
            state.groups.isNotEmpty)
          _SearchingBar(
            value:
                (state.groups.length - state.pendingGroups) /
                state.groups.length,
          ),
        if (state.isRefreshing)
          _RefreshingBanner(text: l10n.classroomSearchRefreshing),
        Expanded(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
            children: [
              for (final group in state.groups)
                _buildGroup(context, l10n, group),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildGroup(
    BuildContext context,
    AppLocalizations l10n,
    ClassroomSearchGroup group,
  ) {
    final theme = Theme.of(context);
    final name = group.building.teachingBuildingName;

    if (group.status == ClassroomSearchGroupStatus.loading) {
      return StyledCard(
        margin: const EdgeInsets.only(bottom: 8),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
          child: Row(
            children: [
              Expanded(child: Text(name, style: theme.textTheme.titleSmall)),
              const SizedBox(width: 12),
              const SizedBox(
                width: 16,
                height: 16,
                child: CircularProgressIndicator(strokeWidth: 2),
              ),
            ],
          ),
        ),
      );
    }

    if (group.status == ClassroomSearchGroupStatus.error) {
      return StyledCard(
        margin: const EdgeInsets.only(bottom: 8),
        onTap: () => onRetryGroup(group.building.teachingBuildingNumber),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(name, style: theme.textTheme.titleSmall),
                    const SizedBox(height: 2),
                    Text(
                      l10n.classroomSearchGroupFailed,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.colorScheme.error,
                      ),
                    ),
                  ],
                ),
              ),
              const Icon(Icons.refresh, size: 20),
            ],
          ),
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(4, 8, 4, 6),
          child: Row(
            children: [
              Expanded(child: Text(name, style: theme.textTheme.titleSmall)),
              if (group.isStale) _StaleTag(text: l10n.classroomSearchCached),
              const SizedBox(width: 8),
              Text(
                l10n.roomCount(group.rooms.length),
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ),
        if (group.rooms.isEmpty)
          Padding(
            padding: const EdgeInsets.fromLTRB(4, 4, 4, 12),
            child: Text(
              l10n.classroomSearchEmpty,
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ),
        for (final room in group.rooms)
          _buildRoomCard(context, l10n, group, room),
        const SizedBox(height: 4),
      ],
    );
  }

  Widget _buildRoomCard(
    BuildContext context,
    AppLocalizations l10n,
    ClassroomSearchGroup group,
    ClassroomInfo room,
  ) {
    final theme = Theme.of(context);
    final statusMap =
        group.result?.periodStatusMap(room.classroomNumber) ??
        const <int, ClassroomPeriodStatus>{};
    return StyledCard(
      margin: const EdgeInsets.only(bottom: 6),
      onTap: () => onRoomTap(group, room),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        room.classroomName,
                        style: theme.textTheme.titleMedium,
                      ),
                      const SizedBox(height: 2),
                      Text(
                        '${room.placeNum} ${l10n.seats}',
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
                const Icon(Icons.chevron_right, color: Colors.grey, size: 20),
              ],
            ),
            const SizedBox(height: 8),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: List.generate(12, (i) {
                  final period = i + 1;
                  final status =
                      statusMap[period] ?? ClassroomPeriodStatus.free;
                  return Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 1.5),
                    child: Tooltip(
                      message:
                          '$period - ${classroomPeriodStatusText(status, l10n)}',
                      child: Icon(
                        classroomPeriodIcon(status),
                        color: classroomPeriodColor(status),
                        size: 18,
                      ),
                    ),
                  );
                }),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// 缓存过期组的轻量标记。
class _StaleTag extends StatelessWidget {
  const _StaleTag({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
      decoration: BoxDecoration(
        color: theme.colorScheme.secondaryContainer,
        borderRadius: BorderRadius.circular(4),
      ),
      child: Text(
        text,
        style: theme.textTheme.labelSmall?.copyWith(
          color: theme.colorScheme.onSecondaryContainer,
        ),
      ),
    );
  }
}

/// 搜索中的顶部细进度条（已完成分组比例，静态值避免测试里无限动画）。
class _SearchingBar extends StatelessWidget {
  const _SearchingBar({required this.value});

  final double value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 4),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(2),
        child: LinearProgressIndicator(
          value: value.clamp(0.0, 1.0),
          minHeight: 2,
        ),
      ),
    );
  }
}

/// 缓存刷新中的顶部细提示（不遮挡内容）。
class _RefreshingBanner extends StatelessWidget {
  const _RefreshingBanner({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 4),
      child: Row(
        children: [
          const SizedBox(
            width: 12,
            height: 12,
            child: CircularProgressIndicator(strokeWidth: 1.5),
          ),
          const SizedBox(width: 8),
          Text(
            text,
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }
}

/// 居中提示文案（至少 2 字符 / 未找到匹配教室）。
class _Message extends StatelessWidget {
  const _Message({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Text(
          text,
          textAlign: TextAlign.center,
          style: theme.textTheme.bodyLarge?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
      ),
    );
  }
}

/// 教室缓存预热进度条：轻量、不阻塞、不可交互遮挡。
class ClassroomWarmupBanner extends StatelessWidget {
  const ClassroomWarmupBanner({super.key, required this.progress});

  final ClassroomWarmupProgress progress;

  @override
  Widget build(BuildContext context) {
    final visible = switch (progress.status) {
      ClassroomWarmupStatus.planning ||
      ClassroomWarmupStatus.running ||
      ClassroomWarmupStatus.paused => progress.total > 0,
      _ => false,
    };
    if (!visible) return const SizedBox.shrink();

    final theme = Theme.of(context);
    final total = progress.total;
    final done = progress.completed;
    final label = AppLocalizations.of(context)!;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                Icons.cloud_sync_outlined,
                size: 16,
                color: theme.colorScheme.onSurfaceVariant,
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  label.classroomWarmupProgress(done, total),
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              ),
              if (progress.phase != null)
                Text(
                  _phaseLabel(label, progress.phase),
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
            ],
          ),
          const SizedBox(height: 6),
          ClipRRect(
            borderRadius: BorderRadius.circular(2),
            child: LinearProgressIndicator(
              value: total <= 0 ? null : (done / total).clamp(0.0, 1.0),
              minHeight: 3,
            ),
          ),
        ],
      ),
    );
  }

  static String _phaseLabel(
    AppLocalizations l10n,
    ClassroomWarmupPhase? phase,
  ) => switch (phase) {
    ClassroomWarmupPhase.courseBuildings =>
      l10n.classroomWarmupPhaseCourseBuildings,
    ClassroomWarmupPhase.courseCampuses =>
      l10n.classroomWarmupPhaseCourseCampuses,
    ClassroomWarmupPhase.remaining => l10n.classroomWarmupPhaseRemaining,
    null => '',
  };
}
