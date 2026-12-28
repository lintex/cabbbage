import 'package:flutter/material.dart';

/// 全 App 统一的删除按钮：使用 X 形图标。
class AppDeleteButton extends StatelessWidget {
  const AppDeleteButton({
    super.key,
    required this.onPressed,
    this.tooltip = '删除',
    this.color,
    this.iconSize = 18,
    this.size = 40,
  });

  final VoidCallback onPressed;
  final String tooltip;
  final Color? color;
  final double iconSize;
  final double size;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final fg = color ?? scheme.tertiary;
    return Tooltip(
      message: tooltip,
      child: IconButton(
        visualDensity: VisualDensity.compact,
        padding: EdgeInsets.zero,
        constraints: BoxConstraints.tightFor(width: size, height: size),
        onPressed: onPressed,
        icon: Icon(
          Icons.close_rounded,
          size: iconSize,
          color: fg.withValues(alpha: 0.82),
        ),
      ),
    );
  }
}