import 'package:cabbbage/components/my_app_bar.dart';
import 'package:cabbbage/components/my_button.dart';
import 'package:cabbbage/components/my_icon.dart';
import 'package:cabbbage/components/my_input_field.dart';
import 'package:cabbbage/components/my_reorder_tile.dart';
import 'package:cabbbage/components/my_segmented_tabs.dart';
import 'package:cabbbage/controllers/page_menu_controller.dart';
import 'package:cabbbage/theme/app_colors.dart';
import 'package:cabbbage/theme/glass.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';

/// 自定义菜单页：
/// - Tab「抽屉栏」：勾选抽屉里显示哪些页面，拖动右侧手柄调整顺序；
/// - Tab「全部功能」：管理全部功能页的分组（拖动排序、新建，点进分组编辑页面排序 / 移动）。
class PageMenuPage extends StatefulWidget {
  const PageMenuPage({super.key});

  @override
  State<PageMenuPage> createState() => _PageMenuPageState();
}

class _PageMenuPageState extends State<PageMenuPage> {
  int _tab = 0;

  @override
  void initState() {
    super.initState();
    final arg = Get.arguments;
    if (arg is int && arg >= 0 && arg <= 1) _tab = arg;
  }

  Future<void> _confirmReset() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => GlassAlertDialog(
        title: const Text('恢复默认菜单'),
        content: const Text('抽屉栏和全部功能的分组、排序都会恢复默认'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('取消'),
          ),
          TextButton(
            style: TextButton.styleFrom(foregroundColor: appDanger(ctx)),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('恢复默认'),
          ),
        ],
      ),
    );
    if (ok == true) Get.find<PageMenuController>().resetDefaults();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: MyAppBar(
        title: '自定义菜单',
        actions: [
          Tooltip(
            message: '恢复默认',
            child: GlassIconButton(
              icon: const Icon(Icons.restart_alt_rounded),
              size: 36,
              iconSize: 19,
              onPressed: _confirmReset,
            ),
          ),
        ],
      ),
      body: Column(
        children: [
          MySegmentedTabs(
            labels: const ['抽屉栏', '全部功能'],
            index: _tab,
            onChanged: (i) => setState(() => _tab = i),
          ),
          Expanded(
            child: IndexedStack(
              index: _tab,
              children: const [_DrawerConfigTab(), _GroupsConfigTab()],
            ),
          ),
        ],
      ),
    );
  }
}

// ============================================================
// Tab 1：抽屉栏（显示开关 + 排序）
// ============================================================
class _DrawerConfigTab extends StatelessWidget {
  const _DrawerConfigTab();

  @override
  Widget build(BuildContext context) {
    final ctrl = Get.find<PageMenuController>();
    return Obx(() {
      final items = ctrl.drawerItems;
      return ReorderableListView.builder(
        padding: const EdgeInsets.only(top: 8, bottom: 30),
        buildDefaultDragHandles: false,
        itemCount: items.length,
        onReorderItem: ctrl.reorderDrawer,
        itemBuilder: (context, index) {
          final item = items[index];
          final entry = ctrl.entryById(item.id);
          if (entry == null) {
            return SizedBox.shrink(key: ValueKey('drawer_${item.id}'));
          }
          return MyReorderTile(
            key: ValueKey('drawer_${item.id}'),
            index: index,
            leading: MyIcon(entry.icon, color: entry.accent.ink(context)),
            title: entry.title,
            trailing: Switch(
              value: item.visible,
              activeColor: kAccentGreen.base,
              onChanged: (v) => ctrl.setDrawerVisible(item.id, v),
            ),
          );
        },
      );
    });
  }
}

// ============================================================
// Tab 2：全部功能分组（分组排序 + 新建 + 进入分组编辑）
// ============================================================
class _GroupsConfigTab extends StatelessWidget {
  const _GroupsConfigTab();

  Future<void> _createGroup(BuildContext context) async {
    final ctrl = Get.find<PageMenuController>();
    final ctl = TextEditingController();
    await showDialog<void>(
      context: context,
      builder: (ctx) => GlassAlertDialog(
        title: const Text('新建分组'),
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
              if (ctrl.groups.any((g) => g.name == name)) {
                Get.snackbar('提示', '分组名称已存在',
                    duration: const Duration(seconds: 1),
                    snackPosition: SnackPosition.BOTTOM);
                return;
              }
              ctrl.addGroup(name);
              Navigator.pop(ctx);
            },
            child: const Text('确定'),
          ),
        ],
      ),
    );
    ctl.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final ctrl = Get.find<PageMenuController>();
    return Obx(() {
      final groups = ctrl.groups;
      return Column(
        children: [
          Expanded(
            child: ReorderableListView.builder(
              padding: const EdgeInsets.only(top: 8, bottom: 8),
              buildDefaultDragHandles: false,
              itemCount: groups.length,
              onReorderItem: ctrl.reorderGroups,
              itemBuilder: (context, index) {
                final group = groups[index];
                return MyReorderTile(
                  key: ValueKey('group_${group.id}'),
                  index: index,
                  leading: Container(
                    width: 34,
                    height: 34,
                    decoration: BoxDecoration(
                      color: kAccentGreen.tint(context,
                          lightAlpha: 0.12, darkAlpha: 0.20),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Icon(Icons.folder_outlined,
                        size: 19, color: kAccentGreen.ink(context)),
                  ),
                  title: group.name,
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        '${group.pageIds.length} 项',
                        style: TextStyle(fontSize: 13, color: appSub(context)),
                      ),
                      const SizedBox(width: 2),
                      Icon(Icons.keyboard_arrow_right_rounded,
                          color: appSub(context)),
                    ],
                  ),
                  onTap: () => Get.toNamed('/pageGroup', arguments: group.id),
                );
              },
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(18, 4, 18, 14),
            child: SizedBox(
              width: double.infinity,
              child: MyButton(
                text: '新建分组',
                onPressed: () => _createGroup(context),
              ),
            ),
          ),
        ],
      );
    });
  }
}