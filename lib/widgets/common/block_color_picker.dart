import 'package:flutter/material.dart';

/// 选中颜色由父组件管理，以便同步主题模式切换和已保存的课程颜色。
class BlockColorPicker extends StatelessWidget {
  const BlockColorPicker({
    super.key,
    required this.pickerColor,
    required this.onColorChanged,
    this.colors = const [...Colors.primaries, Colors.grey, Colors.black],
    this.trailing,
    this.itemSize = 48,
  });

  final Color pickerColor;
  final ValueChanged<Color> onColorChanged;
  final List<Color> colors;
  final Widget? trailing;
  final double itemSize;

  // 默认色板每行最多五个色块，窄屏下由 Wrap 自动换行。
  static const double paletteWidth = 5 * 48.0 + 4 * 8;

  @override
  Widget build(BuildContext context) {
    final outline = Theme.of(context).colorScheme.onSurface;
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [for (final color in colors) _block(color, outline), ?trailing],
    );
  }

  Widget _block(Color color, Color outline) {
    final argb = color.toARGB32();
    final selected = argb == pickerColor.toARGB32();
    final rgb = (argb & 0xffffff).toRadixString(16).padLeft(6, '0');
    return Semantics(
      button: true,
      selected: selected,
      label: '#${rgb.toUpperCase()}',
      child: InkWell(
        customBorder: const CircleBorder(),
        onTap: () => onColorChanged(color),
        child: Container(
          width: itemSize,
          height: itemSize,
          decoration: BoxDecoration(
            color: color,
            shape: BoxShape.circle,
            border: selected ? Border.all(color: outline, width: 3) : null,
          ),
          child: selected
              ? Icon(
                  Icons.done,
                  color:
                      ThemeData.estimateBrightnessForColor(color) ==
                          Brightness.dark
                      ? Colors.white
                      : Colors.black,
                )
              : null,
        ),
      ),
    );
  }
}
