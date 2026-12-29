import 'package:cabbbage/components/empty_listview.dart';
import 'package:cabbbage/components/my_app_bar.dart';
import 'package:cabbbage/components/my_auto_load_more.dart';
import 'package:cabbbage/components/my_button.dart';
import 'package:cabbbage/components/my_checkbox.dart';
import 'package:cabbbage/components/my_float_action_button.dart';
import 'package:cabbbage/components/my_quote_footer.dart';
import 'package:cabbbage/components/todo_editor_dialog.dart';
import 'package:cabbbage/models/database.dart';
import 'package:cabbbage/models/note.dart';
import 'package:flutter/material.dart';
import 'package:flutter_slidable/flutter_slidable.dart';
import 'package:get/get.dart';
import 'package:cabbbage/theme/app_colors.dart';
import 'package:cabbbage/theme/glass.dart';

/// 待办：添加 / 点击文字编辑 / 勾选完成 / 左滑删除（二次确认）。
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
      final arg = Get.arguments;
      if (arg is Note && (arg.cabId == 0 || arg.cabId == 1)) {
        // 从全局搜索跳转过来：直接打开对应待办的编辑弹窗
        _showEditor(context, note: arg);
        return;
      }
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
    final text = await showTodoEditorDialog(
      context,
      initialText: note?.text ?? '',
      isEdit: note != null,
    );
    if (text == null || !mounted) return;
    final db = Get.find<Database>();
    if (note == null) {
      db.addNote(text, cabId: 0);
    } else {
      db.updateNote(note.id, text);
    }
  }

  Future<void> _confirmDelete(BuildContext context, Note todo) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => GlassAlertDialog(
        title: const Text('删除待办'),
        content: Text('确定删除「${todo.text}」吗？'),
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
    if (ok == true) {
      Get.find<Database>().deleteNote(todo.id);
      _snack('已删除', '待办已删除');
    }
  }

  /// 长按待办弹出操作面板：给「左滑删除」提供无手势的替代入口（读屏 / 误触友好）。
  Future<void> _showTodoActions(BuildContext context, Note todo) async {
    await showGlassSheet<void>(
      context: context,
      padding: const EdgeInsets.fromLTRB(20, 18, 20, 18),
      builder: (ctx) => Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            todo.text,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 13, color: appSub(context)),
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: MyButton(
                  text: '编辑',
                  onPressed: () {
                    Navigator.pop(ctx);
                    _showEditor(context, note: todo);
                  },
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: MyButton(
                  text: '删除',
                  textColor: appDanger(context),
                  onPressed: () {
                    Navigator.pop(ctx);
                    _confirmDelete(context, todo);
                  },
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: const MyAppBar(title: '待办'),
      body: GetBuilder<Database>(
        builder: (db) {
          final list = db.todos;
          return EmptyListView(
            items: db.todos,
            onPressed: () => _showEditor(context),
            // 滚动到列表底部自动加载下一页待办
            child: MyAutoLoadMore(
              hasMore: db.hasMoreTodos,
              onLoadMore: db.loadMoreTodos,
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
                          CustomSlidableAction(
                            onPressed: (_) => _confirmDelete(context, todo),
                            backgroundColor: kAccentRed.fill(context),
                            foregroundColor: kAccentRed.on(context),
                            borderRadius: BorderRadius.circular(14),
                            padding: const EdgeInsets.symmetric(horizontal: 6),
                            // 图标和文字一行显示
                            child: const Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(Icons.close_rounded, size: 16),
                                SizedBox(width: 3),
                                Text(
                                  '删除',
                                  style: TextStyle(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      child: GestureDetector(
                        onLongPress: () => _showTodoActions(context, todo),
                        // 平铺样式：不用液态玻璃着色器与描边，只保留半透明底色
                        child: Container(
                          padding: const EdgeInsets.fromLTRB(8, 6, 12, 6),
                          decoration: BoxDecoration(
                            color: glassFlatFill(context),
                            borderRadius: BorderRadius.circular(16),
                          ),
                          child: MyCheckbox(
                            taskCompleted: completed,
                            noteId: todo.id,
                            text: todo.text,
                            fullText: true,
                            onTap: () => _showEditor(context, note: todo),
                          ),
                        ),
                      ),
                    ),
                  );
                },
              ),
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