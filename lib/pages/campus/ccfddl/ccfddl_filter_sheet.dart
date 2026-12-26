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
  static const List<String> _ccfOptions = <String>['A', 'B', 'C', 'N'];
  static const List<String> _coreOptions = <String>['A*', 'A', 'B', 'C', 'N'];
  static const List<String> _thcplOptions = <String>['A', 'B', 'N'];

  late CcfddlFilter _draft;

  @override
  void initState() {
    super.initState();
    _draft = widget.initialFilter;
  }

  Set<String> _toggleString(Set<String> current, String value) {
    final Set<String> next = Set<String>.from(current);
    if (!next.add(value)) {
      next.remove(value);
    }
    return next;
  }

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
                    onPressed: () {
                      setState(() {
                        _draft = CcfddlFilter.empty;
                      });
                    },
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
                  _buildSectionTitle(l10n.ccfddlFilterCcfRank, theme),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: _ccfOptions.map((String rank) {
                      final bool selected = _draft.ccfRanks.contains(rank);
                      return FilterChip(
                        label: Text('CCF $rank'),
                        selected: selected,
                        onSelected: (_) {
                          setState(() {
                            _draft = _draft.copyWith(
                              ccfRanks: _toggleString(_draft.ccfRanks, rank),
                            );
                          });
                        },
                      );
                    }).toList(),
                  ),
                  const SizedBox(height: 20),
                  _buildSectionTitle(l10n.ccfddlFilterCategory, theme),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: CcfddlCategory.values.map((CcfddlCategory cat) {
                      final bool selected = _draft.categories.contains(
                        cat.code,
                      );
                      return FilterChip(
                        label: Text(
                          '${cat.code} · ${ccfddlCategoryName(cat, context)}',
                        ),
                        selected: selected,
                        onSelected: (_) {
                          setState(() {
                            _draft = _draft.copyWith(
                              categories: _toggleString(
                                _draft.categories,
                                cat.code,
                              ),
                            );
                          });
                        },
                      );
                    }).toList(),
                  ),
                  const SizedBox(height: 20),
                  _buildSectionTitle(l10n.ccfddlFilterCoreRank, theme),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: _coreOptions.map((String rank) {
                      final bool selected = _draft.coreRanks.contains(rank);
                      return FilterChip(
                        label: Text('CORE $rank'),
                        selected: selected,
                        onSelected: (_) {
                          setState(() {
                            _draft = _draft.copyWith(
                              coreRanks: _toggleString(_draft.coreRanks, rank),
                            );
                          });
                        },
                      );
                    }).toList(),
                  ),
                  const SizedBox(height: 20),
                  _buildSectionTitle(l10n.ccfddlFilterThcplRank, theme),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: _thcplOptions.map((String rank) {
                      final bool selected = _draft.thcplRanks.contains(rank);
                      return FilterChip(
                        label: Text('TH-CPL $rank'),
                        selected: selected,
                        onSelected: (_) {
                          setState(() {
                            _draft = _draft.copyWith(
                              thcplRanks: _toggleString(
                                _draft.thcplRanks,
                                rank,
                              ),
                            );
                          });
                        },
                      );
                    }).toList(),
                  ),
                  const SizedBox(height: 16),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text(l10n.ccfddlIncludeTbd),
                    value: _draft.includeTbdInUpcoming,
                    onChanged: (bool value) {
                      setState(() {
                        _draft = _draft.copyWith(includeTbdInUpcoming: value);
                      });
                    },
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
                      onPressed: () => Navigator.of(context).pop(_draft),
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

  Widget _buildSectionTitle(String title, ThemeData theme) {
    return Text(
      title,
      style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700),
    );
  }
}
