import 'package:cabbbage/components/my_quote_footer.dart';
import 'package:cabbbage/components/my_input_field.dart';
import 'package:cabbbage/controllers/kit_controller.dart';
import 'package:cabbbage/models/kit_data.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';

/// 参赛物品清单：6 大分类默认种子，支持勾选、增删改、上下移、全部取消、恢复默认。
class CheckListPage extends StatefulWidget {
  const CheckListPage({super.key});

  @override
  State<CheckListPage> createState() => _CheckListPageState();
}

class _CheckListPageState extends State<CheckListPage> {
  final KitController c = Get.find<KitController>();
  bool _editing = false;

  Future<void> _showAddItemDialog({int? presetPanel}) async {
    final nameCtl = TextEditingController();
    var selectedPanel = presetPanel ?? 0;
    if (selectedPanel < 0 || selectedPanel >= c.panels.length) selectedPanel = 0;

    await showDialog<void>(
      context: context,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setLocalState) {
            final scheme = Theme.of(ctx).colorScheme;
            return AlertDialog(
              title: const Text('添加物品'),
              content: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10),
                    decoration: BoxDecoration(
                      color: scheme.surface,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: scheme.outline),
                    ),
                    child: DropdownButtonHideUnderline(
                      child: DropdownButton<int>(
                        value: selectedPanel,
                        isExpanded: true,
                        dropdownColor: scheme.surface,
                        style:
                            TextStyle(color: scheme.inversePrimary, fontSize: 14),
                        items: [
                          for (var i = 0; i < c.panels.length; i++)
                            DropdownMenuItem<int>(
                              value: i,
                              child: Text(
                                c.panels[i].title,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                        ],
                        onChanged: (v) {
                          if (v != null) setLocalState(() => selectedPanel = v);
                        },
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  MyInputField(
                    controller: nameCtl,
                    hint: '物品名称，如：能量胶',
                    autofocus: true,
                  ),
                ],
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(ctx),
                  child: const Text('取消'),
                ),
                TextButton(
                  onPressed: () {
                    final text = nameCtl.text.trim();
                    if (text.isEmpty) {
                      Get.snackbar('提示', '请输入物品名称',
                          duration: const Duration(seconds: 1),
                          snackPosition: SnackPosition.BOTTOM);
                      return;
                    }
                    c.addItem(selectedPanel, text);
                    Navigator.pop(ctx);
                  },
                  child: const Text('添加'),
                ),
              ],
            );
          },
        );
      },
    );
    nameCtl.dispose();
  }

  Future<void> _showEditItemDialog(int p, int i, KitItem item) async {
    final nameCtl = TextEditingController(text: item.name);
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('修改物品'),
        content: MyInputField(
          controller: nameCtl,
          hint: '物品名称',
          autofocus: true,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('取消'),
          ),
          TextButton(
            onPressed: () {
              final text = nameCtl.text.trim();
              if (text.isEmpty) return;
              c.updateItem(p, i, text);
              Navigator.pop(ctx);
            },
            child: const Text('保存'),
          ),
        ],
      ),
    );
    nameCtl.dispose();
  }

  Future<void> _confirmDeleteItem(int p, int i, KitItem item) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('删除物品'),
        content: Text('确定删除「${item.name}」吗？'),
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
    if (ok == true) c.deleteItem(p, i);
  }

  Future<void> _confirmClearAll() async {
    final done = c.totalChecked;
    if (done == 0) {
      Get.snackbar('提示', '当前没有勾选的物品',
          duration: const Duration(seconds: 1),
          snackPosition: SnackPosition.BOTTOM);
      return;
    }
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('取消全部勾选'),
        content: Text('将把已勾选的 $done 个物品全部恢复为未准备状态，确定吗？'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('取消')),
          TextButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('确定')),
        ],
      ),
    );
    if (ok == true) c.clearAllChecked();
  }

  Future<void> _confirmReset() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('恢复默认清单'),
        content: const Text('将清空当前所有修改，恢复为系统默认清单，确定吗？'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('取消')),
          TextButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('恢复')),
        ],
      ),
    );
    if (ok == true) c.resetDefault();
  }

  Widget _smallIcon({
    required IconData icon,
    required VoidCallback onPressed,
    Color? color,
  }) {
    return IconButton(
      onPressed: onPressed,
      icon: Icon(icon, size: 18, color: color),
      padding: EdgeInsets.zero,
      constraints: const BoxConstraints(minWidth: 30, minHeight: 30),
      visualDensity: VisualDensity.compact,
    );
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(
        title: const Text('参赛清单', style: TextStyle(fontSize: 18)),
        centerTitle: true,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new_rounded),
          onPressed: () => Navigator.of(context).maybePop(),
        ),
        actions: [
          IconButton(
            tooltip: _editing ? '完成编辑' : '编辑清单',
            icon: Icon(
              _editing ? Icons.done_rounded : Icons.edit_outlined,
              color: _editing ? Theme.of(context).focusColor : null,
            ),
            onPressed: () => setState(() => _editing = !_editing),
          ),
          IconButton(
            tooltip: '添加物品',
            icon: const Icon(Icons.add),
            onPressed: () => _showAddItemDialog(),
          ),
        ],
      ),
      body: Obx(() {
        final panels = c.panels;
        return Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 12, 0),
              child: Row(
                children: [
                  Text(
                    '已准备 ${c.totalChecked} / ${c.totalItems}',
                    style: const TextStyle(
                        fontSize: 15, fontWeight: FontWeight.bold),
                  ),
                  const Spacer(),
                  TextButton(
                    onPressed: _confirmClearAll,
                    child: const Text('全部取消'),
                  ),
                  TextButton(
                    onPressed: _confirmReset,
                    child: const Text('恢复默认'),
                  ),
                ],
              ),
            ),
            Expanded(
              child: ListView.builder(
                padding: const EdgeInsets.only(top: 4, bottom: 40),
                itemCount: panels.length + 1,
                itemBuilder: (context, p) {
                  // 最后一项：随机语录，随列表一起滚动
                  if (p == panels.length) {
                    return const MyQuoteFooter();
                  }
                  final panel = panels[p];
                  return Container(
                    margin: const EdgeInsets.fromLTRB(18, 6, 18, 6),
                    padding: const EdgeInsets.fromLTRB(10, 6, 10, 10),
                    decoration: BoxDecoration(
                      color: scheme.primary,
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Column(
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: GestureDetector(
                                behavior: HitTestBehavior.opaque,
                                onTap: () => c.togglePanel(p),
                                child: Padding(
                                  padding: const EdgeInsets.symmetric(vertical: 6),
                                  child: Row(
                                    children: [
                                      Icon(
                                        panel.expanded
                                            ? Icons.expand_less_rounded
                                            : Icons.expand_more_rounded,
                                        size: 22,
                                        color: scheme.tertiary,
                                      ),
                                      const SizedBox(width: 2),
                                      Expanded(
                                        child: Text(
                                          panel.title,
                                          style: TextStyle(
                                            fontSize: 15,
                                            fontWeight: FontWeight.bold,
                                            color: scheme.inversePrimary,
                                          ),
                                        ),
                                      ),
                                      Text(
                                        '${panel.checkedCount}/${panel.items.length}',
                                        style: TextStyle(
                                            fontSize: 12,
                                            color: scheme.tertiary),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                            _smallIcon(
                              icon: Icons.add_circle_outline_rounded,
                              onPressed: () =>
                                  _showAddItemDialog(presetPanel: p),
                              color: scheme.tertiary,
                            ),
                          ],
                        ),
                        if (panel.expanded)
                          if (panel.items.isEmpty)
                            Padding(
                              padding: const EdgeInsets.symmetric(vertical: 8),
                              child: Text('暂无物品，点右上角 + 添加',
                                  style: TextStyle(
                                      fontSize: 12, color: scheme.tertiary)),
                            )
                          else
                            Column(
                              children: List<Widget>.generate(
                                panel.items.length,
                                (i) {
                                  final item = panel.items[i];
                                  return Row(
                                    children: [
                                      SizedBox(
                                        width: 34,
                                        child: Checkbox(
                                          value: item.checked,
                                          activeColor: Colors.lightGreen,
                                          materialTapTargetSize:
                                              MaterialTapTargetSize.shrinkWrap,
                                          visualDensity: VisualDensity.compact,
                                          onChanged: (_) =>
                                              c.toggleItem(p, i),
                                        ),
                                      ),
                                      Expanded(
                                        child: GestureDetector(
                                          behavior: HitTestBehavior.opaque,
                                          onTap: () => c.toggleItem(p, i),
                                          child: Padding(
                                            padding: const EdgeInsets.symmetric(
                                                vertical: 6),
                                            child: Text(
                                              item.name,
                                              style: TextStyle(
                                                fontSize: 14,
                                                color: item.checked
                                                    ? scheme.tertiary
                                                    : scheme.inversePrimary,
                                                decoration: item.checked
                                                    ? TextDecoration.lineThrough
                                                    : TextDecoration.none,
                                              ),
                                            ),
                                          ),
                                        ),
                                      ),
                                      if (_editing) ...[
                                        _smallIcon(
                                          icon: Icons.edit_outlined,
                                          color: scheme.tertiary,
                                          onPressed: () =>
                                              _showEditItemDialog(p, i, item),
                                        ),
                                        _smallIcon(
                                          icon: Icons.arrow_upward_rounded,
                                          color: scheme.tertiary,
                                          onPressed: () =>
                                              c.moveItem(p, i, -1),
                                        ),
                                        _smallIcon(
                                          icon: Icons.arrow_downward_rounded,
                                          color: scheme.tertiary,
                                          onPressed: () =>
                                              c.moveItem(p, i, 1),
                                        ),
                                        _smallIcon(
                                          icon: Icons.delete_outline,
                                          color: scheme.tertiary,
                                          onPressed: () =>
                                              _confirmDeleteItem(p, i, item),
                                        ),
                                      ],
                                    ],
                                  );
                                },
                              ),
                            ),
                      ],
                    ),
                  );
                },
              ),
            ),
          ],
        );
      }),
    );
  }
}
