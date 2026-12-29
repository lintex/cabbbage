import 'dart:async';

import 'package:cabbbage/components/my_quote_footer.dart';
import 'package:cabbbage/components/note_image.dart';
import 'package:cabbbage/components/record_time_sheet.dart';
import 'package:cabbbage/models/database.dart';
import 'package:cabbbage/models/note.dart';
import 'package:cabbbage/pages/notePage/note_editor.dart';
import 'package:cabbbage/theme/app_colors.dart';
import 'package:cabbbage/tools/tools.dart';
import 'package:clipboard/clipboard.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:image_picker/image_picker.dart';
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
  List<String> _images = [];
  List<String> _savedImages = [];
  String _saveState = '已保存';
  int _cabId = 250;
  bool _isLiked = false;
  bool _picking = false;
  late DateTime _createdAt;

  /// 打开页面时没有拿到有效的笔记参数：提示并自动返回，避免类型转换崩溃
  bool _invalidArgument = false;

  @override
  void initState() {
    super.initState();
    final arg = Get.arguments;
    if (arg is! Note) {
      _invalidArgument = true;
      _note = Note()
        ..text = ''
        ..cabId = 250;
      _controller = NoteEditingController(text: '');
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        Get.snackbar('提示', '这条笔记已不存在或已被删除',
            duration: const Duration(seconds: 1),
            snackPosition: SnackPosition.BOTTOM);
        Navigator.of(context).maybePop();
      });
      return;
    }
    _note = arg;
    _cabId = _note.cabId;
    _isLiked = _note.isLiked;
    _createdAt = _note.createdTime ?? DateTime.now();
    _controller = NoteEditingController(text: _note.text);
    _savedText = _note.text;
    _images = List<String>.from(_note.images);
    _savedImages = List<String>.from(_note.images);
    _controller.addListener(_onChanged);
  }

  @override
  void dispose() {
    _debounce?.cancel();
    // 离开页面时兜底落盘，避免刚输入不到 300ms 的内容丢失
    if (!_invalidArgument) {
      final text = _controller.text;
      if (text != _savedText || !_sameImages(_images, _savedImages)) {
        _savedText = text;
        _savedImages = List<String>.from(_images);
        ndb.updateNote(_note.id, text, images: _images).catchError((Object e) {
          debugPrint('[笔记] 离开页面兜底保存失败：$e');
        });
      }
    }
    _controller.removeListener(_onChanged);
    _controller.dispose();
    super.dispose();
  }

  static bool _sameImages(List<String> a, List<String> b) {
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (a[i] != b[i]) return false;
    }
    return true;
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
    final images = List<String>.from(_images);
    if (text == _savedText && _sameImages(images, _savedImages)) {
      if (mounted && _saveState != '已保存') {
        setState(() => _saveState = '已保存');
      }
      return;
    }
    _savedText = text;
    _savedImages = images;
    await ndb.updateNote(_note.id, text, images: images);
    if (!mounted) return;
    setState(() => _saveState =
        (_controller.text == _savedText && _sameImages(_images, _savedImages))
            ? '已保存'
            : '保存中…');
  }

  Future<void> _pickImages() async {
    if (_picking) return;
    _picking = true;
    try {
      final picked = await ImagePicker().pickMultiImage();
      if (picked.isEmpty) return;
      final added = <String>[];
      for (final p in picked) {
        added.add(await Tools.savePickedImageToAppDir(p.path));
      }
      if (!mounted) return;
      setState(() {
        _images.addAll(added);
        _saveState = '保存中…';
      });
      await _flush();
    } catch (e) {
      if (!mounted) return;
      Get.snackbar('失败', '图片添加失败：$e',
          duration: const Duration(seconds: 2),
          snackPosition: SnackPosition.BOTTOM);
    } finally {
      _picking = false;
    }
  }

  Future<void> _removeImage(int index) async {
    if (index < 0 || index >= _images.length) return;
    setState(() {
      _images.removeAt(index);
      _saveState = '保存中…';
    });
    await _flush();
  }

  void _previewImage(int index) {
    showNoteImageViewer(context, _images, initialIndex: index);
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
      ..createdTime = _createdAt
      ..lastEditedTime = _note.lastEditedTime
      ..cabId = _cabId
      ..isLiked = _isLiked
      ..images = List<String>.from(_images);
    Get.toNamed('/shareNote', arguments: current);
  }

  /// 修改日记的记录时间（日期 + 时分），确认后立即写入数据库
  Future<void> _pickRecordTime() async {
    final picked = await showRecordTimeSheet(
      context,
      initial: _createdAt,
      title: '修改记录时间',
    );
    if (picked == null || !mounted) return;
    if (picked == _createdAt) return;
    setState(() => _createdAt = picked);
    await ndb.updateNoteCreatedTime(_note.id, picked);
    if (!mounted) return;
    _snack('记录时间已修改');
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
            style: TextButton.styleFrom(foregroundColor: kNoteRed.ink(context)),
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
        accent: kNoteAccent,
        icon: Icons.push_pin_rounded,
      ));
    }
    if (_isLiked) {
      pills.add(const NoteStatusPill(
        text: '喜欢',
        accent: kNoteRose,
        icon: Icons.favorite_rounded,
      ));
    }
    if (_cabId == 0 || _cabId == 1) {
      pills.add(const NoteStatusPill(
        text: '待办',
        accent: kNoteBlue,
        icon: Icons.check_box_rounded,
      ));
    } else if (_cabId == 10) {
      pills.add(const NoteStatusPill(
        text: '日记',
        accent: kNoteAmber,
        icon: Icons.description_outlined,
      ));
    }
    return pills;
  }

  /// 日记记录时间条：点击可修改记录日期 / 时间
  Widget _recordTimeBar(BuildContext context) {
    final accent = kAccentAmber.ink(context);
    final dateText =
        '${_createdAt.year}年${_createdAt.month}月${_createdAt.day}日 ${Tools.fmtTime(_createdAt)}';
    return Semantics(
      button: true,
      label: '修改记录时间 $dateText',
      excludeSemantics: true,
      child: Material(
        color: kAccentAmber.tint(context, lightAlpha: 0.10, darkAlpha: 0.18),
        borderRadius: BorderRadius.circular(14),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: _pickRecordTime,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            child: Row(
              children: [
                Icon(Icons.schedule_rounded, size: 16, color: accent),
                const SizedBox(width: 6),
                Text(
                  '记录时间',
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                    color: noteInk(context),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    dateText,
                    textAlign: TextAlign.right,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                      color: accent,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ),
                const SizedBox(width: 2),
                Icon(Icons.chevron_right_rounded,
                    size: 18, color: noteSub(context)),
              ],
            ),
          ),
        ),
      ),
    );
  }

  PopupMenuItem<String> _menuItem({
    required String value,
    required IconData icon,
    required String label,
    bool enabled = true,
    AppAccent? accent,
  }) {
    final fg = enabled ? (accent?.ink(context) ?? noteInk(context)) : noteSub(context);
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
    if (_invalidArgument) {
      return const Scaffold(body: SizedBox.shrink());
    }
    final scheme = Theme.of(context).colorScheme;
    final menuShape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(12),
    );
    return Scaffold(
      appBar: GlassBar(
        title: const Text('修改笔记', style: TextStyle(fontSize: 18)),
        centerTitle: true,
        leading: GlassBackButton(tooltip: '保存并返回', onPressed: _saveAndBack),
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
                  icon: Icons.description_outlined,
                  label: '转成日记',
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
                _convert(10, '已经转成日记！');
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
                  accent: _isLiked ? kNoteRose : null,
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
                  icon: Icons.close_rounded,
                  label: '删除',
                  accent: kNoteRed,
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
                  if (_cabId == 10) ...[
                    _recordTimeBar(context),
                    const SizedBox(height: 10),
                  ],
                  NoteEditorCard(
                    controller: _controller,
                    autofocus: true,
                    minLines: 15,
                    statusPills: _statusPills(),
                    saveState: _saveState,
                    images: _images,
                    onRemoveImage: _removeImage,
                    onTapImage: _previewImage,
                  ),
                  // 随机语录：页面内容最后一项，随页面滚动
                  const MyQuoteFooter(padding: EdgeInsets.fromLTRB(18, 18, 18, 8)),
                ],
              ),
            ),
          ),
          // 底部固定格式工具栏，随键盘上浮
          NoteFormatBar(
            controller: _controller,
            onPickImage: _pickImages,
          ),
        ],
      ),
    );
  }
}