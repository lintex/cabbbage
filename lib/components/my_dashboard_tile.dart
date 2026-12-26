import 'package:cabbbage/theme/glass.dart';
import 'package:flutter/material.dart';

/// 仪表盘卡片：液态玻璃面板 + 20 圆角，内边距与桌面小组件（16dp）保持一致。
class MyDashboardTile extends StatelessWidget {
  const MyDashboardTile({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return GlassPanel(
      width: double.infinity,
      margin: const EdgeInsets.fromLTRB(16, 12, 16, 0),
      padding: const EdgeInsets.fromLTRB(16, 15, 16, 16),
      borderRadius: 20,
      child: child,
    );
  }
}