import 'package:cabbbage/components/my_app_bar.dart';
import 'package:cabbbage/components/my_quote_footer.dart';
import 'package:cabbbage/components/my_grid_tile.dart';
import 'package:cabbbage/components/my_section_card.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';

class GridPage extends StatelessWidget {
  const GridPage({super.key});

  Widget _section(String title, List<Widget> tiles) {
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
            children: tiles,
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: const MyAppBar(title: '全部功能'),
      body: SingleChildScrollView(
        padding: const EdgeInsets.only(top: 4, bottom: 30),
        child: Column(
          children: [
            _section('记录与效率', [
              MyGridTile(
                title: '待办',
                onPressed: () => Get.toNamed('/todo'),
                icon: Icons.check_box_outlined,
              ),
              MyGridTile(
                title: '笔记',
                onPressed: () => Get.toNamed('/note'),
                icon: Icons.article_outlined,
              ),
              MyGridTile(
                title: '日记',
                onPressed: () => Get.toNamed('/timeline'),
                icon: Icons.insights_outlined,
              ),
              MyGridTile(
                title: '健康记录',
                onPressed: () => Get.toNamed('/health'),
                icon: Icons.monitor_heart_outlined,
              ),
              MyGridTile(
                title: '性生活记录',
                onPressed: () => Get.toNamed('/sexlife'),
                icon: Icons.favorite_border_rounded,
              ),
              MyGridTile(
                title: '喝酒记录',
                onPressed: () => Get.toNamed('/drink'),
                icon: Icons.local_bar_outlined,
              ),
              MyGridTile(
                title: '参赛清单',
                onPressed: () => Get.toNamed('/checklist'),
                icon: Icons.checklist_rounded,
              ),
              MyGridTile(
                title: '管理',
                onPressed: () => Get.toNamed('/manage'),
                icon: Icons.manage_accounts_outlined,
              ),
            ]),
            _section('跑步工具', [
              MyGridTile(
                title: '比赛助手',
                onPressed: () => Get.toNamed('/marathon'),
                icon: Icons.run_circle_outlined,
              ),
              MyGridTile(
                title: '配速工具',
                onPressed: () => Get.toNamed('/pace'),
                icon: Icons.speed_rounded,
              ),
              MyGridTile(
                title: '田协等级',
                onPressed: () => Get.toNamed('/rank'),
                icon: Icons.emoji_events_outlined,
              ),
              MyGridTile(
                title: '课程表',
                onPressed: () => Get.toNamed('/timeTable'),
                icon: Icons.calendar_month_outlined,
              ),
              MyGridTile(
                title: '尺子',
                onPressed: () => Get.toNamed('/ruler'),
                icon: Icons.straighten_rounded,
              ),
              MyGridTile(
                title: '关于',
                onPressed: () => Get.toNamed('/about'),
                icon: Icons.info_outline_rounded,
              ),
            ]),
            // 随机语录：页面滚动的最后一项
            const MyQuoteFooter(),
          ],
        ),
      ),
    );
  }
}
