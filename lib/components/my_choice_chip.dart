import 'package:cabbbage/theme/app_colors.dart';
import 'package:flutter/material.dart';

/// 统一的可选胶囊（性别 / 项目 / 距离 / 赛事类型等小选项）。
///
/// 相比各处手写的 `GestureDetector + Container`：
/// - 有按压水波纹反馈；
/// - 选中态用 `accent.fill + accent.on`，深浅模式都可读；
/// - 最小高度 40dp，读屏可识别为「按钮 + 已选中」。
class MyChoiceChip extends StatelessWidget {
  const MyChoiceChip({
    super.key,
    required this.label,
    required this.selected,
    required this.onTap,
    this.accent = kAccentGreen,
    this.fontSize = 13,
    this.padding = const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;
  final AppAccent accent;
  final double fontSize;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Semantics(
      button: true,
      selected: selected,
      label: label,
      excludeSemantics: true,
      child: Material(
        color: selected ? accent.fill(context) : scheme.surface,
        shape: StadiumBorder(
          side: BorderSide(
            color: selected ? accent.base : scheme.outline,
            width: 1,
          ),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 40),
            child: Padding(
              padding: padding,
              child: Center(
                widthFactor: 1,
                child: Text(
                  label,
                  style: TextStyle(
                    fontSize: fontSize,
                    fontWeight:
                        selected ? FontWeight.w700 : FontWeight.w500,
                    color: selected
                        ? accent.on(context)
                        : scheme.inversePrimary,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
