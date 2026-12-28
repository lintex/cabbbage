import 'package:cabbbage/theme/app_colors.dart';
import 'package:flutter/material.dart';

/// 列表空状态：图标 + 提示 + 明确的「添加」按钮（保证 44dp 以上触控区与无障碍语义）。
class EmptyListView extends StatelessWidget {
  const EmptyListView(
      {super.key,
      required this.items,
      required this.child,
      required this.onPressed});
  final List items;
  final Widget child;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    if (items.isNotEmpty) return child;
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            width: 84,
            height: 84,
            decoration: BoxDecoration(
              color: kAccentGreen.tint(context, lightAlpha: 0.10, darkAlpha: 0.18),
              shape: BoxShape.circle,
            ),
            child: Icon(Icons.inbox_rounded,
                size: 38, color: kAccentGreen.ink(context)),
          ),
          const SizedBox(height: 14),
          Text(
            '还没有内容',
            style: TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w600,
              color: appInk(context),
            ),
          ),
          const SizedBox(height: 4),
          TextButton.icon(
            onPressed: onPressed,
            icon: const Icon(Icons.add_rounded, size: 18),
            label: const Text('点击添加一条'),
            style: TextButton.styleFrom(
              foregroundColor: kAccentGreen.ink(context),
              minimumSize: const Size(48, 44),
              padding: const EdgeInsets.symmetric(horizontal: 14),
              shape: const StadiumBorder(),
            ),
          ),
        ],
      ),
    );
  }
}
