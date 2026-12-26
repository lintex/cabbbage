import 'package:cabbbage/theme/glass.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';

/// 液态玻璃导航栏：整页统一使用 GlassBar + 玻璃圆形返回按钮。
class MyAppBar extends StatelessWidget implements PreferredSizeWidget {
  const MyAppBar({super.key, required this.title, this.actions});
  final String title;
  final List<Widget>? actions;

  @override
  Widget build(BuildContext context) {
    return GlassBar(
      title: Text(
        title,
        style: const TextStyle(fontSize: 18),
      ),
      leading: GlassBackButton(onPressed: () => Get.back()),
      actions: actions,
    );
  }

  @override
  Size get preferredSize => const Size.fromHeight(kToolbarHeight);
}