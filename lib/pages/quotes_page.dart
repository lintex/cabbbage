import 'package:cabbbage/components/my_app_bar.dart';
import 'package:cabbbage/components/my_input_field.dart';
import 'package:cabbbage/controllers/quote_controller.dart';
import 'package:cabbbage/tools/tools.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';

/// 小西语录管理：增删 + 随机展示（首页底部 MyFooter 会随机取一条）。
class QuotesPage extends StatefulWidget {
  const QuotesPage({super.key});

  @override
  State<QuotesPage> createState() => _QuotesPageState();
}

class _QuotesPageState extends State<QuotesPage> {
  final QuoteController c = Get.find<QuoteController>();
  final TextEditingController _input = TextEditingController();

  @override
  void dispose() {
    _input.dispose();
    super.dispose();
  }

  void _add() {
    final text = _input.text.trim();
    if (text.isEmpty) {
      Get.snackbar('提示', '请输入语录内容',
          duration: const Duration(seconds: 1),
          snackPosition: SnackPosition.BOTTOM);
      return;
    }
    c.add(text);
    _input.clear();
    FocusScope.of(context).unfocus();
    Get.snackbar('已保存', '新语录已加入',
        duration: const Duration(seconds: 1),
        snackPosition: SnackPosition.BOTTOM);
  }

  Future<void> _confirmDelete(QuoteRecord rec) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('删除语录'),
        content: Text('确定删除「${rec.text}」吗？'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('取消')),
          TextButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('删除')),
        ],
      ),
    );
    if (ok == true) c.delete(rec.id);
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final accent = Theme.of(context).focusColor;
    return Scaffold(
      appBar: const MyAppBar(title: '小西语录'),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(18, 8, 12, 4),
            child: Row(
              children: [
                Expanded(
                  child: MyInputField(
                    controller: _input,
                    hint: '写下一句想对自己说的话…',
                  ),
                ),
                IconButton(
                  onPressed: _add,
                  icon: Icon(Icons.send_rounded, color: accent),
                  tooltip: '添加语录',
                ),
              ],
            ),
          ),
          Expanded(
            child: Obx(() {
              final list = c.quotes;
              if (list.isEmpty) {
                return Center(
                  child: Text('还没有语录，添加第一条吧',
                      style: TextStyle(fontSize: 13, color: scheme.tertiary)),
                );
              }
              return ListView.builder(
                padding: const EdgeInsets.only(top: 6, bottom: 40),
                itemCount: list.length,
                itemBuilder: (context, index) {
                  final rec = list[index];
                  return Container(
                    margin: const EdgeInsets.fromLTRB(18, 6, 18, 6),
                    padding: const EdgeInsets.fromLTRB(14, 10, 6, 10),
                    decoration: BoxDecoration(
                      color: scheme.primary,
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                rec.text,
                                style: TextStyle(
                                  fontSize: 15,
                                  height: 1.45,
                                  color: scheme.inversePrimary,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                Tools.fmtMD(rec.date),
                                style: TextStyle(
                                    fontSize: 11, color: scheme.tertiary),
                              ),
                            ],
                          ),
                        ),
                        IconButton(
                          visualDensity: VisualDensity.compact,
                          icon: const Icon(Icons.delete_outline, size: 20),
                          onPressed: () => _confirmDelete(rec),
                        ),
                      ],
                    ),
                  );
                },
              );
            }),
          ),
        ],
      ),
    );
  }
}
