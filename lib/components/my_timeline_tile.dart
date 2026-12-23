import 'package:flutter/material.dart';

/// 日记时间线单条记录：左侧时间 + 中间时间轴圆点/连线 + 右侧内容卡片。
class MyTimelineTile extends StatelessWidget {
  const MyTimelineTile(
    this.child, {
    super.key,
    this.timeLabel,
    this.tag,
    this.isFirst = false,
    this.isLast = false,
  });

  final Widget child;
  final String? timeLabel;

  /// 右上角小标签，例如「草稿」。
  final String? tag;
  final bool isFirst;
  final bool isLast;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final accent =
        isDark ? Colors.lightGreen.shade300 : Colors.lightGreen.shade700;
    final lineColor = scheme.onSurface.withOpacity(0.10);

    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // 时间
          SizedBox(
            width: 42,
            child: Padding(
              padding: const EdgeInsets.only(top: 17, right: 2),
              child: Text(
                timeLabel ?? '',
                textAlign: TextAlign.right,
                style: TextStyle(
                  fontSize: 11,
                  height: 1.2,
                  fontWeight: FontWeight.w600,
                  color: scheme.tertiary,
                ),
              ),
            ),
          ),
          // 时间轴
          SizedBox(
            width: 20,
            child: Column(
              children: [
                Container(
                  width: 1.5,
                  height: 16,
                  color: isFirst ? Colors.transparent : lineColor,
                ),
                Container(
                  width: 12,
                  height: 12,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: accent.withOpacity(0.16),
                  ),
                  child: Center(
                    child: Container(
                      width: 6,
                      height: 6,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: accent,
                      ),
                    ),
                  ),
                ),
                Expanded(
                  child: Container(
                    width: 1.5,
                    color: isLast ? Colors.transparent : lineColor,
                  ),
                ),
              ],
            ),
          ),
          // 内容卡片
          Expanded(
            child: Padding(
              padding: const EdgeInsets.only(left: 6, bottom: 12),
              child: Container(
                padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
                decoration: BoxDecoration(
                  color: scheme.primary,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (tag != null) ...[
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 6, vertical: 2),
                        decoration: BoxDecoration(
                          color: accent.withOpacity(0.12),
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Text(
                          tag!,
                          style: TextStyle(
                            fontSize: 10,
                            height: 1.3,
                            fontWeight: FontWeight.w600,
                            color: accent,
                          ),
                        ),
                      ),
                      const SizedBox(height: 6),
                    ],
                    DefaultTextStyle.merge(
                      style: TextStyle(
                        fontSize: 15.5,
                        height: 1.55,
                        fontFamily: '霞鹜文楷',
                        color: scheme.inversePrimary,
                      ),
                      child: child,
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
