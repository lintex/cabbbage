import 'package:cabbbage/components/my_quote_footer.dart';
import 'package:cabbbage/components/my_input_field.dart';
import 'package:cabbbage/models/database.dart';
import 'package:cabbbage/pages/notePage/my_tools_bar.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';

/// 新建笔记：页面级 controller，保存前校验非空。
class NewNotePage extends StatefulWidget {
  const NewNotePage({super.key});

  @override
  State<NewNotePage> createState() => _NewNotePageState();
}

class _NewNotePageState extends State<NewNotePage> {
  final Database ndb = Get.find<Database>();
  final TextEditingController controller = TextEditingController();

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
      appBar: AppBar(
        title: const Text('新笔记', style: TextStyle(fontSize: 18)),
        centerTitle: true,
        leading: IconButton(
          onPressed: () => Navigator.of(context).maybePop(),
          icon: const Icon(Icons.arrow_back_ios_new_rounded, size: 25),
        ),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 10),
            child: IconButton(
              onPressed: _save,
              icon: const Icon(Icons.done, size: 30),
            ),
          ),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(15, 10, 15, 20),
        child: Column(
          children: [
            MyInputField(
              controller: controller,
              hint: '现在的想法是...',
              maxLines: 10,
              autofocus: true,
            ),
            MyToolsBar(
              controller: controller,
              noteId: 0,
            ),
            // 随机语录：页面内容最后一项，随页面滚动
            const MyQuoteFooter(),
          ],
        ),
      ),
    );
  }
}
