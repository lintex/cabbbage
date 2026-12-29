import 'package:cabbbage/theme/app_colors.dart';
import 'package:cabbbage/theme/glass.dart';
import 'package:flutter/material.dart';

/// 自定义菜单 / 分组编辑里的可拖动排序行。
///
/// 平铺半透明卡片（与待办、笔记卡片同一风格）+ 图标 + 标题 + 尾部控件 + 右侧拖动手柄；
/// 手柄使用 [ReorderableDragStartListener]，按住即可上下拖动排序。
class MyReorderTile extends StatelessWidget {
  const MyReorderTile({
    super.key,
    required this.index,
    required this.leading,
    required this.title,
    this.trailing,
    this.onTap,
  });

  /// 在 ReorderableListView 中的下标（交给拖动手柄）
  final int index;
  final Widget leading;
  final String title;
  final Widget? trailing;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(18, 4, 18, 4),
      child: Material(
        color: glassFlatFill(context),
        borderRadius: BorderRadius.circular(16),
        clipBehavior: Clip.antiAlias,
        child: Row(
          children: [
            Expanded(
              child: InkWell(
                onTap: onTap,
                child: ConstrainedBox(
                  constraints: const BoxConstraints(minHeight: 52),
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(14, 4, 4, 4),
                    child: Row(
                      children: [
                        leading,
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            title,
                            style: const TextStyle(fontSize: 16),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        if (trailing != null) trailing!,
                      ],
                    ),
                  ),
                ),
              ),
            ),
            ReorderableDragStartListener(
              index: index,
              child: Padding(
                padding:
                    const EdgeInsets.symmetric(horizontal: 8, vertical: 15),
                child: Icon(
                  Icons.drag_handle_rounded,
                  size: 22,
                  color: appSub(context),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}