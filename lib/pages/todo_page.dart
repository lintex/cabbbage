import 'package:cabbbage/components/empty_listview.dart';
import 'package:cabbbage/components/my_app_bar.dart';
import 'package:cabbbage/components/my_checkbox.dart';
import 'package:cabbbage/components/my_float_action_button.dart';
import 'package:cabbbage/components/my_input_field.dart';
import 'package:cabbbage/components/my_quote_footer.dart';
import 'package:cabbbage/models/database.dart';
import 'package:cabbbage/models/note.dart';
import 'package:flutter/material.dart';
import 'package:flutter_slidable/flutter_slidable.dart';
import 'package:get/get.dart';

/// 待办：添加 / 编辑 / 勾选完成 / 左滑删除（二次确认）。
/// 支持从桌面小组件的「＋」带参数进入：/todo?add=1 会自动弹出新增待办对话框。
class TodoPage extends StatefulWidget {
  const TodoPage({super.key});

  @override
  State<TodoPage> createState() => _TodoPageState();
}

class _TodoPageState extends State<TodoPage> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      if (Get.parameters['add'] == '1') {
        _showEditor(context);
      }
    });
  }

  void _snack(String title, String msg) {
    Get.snackbar(title, msg,
        duration: const Duration(seconds: 1),
        snackPosition: SnackPosition.BOTTOM);
  }

  Future<void> _showEditor(BuildContext context, {Note? note}) async {
    final ctl = TextEditingController(text: note?.text ?? '');
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(note == null ? '添加待办' : '编辑待办'),
        content: MyInputField(
          controller: ctl,
          hint: '要完成什么事情？',
          autofocus: true,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('取消'),
          ),
          TextButton(
            onPressed: () {
              final text = ctl.text.trim();
              if (text.isEmpty) {
                _snack('提示', '待办内容不能为空');
                return;
              }
              final db = Get.find<Database>();
              if (note == null) {
                db.addNote(text, cabId: 0);
              } else {
                db.updateNote(note.id, text);
              }
              Navigator.pop(ctx);
            },
            child: Text(note == null ? '添加' : '保存'),
          ),
        ],
      ),
    );
    ctl.dispose();
  }

  Future<void> _confirmDelete(BuildContext context, Note todo) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('删除待办'),
        content: Text('确定删除「${todo.text}」吗？'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('取消'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('删除'),
          ),
        ],
      ),
    );
    if (ok == true) {
      Get.find<Database>().deleteNote(todo.id);
      _snack('已删除', '待办已删除');
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: const MyAppBar(title: '待办'),
      body: GetBuilder<Database>(
        builder: (db) {
          final list = db.todos;
          return EmptyListView(
            items: db.todos,
            onPressed: () => _showEditor(context),
            child: ListView.builder(
              padding: const EdgeInsets.only(top: 8, bottom: 92),
              itemCount: list.length + 1,
              itemBuilder: (BuildContext context, int index) {
                // 最后一项：随机语录，随列表一起滚动
                if (index == list.length) {
                  return const MyQuoteFooter();
                }
                final todo = list[index];
                final completed = todo.cabId == 1;
                return Padding(
                  padding: const EdgeInsets.fromLTRB(18, 6, 18, 6),
                  child: Slidable(
                    key: ValueKey(todo.id),
                    endActionPane: ActionPane(
                      motion: const StretchMotion(),
                      children: [
                        SlidableAction(
                          onPressed: (_) => _confirmDelete(context, todo),
                          icon: Icons.delete_outline_rounded,
                          backgroundColor: Colors.red.shade400,
                          foregroundColor: Colors.white,
                          borderRadius: BorderRadius.circular(14),
                          label: '删除',
                        ),
                      ],
                    ),
                    child: Container(
                      padding: const EdgeInsets.fromLTRB(8, 6, 4, 6),
                      decoration: BoxDecoration(
                        color: scheme.primaryContainer,
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(
                            child: MyCheckbox(
                              taskCompleted: completed,
                              noteId: todo.id,
                              text: todo.text,
                              fullText: true,
                            ),
                          ),
                          Padding(
                            padding: const EdgeInsets.only(top: 4),
                            child: IconButton(
                              tooltip: '编辑',
                              visualDensity: VisualDensity.compact,
                              icon: Icon(
                                Icons.edit_outlined,
                                size: 18,
                                color: scheme.tertiary,
                              ),
                              onPressed: () => _showEditor(context, note: todo),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                );
              },
            ),
          );
        },
      ),
      floatingActionButton: MyFloatActionButton(
        onPressed: () => _showEditor(context),
      ),
      floatingActionButtonLocation: FloatingActionButtonLocation.endFloat,
    );
  }
}
