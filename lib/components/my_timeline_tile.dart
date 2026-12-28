import 'package:flutter/material.dart';

/// 日记时间线单条记录：左侧时间 + 中间细线圆点 + 右侧内容直接平铺（无卡片）。
class MyTimelineTile extends StatelessWidget {
  const MyTimelineTile(
    this.child, {
    super.key,
    this.timeLabel,
    this.tag,
    this.tagIcon,
    this.tagColor,
    this.isFirst = false,
    this.isLast = false,
  });

  final Widget child;
  final String? timeLabel;

  /// 内容顶部的小标签，例如「草稿」「体重」「锻炼」。
  final String? tag;
  final IconData? tagIcon;
  final Color? tagColor;
  final bool isFirst;
  final bool isLast;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final accent =
        isDark ? Colors.lightGreen.shade300 : Colors.lightGreen.shade700;
    final lineColor = scheme.onSurface.withValues(alpha: 0.10);
    final dotColor = tagColor ?? accent;

    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // 时间
          SizedBox(
            width: 44,
            child: Padding(
              padding: const EdgeInsets.only(top: 2, right: 7),
              child: Text(
                timeLabel ?? '',
                textAlign: TextAlign.right,
                style: TextStyle(
                  fontSize: 11,
                  height: 1.25,
                  fontWeight: FontWeight.w600,
                  fontFeatures: const [FontFeature.tabularFigures()],
                  color: scheme.tertiary,
                ),
              ),
            ),
          ),
          // 时间轴：贯穿上下的细线 + 顶部圆点
          SizedBox(
            width: 14,
            child: Column(
              children: [
                Container(
                  width: 1.2,
                  height: 5,
                  color: isFirst ? Colors.transparent : lineColor,
                ),
                Container(
                  width: 6,
                  height: 6,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: dotColor,
                  ),
                ),
                Expanded(
                  child: Container(
                    width: 1.2,
                    color: isLast ? Colors.transparent : lineColor,
                  ),
                ),
              ],
            ),
          ),
          // 内容：无卡片，直接平铺在背景上
          Expanded(
            child: Padding(
              padding: const EdgeInsets.only(left: 4, bottom: 14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (tag != null) ...[
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (tagIcon != null) ...[
                          Icon(tagIcon, size: 15, color: dotColor),
                          const SizedBox(width: 4),
                        ],
                        Text(
                          tag!,
                          style: TextStyle(
                            fontSize: 12.5,
                            height: 1.25,
                            fontWeight: FontWeight.w600,
                            color: dotColor,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 5),
                  ],
                  DefaultTextStyle.merge(
                    style: TextStyle(
                      fontSize: 15,
                      height: 1.5,
                      color: scheme.inversePrimary,
                    ),
                    child: child,
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
