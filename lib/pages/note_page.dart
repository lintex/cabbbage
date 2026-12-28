import 'package:cabbbage/components/empty_listview.dart';

import 'package:cabbbage/components/my_app_bar.dart';
import 'package:cabbbage/components/my_auto_load_more.dart';
import 'package:cabbbage/components/my_card.dart';
import 'package:cabbbage/components/my_float_action_button.dart';
import 'package:cabbbage/components/my_quote_footer.dart';

import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:cabbbage/models/database.dart';

// 笔记页面

class NotePage extends StatelessWidget {
  const NotePage({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      // ? 此处不能使用Obx包裹ListView，必须使用GetBuilder
      // 使用SliverAppBar，标题可以隐藏
      appBar: const MyAppBar(title: "笔记"),
      body: GetBuilder<Database>(
        builder: (db) => EmptyListView(
          items: db.currentNotes,
          onPressed: () => Get.toNamed('/newNote'),
          // 滚动到列表底部自动加载下一页笔记
          child: MyAutoLoadMore(
            hasMore: db.hasMoreNotes,
            onLoadMore: db.loadMoreNotes,
            child: ListView.builder(
              // 底部留白：避免最后一条笔记 / 语录被右下角悬浮按钮遮挡
              padding: const EdgeInsets.only(bottom: 92),
              itemCount: db.currentNotes.length + 1,
              itemBuilder: (BuildContext context, int index) {
                // 最后一项：随机语录，随列表一起滚动
                if (index == db.currentNotes.length) {
                  return const MyQuoteFooter();
                }
                final currentNote = db.currentNotes[index];
                return MyCard(note: currentNote);
              },
            ),
          ),
        ),
      ),

      floatingActionButton:
          MyFloatActionButton(onPressed: () => Get.toNamed('/newNote')),
      floatingActionButtonLocation: FloatingActionButtonLocation.endFloat,
    );
  }
}