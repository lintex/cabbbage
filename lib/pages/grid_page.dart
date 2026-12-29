import 'package:cabbbage/components/my_app_bar.dart';
import 'package:cabbbage/components/my_grid_tile.dart';
import 'package:cabbbage/components/my_quote_footer.dart';
import 'package:cabbbage/components/my_section_card.dart';
import 'package:cabbbage/controllers/page_menu_controller.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';

class GridPage extends StatelessWidget {
  const GridPage({super.key});

  void _open(AppPageEntry entry) {
    // 仪表盘是根页面：从全部功能进入时直接回到仪表盘，不再叠一层新页面
    if (entry.id == 'dashboard') {
      Get.offAllNamed('/dashboard');
    } else {
      Get.toNamed(entry.route);
    }
  }

  Widget _section(BuildContext context, String title, List<AppPageEntry> entries) {
    return MySectionCard(
      padding: const EdgeInsets.all(10),
      margin: const EdgeInsets.fromLTRB(18, 8, 18, 6),
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(10),
            child: Row(
              children: [
                Text(
                  title,
                  style: const TextStyle(
                      fontSize: 17, fontWeight: FontWeight.bold),
                ),
              ],
            ),
          ),
          GridView.count(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            crossAxisSpacing: 1,
            mainAxisSpacing: 1,
            crossAxisCount: 4,
            children: [
              for (final entry in entries)
                MyGridTile(
                  title: entry.title,
                  accent: entry.accent,
                  onPressed: () => _open(entry),
                  icon: entry.icon,
                ),
            ],
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final ctrl = Get.find<PageMenuController>();
    return Scaffold(
      appBar: MyAppBar(
        title: '全部功能',
        actions: [
          Tooltip(
            message: '自定义菜单',
            child: GlassIconButton(
              icon: const Icon(Icons.tune_rounded),
              size: 36,
              iconSize: 19,
              onPressed: () => Get.toNamed('/pageMenu', arguments: 1),
            ),
          ),
        ],
      ),
      body: Obx(() {
        // 分组、组内页面与顺序全部来自自定义菜单配置；空分组不在全部功能页显示
        final sections = <Widget>[];
        for (final group in ctrl.groups) {
          final entries = [
            for (final id in group.pageIds) ctrl.entryById(id),
          ].whereType<AppPageEntry>().toList();
          if (entries.isEmpty) continue;
          sections.add(_section(context, group.name, entries));
        }
        return SingleChildScrollView(
          padding: const EdgeInsets.only(top: 4, bottom: 30),
          child: Column(
            children: [
              ...sections,
              // 随机语录：页面滚动的最后一项
              const MyQuoteFooter(),
            ],
          ),
        );
      }),
    );
  }
}