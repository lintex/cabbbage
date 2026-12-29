import 'package:cabbbage/components/my_app_bar.dart';
import 'package:cabbbage/components/my_button.dart';
import 'package:cabbbage/components/my_icon.dart';
import 'package:cabbbage/components/my_input_field.dart';
import 'package:cabbbage/components/my_reorder_tile.dart';
import 'package:cabbbage/controllers/page_menu_controller.dart';
import 'package:cabbbage/theme/app_colors.dart';
import 'package:cabbbage/theme/glass.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';

/// 「全部功能」单个分组编辑页：组内页面拖动排序、添加 / 移到其他分组、重命名、删除分组。
/// 路由参数：分组 id（String）。
class PageGroupEditPage extends StatelessWidget {
  const PageGroupEditPage({super.key, this.groupId});

  /// 分组 id；不传时从路由参数（String）读取
  final String? groupId;

  String get _groupId {
    if (groupId != null) return groupId!;
    final arg = Get.arguments;
    return arg is String ? arg : '';
  }

  Future<void> _rename(BuildContext context, PageMenuController ctrl,
      PageGroup group) async {
    final ctl = TextEditingController(text: group.name);
    await showDialog<void>(
      context: context,
      builder: (ctx) => GlassAlertDialog(
        title: const Text('重命名分组'),
        content: MyInputField(controller: ctl, autofocus: true),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('取消'),
          ),
          TextButton(
            onPressed: () {
              final name = ctl.text.trim();
              if (name.isEmpty) return;
              if (ctrl.groups
                  .any((g) => g.id != group.id && g.name == name)) {
                Get.snackbar('提示', '分组名称已存在',
                    duration: const Duration(seconds: 1),
                    snackPosition: SnackPosition.BOTTOM);
                return;
              }
              ctrl.renameGroup(group.id, name);
              Navigator.pop(ctx);
            },
            child: const Text('确定'),
          ),
        ],
      ),
    );
    ctl.dispose();
  }

  Future<void> _delete(
      BuildContext context, PageMenuController ctrl, PageGroup group) async {
    if (ctrl.groups.length <= 1) return;
    final target = ctrl.groups.firstWhere((g) => g.id != group.id);
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => GlassAlertDialog(
        title: const Text('删除分组'),
        content: Text(group.pageIds.isEmpty
            ? '确定删除「${group.name}」吗？'
            : '「${group.name}」中的 ${group.pageIds.length} 个页面会移到「${target.name}」'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('取消'),
          ),
          TextButton(
            style: TextButton.styleFrom(foregroundColor: appDanger(ctx)),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('删除'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    Get.back();
    ctrl.deleteGroup(group.id);
  }

  Future<void> _moveToOtherGroup(BuildContext context, PageMenuController ctrl,
      AppPageEntry entry, PageGroup from) async {
    final targets = ctrl.groups.where((g) => g.id != from.id).toList();
    if (targets.isEmpty) return;
    final picked = await showGlassSheet<String>(
      context: context,
      builder: (ctx) => Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(8, 4, 8, 10),
            child: Text(
              '移到分组',
              style: TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w600,
                  color: appInk(ctx)),
            ),
          ),
          Flexible(
            child: ListView(
              shrinkWrap: true,
              children: [
                for (final g in targets)
                  ListTile(
                    title: Text(g.name),
                    trailing: Text(
                      '${g.pageIds.length} 项',
                      style: TextStyle(fontSize: 13, color: appSub(ctx)),
                    ),
                    onTap: () => Navigator.pop(ctx, g.id),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
    if (picked == null) return;
    ctrl.movePageToGroup(entry.id, picked);
  }

  Future<void> _addPages(
      BuildContext context, PageMenuController ctrl, PageGroup group) async {
    final candidates = [
      for (final p in kAppPages)
        if (!group.pageIds.contains(p.id)) p,
    ];
    if (candidates.isEmpty) {
      Get.snackbar('提示', '所有页面都在这个分组里了',
          duration: const Duration(seconds: 1),
          snackPosition: SnackPosition.BOTTOM);
      return;
    }
    final picked = await showGlassSheet<String>(
      context: context,
      builder: (ctx) => Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(8, 4, 8, 10),
            child: Text(
              '添加页面',
              style: TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w600,
                  color: appInk(ctx)),
            ),
          ),
          Flexible(
            child: ListView(
              shrinkWrap: true,
              children: [
                for (final p in candidates)
                  ListTile(
                    leading: MyIcon(p.icon, color: p.accent.ink(ctx)),
                    title: Text(p.title),
                    trailing: Text(
                      ctrl.groupNameOf(p.id),
                      style: TextStyle(fontSize: 13, color: appSub(ctx)),
                    ),
                    onTap: () => Navigator.pop(ctx, p.id),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
    if (picked == null) return;
    ctrl.movePageToGroup(picked, group.id);
  }

  @override
  Widget build(BuildContext context) {
    final ctrl = Get.find<PageMenuController>();
    return Obx(() {
      final group = ctrl.groupById(_groupId);
      if (group == null) {
        return const Scaffold(
          appBar: MyAppBar(title: '分组'),
          body: SizedBox.shrink(),
        );
      }
      final entries = [
        for (final id in group.pageIds) ctrl.entryById(id),
      ].whereType<AppPageEntry>().toList();
      final hasOtherGroup = ctrl.groups.length > 1;

      return Scaffold(
        appBar: MyAppBar(
          title: group.name,
          actions: [
            Tooltip(
              message: '重命名',
              child: GlassIconButton(
                icon: const Icon(Icons.edit_outlined),
                size: 36,
                iconSize: 18,
                onPressed: () => _rename(context, ctrl, group),
              ),
            ),
            if (hasOtherGroup)
              Tooltip(
                message: '删除分组',
                child: GlassIconButton(
                  icon: const Icon(Icons.delete_outline_rounded),
                  size: 36,
                  iconSize: 19,
                  onPressed: () => _delete(context, ctrl, group),
                ),
              ),
          ],
        ),
        body: Column(
          children: [
            Expanded(
              child: entries.isEmpty
                  ? Center(
                      child: Container(
                        width: 84,
                        height: 84,
                        decoration: BoxDecoration(
                          color: kAccentGreen.tint(context,
                              lightAlpha: 0.10, darkAlpha: 0.18),
                          shape: BoxShape.circle,
                        ),
                        child: Icon(Icons.folder_open_rounded,
                            size: 36, color: kAccentGreen.ink(context)),
                      ),
                    )
                  : ReorderableListView.builder(
                      padding: const EdgeInsets.only(top: 8, bottom: 8),
                      buildDefaultDragHandles: false,
                      itemCount: entries.length,
                      onReorderItem: (oldIndex, newIndex) =>
                          ctrl.reorderPagesInGroup(
                              group.id, oldIndex, newIndex),
                      itemBuilder: (context, index) {
                        final entry = entries[index];
                        return MyReorderTile(
                          key: ValueKey('group_page_${entry.id}'),
                          index: index,
                          leading: MyIcon(entry.icon,
                              color: entry.accent.ink(context)),
                          title: entry.title,
                          trailing: hasOtherGroup
                              ? IconButton(
                                  tooltip: '移到其他分组',
                                  icon: Icon(Icons.swap_horiz_rounded,
                                      size: 22, color: appSub(context)),
                                  onPressed: () => _moveToOtherGroup(
                                      context, ctrl, entry, group),
                                )
                              : null,
                        );
                      },
                    ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 4, 18, 14),
              child: SizedBox(
                width: double.infinity,
                child: MyButton(
                  text: '添加页面',
                  onPressed: () => _addPages(context, ctrl, group),
                ),
              ),
            ),
          ],
        ),
      );
    });
  }
}