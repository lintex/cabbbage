import 'dart:async';

import 'package:cabbbage/components/my_quote_footer.dart';
import 'package:cabbbage/components/my_input_field.dart';
import 'package:cabbbage/models/database.dart';
import 'package:cabbbage/models/note.dart';
import 'package:clipboard/clipboard.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';

/// 编辑笔记：局部 controller + 600ms 防抖自动保存 + 菜单（置顶/复制/保存/删除/转换类型）。
class EditNotePage extends StatefulWidget {
  const EditNotePage({super.key});

  @override
  State<EditNotePage> createState() => _EditNotePageState();
}

class _EditNotePageState extends State<EditNotePage> {
  final Database ndb = Get.find<Database>();
  late final Note _note;
  late final TextEditingController _controller;
  Timer? _debounce;
  String _savedText = '';
  int _cabId = 250;
  bool _isLiked = false;

  @override
  void initState() {
    super.initState();
    _note = Get.arguments as Note;
    _cabId = _note.cabId;
    _isLiked = _note.isLiked;
    _controller = TextEditingController(text: _note.text);
    _savedText = _note.text;
    _controller.addListener(_onChanged);
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _controller.removeListener(_onChanged);
    _controller.dispose();
    super.dispose();
  }

  void _onChanged() {
    if (_controller.text == _savedText) return;
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 300), _flush);
  }

  Future<void> _flush() async {
    _debounce?.cancel();
    final text = _controller.text;
    if (text == _savedText) return;
    _savedText = text;
    await ndb.updateNote(_note.id, text);
  }

  void _snack(String msg) {
    Get.snackbar('成功', msg,
        duration: const Duration(seconds: 1),
        snackPosition: SnackPosition.BOTTOM);
  }

  void _wrapSelection(String left, String right) {
    final text = _controller.text;
    final sel = _controller.selection;
    var start = sel.start < 0 ? text.length : sel.start;
    var end = sel.end < 0 ? text.length : sel.end;
    if (start > end) {
      final t = start;
      start = end;
      end = t;
    }
    final selected = text.substring(start, end);
    final newText = text.replaceRange(start, end, '$left$selected$right');
    _controller.value = TextEditingValue(
      text: newText,
      selection: TextSelection.collapsed(
          offset: start + left.length + selected.length),
    );
  }

  Future<void> _pasteAtCursor() async {
    final value = await FlutterClipboard.paste();
    if (value.isEmpty) return;
    final text = _controller.text;
    final sel = _controller.selection;
    final start = sel.start < 0 ? text.length : sel.start;
    final end = sel.end < 0 ? text.length : sel.end;
    final newText = text.replaceRange(start, end, value);
    _controller.value = TextEditingValue(
      text: newText,
      selection: TextSelection.collapsed(offset: start + value.length),
    );
  }

  Future<void> _convert(int newCabId, String message) async {
    await _flush();
    await ndb.changeCabId(_note.id, newCabId);
    _snack(message);
    if (mounted) Navigator.of(context).pop();
  }

  Future<void> _toggleTop() async {
    await _flush();
    if (_cabId == 255) {
      await ndb.cancelTopNote(_note.id);
      if (mounted) setState(() => _cabId = 250);
      _snack('已取消置顶');
    } else {
      await ndb.setTopNote(_note.id);
      if (mounted) setState(() => _cabId = 255);
      _snack('笔记置顶成功！');
    }
  }

  Future<void> _toggleLike() async {
    await _flush();
    final liked = await ndb.toggleLikeNote(_note.id);
    if (mounted) setState(() => _isLiked = liked);
    _snack(liked ? '已标记喜欢' : '已取消喜欢');
  }

  Future<void> _shareContent() async {
    await _flush();
    final current = Note()
      ..text = _controller.text
      ..createdTime = _note.createdTime
      ..lastEditedTime = _note.lastEditedTime
      ..cabId = _cabId
      ..isLiked = _isLiked;
    Get.toNamed('/shareNote', arguments: current);
  }

  Future<void> _copyContent() async {
    await FlutterClipboard.copy(_controller.text);
    _snack('笔记内容已复制到剪贴板！');
  }

  Future<void> _saveAndBack() async {
    await _flush();
    if (mounted) Navigator.of(context).pop();
  }

  Future<void> _confirmDelete() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('删除笔记'),
        content: const Text('删除后无法恢复，确定删除吗？'),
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
    if (ok != true) return;
    _debounce?.cancel();
    await ndb.deleteNote(_note.id);
    if (mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(
        title: const Text('修改笔记', style: TextStyle(fontSize: 18)),
        centerTitle: true,
        leading: IconButton(
          onPressed: _saveAndBack,
          icon: const Icon(Icons.arrow_back_ios_new_rounded, size: 25),
        ),
        actions: [
          PopupMenuButton<String>(
            icon: const Icon(CupertinoIcons.arrow_2_squarepath, size: 24),
            color: scheme.primary,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
            ),
            itemBuilder: (BuildContext context) {
              return [
                PopupMenuItem(
                  enabled: _cabId != 250 && _cabId != 255,
                  value: 'toNote',
                  child: const Row(
                    children: [
                      Icon(CupertinoIcons.doc, size: 18),
                      SizedBox(width: 5),
                      Text('转成笔记'),
                    ],
                  ),
                ),
                PopupMenuItem(
                  enabled: _cabId != 0 && _cabId != 1,
                  value: 'toTodo',
                  child: const Row(
                    children: [
                      Icon(Icons.check_box_outlined, size: 18),
                      SizedBox(width: 5),
                      Text('转成待办'),
                    ],
                  ),
                ),
                PopupMenuItem(
                  enabled: _cabId != 10,
                  value: 'toDraft',
                  child: const Row(
                    children: [
                      Icon(CupertinoIcons.scribble, size: 18),
                      SizedBox(width: 5),
                      Text('转成草稿'),
                    ],
                  ),
                ),
              ];
            },
            onSelected: (value) {
              if (value == 'toTodo') {
                _convert(0, '已经转成待办！');
              } else if (value == 'toNote') {
                _convert(250, '已经转成笔记！');
              } else if (value == 'toDraft') {
                _convert(10, '已经转成草稿！');
              }
            },
          ),
          PopupMenuButton<String>(
            icon: const Icon(Icons.more_vert, size: 25),
            color: scheme.primary,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
            ),
            itemBuilder: (BuildContext context) {
              return [
                PopupMenuItem(
                  value: 'top',
                  child: Row(
                    children: [
                      Icon(
                          _cabId == 255
                              ? Icons.get_app_rounded
                              : Icons.publish_rounded,
                          size: 18),
                      const SizedBox(width: 5),
                      Text(_cabId == 255 ? '取消置顶' : '置顶'),
                    ],
                  ),
                ),
                PopupMenuItem(
                  value: 'like',
                  child: Row(
                    children: [
                      Icon(
                        _isLiked
                            ? Icons.favorite_rounded
                            : Icons.favorite_border_rounded,
                        size: 18,
                        color: _isLiked ? Colors.red.shade300 : null,
                      ),
                      const SizedBox(width: 5),
                      Text(_isLiked ? '取消喜欢' : '标记喜欢'),
                    ],
                  ),
                ),
                const PopupMenuItem(
                  value: 'share',
                  child: Row(
                    children: [
                      Icon(Icons.share_rounded, size: 18),
                      SizedBox(width: 5),
                      Text('分享'),
                    ],
                  ),
                ),
                const PopupMenuItem(
                  value: 'copy',
                  child: Row(
                    children: [
                      Icon(Icons.copy_rounded, size: 18),
                      SizedBox(width: 5),
                      Text('复制内容'),
                    ],
                  ),
                ),
                const PopupMenuItem(
                  value: 'save',
                  child: Row(
                    children: [
                      Icon(Icons.save_rounded, size: 18),
                      SizedBox(width: 5),
                      Text('保存'),
                    ],
                  ),
                ),
                const PopupMenuItem(
                  value: 'delete',
                  child: Row(
                    children: [
                      Icon(Icons.delete_rounded, size: 18),
                      SizedBox(width: 5),
                      Text('删除'),
                    ],
                  ),
                ),
              ];
            },
            onSelected: (value) {
              if (value == 'top') {
                _toggleTop();
              } else if (value == 'like') {
                _toggleLike();
              } else if (value == 'share') {
                _shareContent();
              } else if (value == 'copy') {
                _copyContent();
              } else if (value == 'save') {
                _saveAndBack();
              } else if (value == 'delete') {
                _confirmDelete();
              }
            },
          ),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(15, 10, 15, 20),
        child: Column(
          children: [
            MyInputField(
              controller: _controller,
              hint: '现在的想法是...',
              maxLines: 12,
              autofocus: true,
            ),
            const SizedBox(height: 2),
            Row(
              children: [
                IconButton(
                  tooltip: '加粗',
                  onPressed: () => _wrapSelection('**', '**'),
                  icon: const Icon(Icons.format_bold),
                ),
                IconButton(
                  tooltip: '行内代码',
                  onPressed: () => _wrapSelection('`', '`'),
                  icon: const Icon(Icons.code),
                ),
                IconButton(
                  tooltip: '引用',
                  onPressed: () => _wrapSelection('> ', ''),
                  icon: const Icon(Icons.format_quote_rounded),
                ),
                IconButton(
                  tooltip: '粘贴',
                  onPressed: _pasteAtCursor,
                  icon: const Icon(Icons.paste_rounded),
                ),
              ],
            ),
            // 随机语录：页面内容最后一项，随页面滚动
            const MyQuoteFooter(),
          ],
        ),
      ),
    );
  }
}
