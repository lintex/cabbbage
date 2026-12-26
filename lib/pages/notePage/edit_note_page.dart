import 'dart:async';

import 'package:cabbbage/components/my_quote_footer.dart';
import 'package:cabbbage/models/database.dart';
import 'package:cabbbage/models/note.dart';
import 'package:cabbbage/pages/notePage/note_editor.dart';
import 'package:clipboard/clipboard.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:cabbbage/theme/glass.dart';

/// 编辑笔记：所见即所得富文本编辑 + 300ms 防抖自动保存
/// + 菜单（置顶/喜欢/分享/复制/保存/删除/转换类型）。
class EditNotePage extends StatefulWidget {
  const EditNotePage({super.key});

  @override
  State<EditNotePage> createState() => _EditNotePageState();
}

class _EditNotePageState extends State<EditNotePage> {
  final Database ndb = Get.find<Database>();
  late final Note _note;
  late final NoteEditingController _controller;
  Timer? _debounce;
  String _savedText = '';
  String _saveState = '已保存';
  int _cabId = 250;
  bool _isLiked = false;

  @override
  void initState() {
    super.initState();
    _note = Get.arguments as Note;
    _cabId = _note.cabId;
    _isLiked = _note.isLiked;
    _controller = NoteEditingController(text: _note.text);
    _savedText = _note.text;
    _controller.addListener(_onChanged);
  }

  @override
  void dispose() {
    _debounce?.cancel();
    // 离开页面时兜底落盘，避免刚输入不到 300ms 的内容丢失
    final text = _controller.text;
    if (text != _savedText) {
      _savedText = text;
      ndb.updateNote(_note.id, text);
    }
    _controller.removeListener(_onChanged);
    _controller.dispose();
    super.dispose();
  }

  void _onChanged() {
    if (_controller.text == _savedText) return;
    if (_saveState != '保存中…') {
      setState(() => _saveState = '保存中…');
    }
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 300), _flush);
  }

  Future<void> _flush() async {
    _debounce?.cancel();
    final text = _controller.text;
    if (text == _savedText) {
      if (mounted && _saveState != '已保存') {
        setState(() => _saveState = '已保存');
      }
      return;
    }
    _savedText = text;
    await ndb.updateNote(_note.id, text);
    if (!mounted) return;
    setState(() => _saveState = _controller.text == _savedText ? '已保存' : '保存中…');
  }

  void _snack(String msg) {
    Get.snackbar('成功', msg,
        duration: const Duration(seconds: 1),
        snackPosition: SnackPosition.BOTTOM);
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
      builder: (ctx) => GlassAlertDialog(
        title: const Text('删除笔记'),
        content: const Text('删除后无法恢复，确定删除吗？'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('取消'),
          ),
          TextButton(
            style: TextButton.styleFrom(foregroundColor: kNoteRed),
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

  List<Widget> _statusPills() {
    final pills = <Widget>[];
    if (_cabId == 255) {
      pills.add(const NoteStatusPill(
        text: '置顶',
        color: kNoteAccent,
        icon: Icons.push_pin_rounded,
      ));
    }
    if (_isLiked) {
      pills.add(const NoteStatusPill(
        text: '喜欢',
        color: kNoteRose,
        icon: Icons.favorite_rounded,
      ));
    }
    if (_cabId == 0 || _cabId == 1) {
      pills.add(const NoteStatusPill(
        text: '待办',
        color: kNoteBlue,
        icon: Icons.check_box_rounded,
      ));
    } else if (_cabId == 10) {
      pills.add(const NoteStatusPill(
        text: '草稿',
        color: kNoteAmber,
        icon: Icons.edit_note_rounded,
      ));
    }
    return pills;
  }

  PopupMenuItem<String> _menuItem({
    required String value,
    required IconData icon,
    required String label,
    bool enabled = true,
    Color? color,
  }) {
    final fg = enabled ? (color ?? noteInk(context)) : noteSub(context);
    return PopupMenuItem<String>(
      value: value,
      enabled: enabled,
      child: Row(
        children: [
          Icon(icon, size: 18, color: fg),
          const SizedBox(width: 8),
          Text(label, style: TextStyle(fontSize: 14, color: fg)),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final menuShape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(12),
    );
    return Scaffold(
      appBar: GlassBar(
        title: const Text('修改笔记', style: TextStyle(fontSize: 18)),
        centerTitle: true,
        leading: IconButton(
          tooltip: '保存并返回',
          onPressed: _saveAndBack,
          icon: const Icon(Icons.arrow_back_ios_new_rounded, size: 21),
        ),
        actions: [
          PopupMenuButton<String>(
            tooltip: '转换类型',
            icon: const Icon(Icons.swap_horiz_rounded, size: 23),
            color: scheme.primary,
            shape: menuShape,
            itemBuilder: (BuildContext context) {
              return [
                _menuItem(
                  value: 'toNote',
                  icon: Icons.description_rounded,
                  label: '转成笔记',
                  enabled: _cabId != 250 && _cabId != 255,
                ),
                _menuItem(
                  value: 'toTodo',
                  icon: Icons.check_box_rounded,
                  label: '转成待办',
                  enabled: _cabId != 0 && _cabId != 1,
                ),
                _menuItem(
                  value: 'toDraft',
                  icon: Icons.edit_note_rounded,
                  label: '转成草稿',
                  enabled: _cabId != 10,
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
            tooltip: '更多',
            icon: const Icon(Icons.more_horiz_rounded, size: 24),
            color: scheme.primary,
            shape: menuShape,
            itemBuilder: (BuildContext context) {
              return [
                _menuItem(
                  value: 'top',
                  icon: _cabId == 255
                      ? Icons.push_pin_rounded
                      : Icons.push_pin_outlined,
                  label: _cabId == 255 ? '取消置顶' : '置顶',
                ),
                _menuItem(
                  value: 'like',
                  icon: _isLiked
                      ? Icons.favorite_rounded
                      : Icons.favorite_border_rounded,
                  label: _isLiked ? '取消喜欢' : '标记喜欢',
                  color: _isLiked ? kNoteRose : null,
                ),
                _menuItem(
                  value: 'share',
                  icon: Icons.share_rounded,
                  label: '分享',
                ),
                _menuItem(
                  value: 'copy',
                  icon: Icons.copy_rounded,
                  label: '复制内容',
                ),
                _menuItem(
                  value: 'save',
                  icon: Icons.save_rounded,
                  label: '保存',
                ),
                _menuItem(
                  value: 'delete',
                  icon: Icons.delete_rounded,
                  label: '删除',
                  color: kNoteRed,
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
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: Center(child: NoteSavePill(onPressed: _saveAndBack)),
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
                    controller: _controller,
                    hint: '现在的想法是...',
                    autofocus: true,
                    minLines: 15,
                    statusPills: _statusPills(),
                    saveState: _saveState,
                  ),
                  // 随机语录：页面内容最后一项，随页面滚动
                  const MyQuoteFooter(padding: EdgeInsets.fromLTRB(18, 18, 18, 8)),
                ],
              ),
            ),
          ),
          // 底部固定格式工具栏，随键盘上浮
          NoteFormatBar(controller: _controller),
        ],
      ),
    );
  }
}