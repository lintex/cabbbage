import 'package:cabbbage/theme/app_colors.dart';
import 'package:flutter/material.dart';

class MyIcon extends StatelessWidget {
  const MyIcon(
    this.icon, {
    super.key,
    this.color = Colors.grey,
  });
  final Color color;
  final IconData icon;
  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: color,
        borderRadius: const BorderRadius.all(Radius.circular(9)),
        gradient: LinearGradient(
          colors: [
            color,
            color.withValues(alpha: 0.4),
          ],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
      ),
      child: Icon(
        icon,
        // 前景色随底色亮度自适应：浅底用深色图标，深底用白色图标
        color: color.computeLuminance() > 0.45 ? kAccentOnDark : Colors.white,
      ),
    );
  }
}
