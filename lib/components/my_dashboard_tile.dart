import 'package:flutter/material.dart';

/// 仪表盘卡片：白底 + 20 圆角 + 柔和投影，夜间自动切换为深灰卡片。
/// 内边距、外边距、圆角与桌面小组件（widget_card_bg / 20dp 圆角 / 16dp 内边距）保持一致。
class MyDashboardTile extends StatelessWidget {
  const MyDashboardTile({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.fromLTRB(16, 12, 16, 0),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF2B2B2B) : Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color:
              isDark ? Colors.white.withOpacity(0.06) : const Color(0xFFEFF0F2),
        ),
        boxShadow: isDark
            ? null
            : const [
                BoxShadow(
                  color: Color(0x0D000000),
                  blurRadius: 18,
                  offset: Offset(0, 6),
                ),
              ],
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 15, 16, 16),
        child: child,
      ),
    );
  }
}
