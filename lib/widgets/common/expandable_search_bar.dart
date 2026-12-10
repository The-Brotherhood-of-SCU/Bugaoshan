import 'package:flutter/material.dart';
import 'package:bugaoshan/l10n/app_localizations.dart';
import 'package:bugaoshan/theme_shape.dart';
import 'package:bugaoshan/widgets/common/styled_card.dart';

/// 可展开搜索区：收起时左侧为 [leading]、右侧圆形角标；展开后为卡片式搜索框。
/// 「校园」页与「教室查询」页共用，交互与动画保持一致。
class ExpandableSearchBar extends StatelessWidget {
  const ExpandableSearchBar({
    super.key,
    required this.expanded,
    required this.hintText,
    required this.leading,
    required this.controller,
    required this.focusNode,
    required this.onStart,
    required this.onStop,
    required this.onClear,
    required this.onChanged,
    required this.animationDuration,
  });

  final bool expanded;
  final String hintText;
  final Widget leading;
  final TextEditingController controller;
  final FocusNode focusNode;
  final VoidCallback onStart;
  final VoidCallback onStop;
  final VoidCallback onClear;
  final ValueChanged<String> onChanged;
  final Duration animationDuration;

  @override
  Widget build(BuildContext context) {
    return AnimatedSize(
      duration: animationDuration,
      curve: AppCurves.ease,
      alignment: Alignment.topCenter,
      // 不裁剪：角标与搜索框的卡片阴影会超出自身边界。
      clipBehavior: Clip.none,
      child: expanded ? _buildField(context) : _buildBadgeRow(context),
    );
  }

  Widget _buildBadgeRow(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return Row(
      children: [
        Expanded(child: leading),
        const SizedBox(width: 8),
        Tooltip(
          message: hintText,
          child: StyledCard(
            onTap: onStart,
            borderRadius: AppShapes.full,
            child: SizedBox(
              width: 44,
              height: 44,
              child: Icon(Icons.search, color: colorScheme.onSurfaceVariant),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildField(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return StyledCard(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 4),
        child: Row(
          children: [
            IconButton(
              tooltip: l10n.close,
              onPressed: onStop,
              icon: const Icon(Icons.arrow_back),
            ),
            Expanded(
              child: TextField(
                controller: controller,
                focusNode: focusNode,
                autofocus: true,
                textInputAction: TextInputAction.search,
                style: Theme.of(context).textTheme.bodyLarge,
                decoration: InputDecoration(
                  hintText: hintText,
                  border: InputBorder.none,
                  isDense: true,
                ),
                onChanged: onChanged,
                onSubmitted: (_) => focusNode.unfocus(),
              ),
            ),
            if (controller.text.isNotEmpty)
              IconButton(
                tooltip: l10n.clear,
                onPressed: onClear,
                icon: const Icon(Icons.close),
              ),
            TextButton(onPressed: onStop, child: Text(l10n.cancel)),
          ],
        ),
      ),
    );
  }
}
