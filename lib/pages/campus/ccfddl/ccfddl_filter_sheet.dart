import 'package:bugaoshan/l10n/app_localizations.dart';
import 'package:bugaoshan/third_party/ccfddl/ccfddl.dart';
import 'package:bugaoshan/pages/campus/ccfddl/ccfddl_widgets.dart';
import 'package:bugaoshan/providers/ccfddl_provider.dart';
import 'package:bugaoshan/theme_shape.dart';
import 'package:flutter/material.dart';

/// 弹出 CCFDDL 多维筛选面板（对齐 `showCcylActivityFilterSheet` 交互与形状令牌）。
Future<CcfddlFilter?> showCcfddlFilterSheet(
  BuildContext context, {
  required CcfddlFilter initialFilter,
}) {
  return showModalBottomSheet<CcfddlFilter>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(
        top: Radius.circular(AppShapes.extraLarge),
      ),
    ),
    builder: (BuildContext _) {
      return CcfddlFilterSheet(initialFilter: initialFilter);
    },
  );
}

class CcfddlFilterSheet extends StatefulWidget {
  const CcfddlFilterSheet({super.key, required this.initialFilter});

  final CcfddlFilter initialFilter;

  @override
  State<CcfddlFilterSheet> createState() => _CcfddlFilterSheetState();
}

class _CcfddlFilterSheetState extends State<CcfddlFilterSheet> {
  // 弹窗内只改副本，点「应用」后才写回。
  late final _ccf = {...widget.initialFilter.ccfRanks};
  late final _core = {...widget.initialFilter.coreRanks};
  late final _thcpl = {...widget.initialFilter.thcplRanks};
  late final _categories = {...widget.initialFilter.categories};
  late bool _includeTbd = widget.initialFilter.includeTbdInUpcoming;

  void _reset() => setState(() {
    _ccf.clear();
    _core.clear();
    _thcpl.clear();
    _categories.clear();
    _includeTbd = false;
  });

  void _apply() => Navigator.of(context).pop(
    CcfddlFilter(
      ccfRanks: _ccf,
      coreRanks: _core,
      thcplRanks: _thcpl,
      categories: _categories,
      includeTbdInUpcoming: _includeTbd,
    ),
  );

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context)!;
    final ThemeData theme = Theme.of(context);
    final ColorScheme scheme = theme.colorScheme;

    return DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.78,
      minChildSize: 0.5,
      maxChildSize: 0.92,
      builder: (BuildContext context, ScrollController scrollController) {
        return Column(
          children: <Widget>[
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 4, 12, 8),
              child: Row(
                children: <Widget>[
                  Expanded(
                    child: Text(
                      l10n.ccfddlFilterTitle,
                      style: theme.textTheme.titleLarge?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  TextButton(
                    onPressed: _reset,
                    child: Text(l10n.ccfddlFilterReset),
                  ),
                  IconButton(
                    tooltip: l10n.close,
                    icon: const Icon(Icons.close_rounded),
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                ],
              ),
            ),
            const Divider(height: 1),
            Expanded(
              child: ListView(
                controller: scrollController,
                padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
                children: <Widget>[
                  _chipGroup(l10n.ccfddlFilterCcfRank, _ccf, {
                    for (final rank in ['A', 'B', 'C', 'N']) rank: 'CCF $rank',
                  }),
                  _chipGroup(l10n.ccfddlFilterCategory, _categories, {
                    for (final cat in CcfddlCategory.values)
                      cat.code:
                          '${cat.code} · ${ccfddlCategoryName(cat, context)}',
                  }),
                  _chipGroup(l10n.ccfddlFilterCoreRank, _core, {
                    for (final rank in ['A*', 'A', 'B', 'C', 'N'])
                      rank: 'CORE $rank',
                  }),
                  _chipGroup(l10n.ccfddlFilterThcplRank, _thcpl, {
                    for (final rank in ['A', 'B', 'N']) rank: 'TH-CPL $rank',
                  }),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text(l10n.ccfddlIncludeTbd),
                    value: _includeTbd,
                    onChanged: (value) => setState(() => _includeTbd = value),
                  ),
                ],
              ),
            ),
            Container(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 16),
              decoration: BoxDecoration(
                color: scheme.surface,
                border: Border(
                  top: BorderSide(
                    color: scheme.outlineVariant.withValues(alpha: 0.4),
                  ),
                ),
              ),
              child: Row(
                children: <Widget>[
                  Expanded(
                    child: OutlinedButton(
                      onPressed: () => Navigator.of(context).pop(),
                      child: Text(l10n.cancel),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    flex: 2,
                    child: FilledButton(
                      onPressed: _apply,
                      child: Text(l10n.ccfddlFilterApply),
                    ),
                  ),
                ],
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _chipGroup(
    String title,
    Set<String> selected,
    Map<String, String> labels,
  ) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: Theme.of(context).textTheme.titleSmall
                ?.copyWith(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final option in labels.entries)
                FilterChip(
                  label: Text(option.value),
                  selected: selected.contains(option.key),
                  onSelected: (enabled) => setState(() {
                    if (enabled) {
                      selected.add(option.key);
                    } else {
                      selected.remove(option.key);
                    }
                  }),
                ),
            ],
          ),
        ],
      ),
    );
  }
}
