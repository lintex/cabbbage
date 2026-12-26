import 'package:cabbbage/components/my_quote_footer.dart';
import 'package:cabbbage/models/database.dart';
import 'package:cabbbage/pages/notePage/note_editor.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:cabbbage/theme/glass.dart';

/// 新建笔记：所见即所得富文本编辑，保存前校验非空。
class NewNotePage extends StatefulWidget {
  const NewNotePage({super.key});

  @override
  State<NewNotePage> createState() => _NewNotePageState();
}

class _NewNotePageState extends State<NewNotePage> {
  final Database ndb = Get.find<Database>();
  final NoteEditingController controller = NoteEditingController();

  @override
  void dispose() {
    controller.dispose();
    super.dispose();
  }

  void _save() {
    final text = controller.text.trim();
    if (text.isEmpty) {
      Get.snackbar('提示', '内容不能为空',
          duration: const Duration(seconds: 1),
          snackPosition: SnackPosition.BOTTOM);
      return;
    }
    ndb.addNote(text);
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: GlassBar(
        title: const Text('新笔记', style: TextStyle(fontSize: 18)),
        centerTitle: true,
        leading: IconButton(
          tooltip: '返回',
          onPressed: () => Navigator.of(context).maybePop(),
          icon: const Icon(Icons.arrow_back_ios_new_rounded, size: 21),
        ),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 14),
            child: Center(child: NoteSavePill(onPressed: _save)),
          ),
        ],
      ),
      body: Column(
        children: [
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(16, 6, 16, 12),
              child: Column(
                children: [
                  NoteEditorCard(
                    controller: controller,
                    hint: '现在的想法是...',
                    autofocus: true,
                    minLines: 15,
                  ),
                  // 随机语录：页面内容最后一项，随页面滚动
                  const MyQuoteFooter(padding: EdgeInsets.fromLTRB(18, 18, 18, 8)),
                ],
              ),
            ),
          ),
          // 底部固定格式工具栏，随键盘上浮
          NoteFormatBar(controller: controller),
        ],
      ),
    );
  }
}