import 'dart:io';

import 'package:cabbbage/components/my_markdown_text.dart';
import 'package:cabbbage/components/my_quote_footer.dart';
import 'package:cabbbage/components/note_image.dart';
import 'package:cabbbage/models/database.dart';
import 'package:cabbbage/models/note.dart';
import 'package:cabbbage/pages/notePage/note_editor.dart';
import 'package:cabbbage/theme/app_colors.dart';
import 'package:cabbbage/theme/glass.dart';
import 'package:cabbbage/tools/tools.dart';
import 'package:clipboard/clipboard.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';

/// 笔记详情页：只读展示笔记全文 / 图片 / 状态信息，并提供编辑、置顶、喜欢、
/// 分享、复制、转换类型、待办完成、删除等操作。
///
/// 路由参数（`Get.arguments`）支持：
/// - [Note]：笔记对象；
/// - `int`：笔记 id（随机语录等只有 id 的场景）；
/// - `Map`：`{'id': int}` / `{'noteId': int}` / `{'note': Note}`。
class NoteDetailPage extends StatefulWidget {
  const NoteDetailPage({super.key});

  @override
  State<NoteDetailPage> createState() => _NoteDetailPageState();
}

class _NoteDetailPageState extends State<NoteDetailPage> {
  final Database _db = Get.find<Database>();
  int? _noteId;
  Note? _note;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _resolveArgument(Get.arguments);
  }

  int? _parseNoteId(dynamic arg) {
    if (arg is Note) return arg.id;
    if (arg is int) return arg;
    if (arg is Map) {
      final direct = arg['id'] ?? arg['noteId'];
      if (direct is int) return direct;
      final note = arg['note'];
      if (note is Note) return note.id;
    }
    return null;
  }

  Future<void> _resolveArgument(dynamic arg) async {
    final id = _parseNoteId(arg);
    if (id == null || id <= 0) {
      _dismissMissing();
      return;
    }
    _noteId = id;
    // 列表页直接把笔记对象传过来时先立即展示，不用等一次数据库读取；
    // 随后 _reload 仍会从数据库刷新最新内容（例如刚在编辑页改过）。
    final initial = arg is Note
        ? arg
        : (arg is Map && arg['note'] is Note ? arg['note'] as Note : null);
    if (initial != null) {
      _note = initial;
    }
    await _reload();
  }

  Future<void> _reload() async {
    final id = _noteId;
    if (id == null) return;
    Note? fresh;
    try {
      fresh = await Database.isar.notes.get(id);
    } catch (e) {
      debugPrint('[笔记详情] 读取笔记失败：$e');
    }
    if (!mounted) return;
    if (fresh == null) {
      _dismissMissing();
      return;
    }
    setState(() => _note = fresh);
  }

  void _dismissMissing() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      Get.snackbar('提示', '这条笔记已不存在或已被删除',
          duration: const Duration(seconds: 1),
          snackPosition: SnackPosition.BOTTOM);
      Navigator.of(context).maybePop();
    });
  }

  void _snack(String msg) {
    Get.snackbar('成功', msg,
        duration: const Duration(seconds: 1),
        snackPosition: SnackPosition.BOTTOM);
  }

  Future<void> _toggleTop() async {
    final note = _note;
    if (note == null || _busy) return;
    _busy = true;
    try {
      final isTop = note.cabId == 255;
      if (isTop) {
        await _db.cancelTopNote(note.id);
      } else {
        await _db.setTopNote(note.id);
      }
      await _reload();
      if (!mounted) return;
      _snack(isTop ? '已取消置顶' : '笔记置顶成功！');
    } finally {
      _busy = false;
    }
  }

  Future<void> _toggleLike() async {
    final note = _note;
    if (note == null || _busy) return;
    _busy = true;
    try {
      final liked = await _db.toggleLikeNote(note.id);
      await _reload();
      if (!mounted) return;
      _snack(liked ? '已标记喜欢' : '已取消喜欢');
    } finally {
      _busy = false;
    }
  }

  Future<void> _toggleTodoDone() async {
    final note = _note;
    if (note == null || _busy) return;
    if (note.cabId != 0 && note.cabId != 1) return;
    _busy = true;
    try {
      final wasDone = note.cabId == 1;
      await _db.changeCabId(note.id, wasDone ? 0 : 1);
      await _reload();
      if (!mounted) return;
      _snack(wasDone ? '已恢复为未完成' : '待办已完成');
    } finally {
      _busy = false;
    }
  }

  Future<void> _convert(int newCabId, String message) async {
    final note = _note;
    if (note == null || _busy) return;
    if (note.cabId == newCabId) return;
    _busy = true;
    try {
      await _db.changeCabId(note.id, newCabId);
      await _reload();
      if (!mounted) return;
      _snack(message);
    } finally {
      _busy = false;
    }
  }

  Future<void> _edit() async {
    final note = _note;
    if (note == null || _busy) return;
    await Get.toNamed('/editNote', arguments: note);
    if (!mounted) return;
    // 编辑页可能改了内容 / 删除了笔记，回来时从数据库重新读取
    await _reload();
  }

  Future<void> _copyContent() async {
    final note = _note;
    if (note == null) return;
    await FlutterClipboard.copy(note.text);
    if (!mounted) return;
    _snack('笔记内容已复制到剪贴板！');
  }

  void _shareContent() {
    final note = _note;
    if (note == null) return;
    if (note.cabId == 8 || note.text.trim().isEmpty) return;
    Get.toNamed('/shareNote', arguments: note);
  }

  Future<void> _confirmDelete() async {
    final note = _note;
    if (note == null || _busy) return;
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
            style: TextButton.styleFrom(foregroundColor: kNoteRed.ink(ctx)),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('删除'),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    _busy = true;
    try {
      await _db.deleteNote(note.id);
      if (!mounted) return;
      Navigator.of(context).pop();
      _snack('笔记删除成功！');
    } finally {
      _busy = false;
    }
  }

  // ------------------------------------------------------------------ 展示小件

  String _pageTitle(Note note) {
    if (note.cabId == 10) return '日记详情';
    if (note.cabId == 0 || note.cabId == 1) return '待办详情';
    return '笔记详情';
  }

  String _dateTimeText(DateTime d) =>
      '${Tools.fmtYMD(d)} ${Tools.fmtTime(d)}';

  int _charCount(String text) =>
      text.replaceAll(RegExp(r'\s+'), '').runes.length;

  bool _isEdited(Note note) {
    final created = note.createdTime;
    final edited = note.lastEditedTime;
    if (created == null || edited == null) return false;
    return edited.difference(created).abs().inMinutes >= 1;
  }

  AppAccent _typeAccent(Note note) {
    if (note.cabId == 10) return kNoteAmber;
    if (note.cabId == 0 || note.cabId == 1) {
      return note.cabId == 1 ? kNoteGreen : kNoteBlue;
    }
    if (note.cabId == 8) return kNoteBlue;
    return kNoteAccent;
  }

  IconData _typeIcon(Note note) {
    if (note.cabId == 10) return Icons.description_outlined;
    if (note.cabId == 1) return Icons.task_alt_rounded;
    if (note.cabId == 0) return Icons.check_box_outlined;
    if (note.cabId == 8) return Icons.image_outlined;
    return Icons.notes_rounded;
  }

  /// 笔记类型名：与图标一起放在卡片头部，替代原来只靠图标辨认。
  String _typeLabel(Note note) {
    if (note.cabId == 10) return '日记';
    if (note.cabId == 0 || note.cabId == 1) return '待办';
    if (note.cabId == 8) return '图片';
    return '笔记';
  }

  /// 状态标签：只保留「状态类」信息（置顶 / 喜欢 / 已完成 / 图片数）。
  /// 类型由头部类型名表达，字数移到头部右侧的徽章。
  List<Widget> _statusPills(Note note) {
    final pills = <Widget>[];
    if (note.cabId == 255) {
      pills.add(const NoteStatusPill(
        text: '置顶',
        accent: kNoteAccent,
        icon: Icons.push_pin_rounded,
      ));
    }
    if (note.isLiked) {
      pills.add(const NoteStatusPill(
        text: '喜欢',
        accent: kNoteRose,
        icon: Icons.favorite_rounded,
      ));
    }
    if (note.cabId == 1) {
      pills.add(const NoteStatusPill(
        text: '已完成',
        accent: kNoteGreen,
        icon: Icons.task_alt_rounded,
      ));
    }
    if (note.images.isNotEmpty) {
      pills.add(NoteStatusPill(
        text: '${note.images.length} 图',
        accent: kAccentGrey,
        icon: Icons.photo_library_outlined,
      ));
    }
    return pills;
  }

  /// 卡片头部：类型图标 + 类型名 + 状态标签 / 创建时间 + 右侧字数徽章。
  Widget _metaHeader(Note note, int charCount) {
    final accent = _typeAccent(note);
    final created = note.createdTime;
    final edited = note.lastEditedTime;
    final sub = noteSub(context);
    final pills = _statusPills(note);
    final showCount = !(note.cabId == 8 && charCount == 0);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Container(
          width: 42,
          height: 42,
          decoration: BoxDecoration(
            color: noteTint(context, accent),
            borderRadius: BorderRadius.circular(14),
          ),
          child: Icon(_typeIcon(note), size: 22, color: accent.ink(context)),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Text(
                    _typeLabel(note),
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                      color: noteInk(context),
                      height: 1.2,
                    ),
                  ),
                  if (pills.isNotEmpty) ...[
                    const SizedBox(width: 8),
                    Expanded(
                      child: Wrap(
                        spacing: 6,
                        runSpacing: 4,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: pills,
                      ),
                    ),
                  ],
                ],
              ),
              const SizedBox(height: 4),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Padding(
                    padding: const EdgeInsets.only(top: 1.5),
                    child: Icon(Icons.schedule_rounded, size: 12, color: sub),
                  ),
                  const SizedBox(width: 4),
                  Expanded(
                    // 用 Wrap 让「创建时间 / 编辑于」整块折行，避免时间在中间被折断
                    child: Wrap(
                      spacing: 8,
                      runSpacing: 2,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        if (created != null)
                          Text(
                            _dateTimeText(created),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                                fontSize: 12, color: sub, height: 1.3),
                          ),
                        if (_isEdited(note) && edited != null)
                          Text(
                            '编辑于 ${_dateTimeText(edited)}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                                fontSize: 11.5, color: sub, height: 1.3),
                          ),
                      ],
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        if (showCount) ...[
          const SizedBox(width: 10),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
            decoration: BoxDecoration(
              color: glassFill(context),
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: glassStroke(context)),
            ),
            child: Text(
              '$charCount 字',
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w600,
                color: sub,
                height: 1.2,
              ),
            ),
          ),
        ],
      ],
    );
  }

  Widget _todoToggle(Note note) {
    final done = note.cabId == 1;
    final accent = done ? kNoteGreen : kNoteBlue;
    final fg = accent.ink(context);
    final label = done ? '已完成' : '标记完成';
    return Semantics(
      button: true,
      toggled: done,
      label: done ? '取消完成待办' : '完成待办',
      excludeSemantics: true,
      child: Material(
        color: accent.tint(context, lightAlpha: 0.12, darkAlpha: 0.20),
        borderRadius: BorderRadius.circular(14),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: _toggleTodoDone,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 44),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              child: Row(
                children: [
                  Icon(
                    done
                        ? Icons.check_circle_rounded
                        : Icons.radio_button_unchecked_rounded,
                    size: 20,
                    color: fg,
                  ),
                  const SizedBox(width: 8),
                  Text(
                    label,
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      color: fg,
                    ),
                  ),
                  const Spacer(),
                  Icon(
                    done
                        ? Icons.close_rounded
                        : Icons.check_rounded,
                    size: 16,
                    color: fg.withValues(alpha: 0.75),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _contentCard(Note note, int charCount) {
    final ink = noteInk(context);
    final sub = noteSub(context);
    final isImageNote = note.cabId == 8;
    final isTodo = note.cabId == 0 || note.cabId == 1;
    final hasText = !isImageNote && note.text.trim().isNotEmpty;
    final hasImages = note.images.isNotEmpty;

    Widget body;
    if (isImageNote) {
      body = GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => showNoteImageViewer(context, <String>[note.text]),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(14),
          child: Image.file(
            File(note.text),
            width: double.infinity,
            fit: BoxFit.fitWidth,
            errorBuilder: (context, error, stackTrace) => Container(
              height: 180,
              color: appInset(context),
              alignment: Alignment.center,
              child: Icon(Icons.broken_image_outlined, size: 40, color: sub),
            ),
          ),
        ),
      );
    } else if (hasText) {
      body = MyMarkdownText(
        note.text,
        style: TextStyle(
          fontSize: 17,
          height: 1.85,
          letterSpacing: 0.1,
          color: ink,
        ),
      );
    } else if (!hasImages) {
      body = Padding(
        padding: const EdgeInsets.symmetric(vertical: 24),
        child: Center(
          child: Icon(Icons.notes_rounded, size: 36, color: sub),
        ),
      );
    } else {
      body = const SizedBox.shrink();
    }

    return GlassPanel(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(18, 16, 18, 20),
      borderRadius: 22,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _metaHeader(note, charCount),
          const SizedBox(height: 14),
          // 渐隐细分隔线：两端淡出，比整条实线更轻，不抢正文的注意力
          Container(
            height: 1,
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [
                  appLine(context).withValues(alpha: 0),
                  appLine(context),
                  appLine(context).withValues(alpha: 0),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),
          if (isTodo) ...[
            _todoToggle(note),
            if (hasText || hasImages) const SizedBox(height: 14),
          ],
          if (isImageNote || hasText || !hasImages) body,
          if (!isImageNote && hasImages) ...[
            if (hasText) const SizedBox(height: 14),
            NoteAttachmentGrid(
              paths: note.images,
              thumbSize: 100,
              onTap: (i) =>
                  showNoteImageViewer(context, note.images, initialIndex: i),
            ),
          ],
        ],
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
    final fg = enabled
        ? (accent?.ink(context) ?? noteInk(context))
        : noteSub(context);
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

  Widget _bottomBar(Note note, bool canShare) {
    return SafeArea(
      top: false,
      child: GlassPanel(
        margin: const EdgeInsets.fromLTRB(16, 4, 16, 10),
        padding: const EdgeInsets.fromLTRB(8, 8, 8, 8),
        borderRadius: 22,
        child: Row(
          children: [
            Expanded(child: _EditAction(onTap: _edit)),
            const SizedBox(width: 4),
            Expanded(
              child: _DetailAction(
                icon: note.cabId == 255
                    ? Icons.push_pin_rounded
                    : Icons.push_pin_outlined,
                label: note.cabId == 255 ? '取消置顶' : '置顶',
                active: note.cabId == 255,
                accent: kNoteAccent,
                onTap: _toggleTop,
              ),
            ),
            Expanded(
              child: _DetailAction(
                icon: note.isLiked
                    ? Icons.favorite_rounded
                    : Icons.favorite_border_rounded,
                label: note.isLiked ? '已喜欢' : '喜欢',
                active: note.isLiked,
                accent: kNoteRose,
                onTap: _toggleLike,
              ),
            ),
            if (canShare)
              Expanded(
                child: _DetailAction(
                  icon: Icons.share_rounded,
                  label: '分享',
                  onTap: _shareContent,
                ),
              ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final note = _note;
    if (note == null) {
      return const Scaffold(
        appBar: GlassBar(
          title: Text('笔记详情', style: TextStyle(fontSize: 18)),
          centerTitle: true,
          leading: GlassBackButton(),
        ),
        body: SizedBox.shrink(),
      );
    }

    final scheme = Theme.of(context).colorScheme;
    final menuShape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(12),
    );
    final isImageNote = note.cabId == 8;
    final hasText = !isImageNote && note.text.trim().isNotEmpty;
    final canShare = hasText;
    final charCount = _charCount(isImageNote ? '' : note.text);

    return Scaffold(
      appBar: GlassBar(
        title: Text(_pageTitle(note), style: const TextStyle(fontSize: 18)),
        centerTitle: true,
        leading: const GlassBackButton(),
        actions: [
          PopupMenuButton<String>(
            tooltip: '更多',
            icon: Icon(Icons.more_horiz_rounded,
                size: 24, color: noteInk(context)),
            color: scheme.primary,
            shape: menuShape,
            itemBuilder: (BuildContext context) {
              return [
                _menuItem(
                  value: 'copy',
                  icon: Icons.copy_rounded,
                  label: '复制内容',
                  enabled: hasText || isImageNote,
                ),
                _menuItem(
                  value: 'toNote',
                  icon: Icons.notes_rounded,
                  label: '转成笔记',
                  enabled: note.cabId != 250 && note.cabId != 255,
                ),
                _menuItem(
                  value: 'toTodo',
                  icon: Icons.check_box_outlined,
                  label: '转成待办',
                  enabled: note.cabId != 0 && note.cabId != 1,
                ),
                _menuItem(
                  value: 'toDraft',
                  icon: Icons.description_outlined,
                  label: '转成日记',
                  enabled: note.cabId != 10,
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
              if (value == 'copy') {
                _copyContent();
              } else if (value == 'toTodo') {
                _convert(0, '已经转成待办！');
              } else if (value == 'toNote') {
                _convert(250, '已经转成笔记！');
              } else if (value == 'toDraft') {
                _convert(10, '已经转成日记！');
              } else if (value == 'delete') {
                _confirmDelete();
              }
            },
          ),
          const SizedBox(width: 6),
        ],
      ),
      body: Column(
        children: [
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 16),
              child: Column(
                children: [
                  _contentCard(note, charCount),
                  // 随机语录：和其它页面一样放在滚动内容末尾，短笔记时也托住页面底部
                  const MyQuoteFooter(
                      padding: EdgeInsets.fromLTRB(0, 18, 0, 4)),
                ],
              ),
            ),
          ),
          _bottomBar(note, canShare),
        ],
      ),
    );
  }
}

/// 底部主操作：编辑（紫色实底胶囊，醒目但不过度抢占阅读区）。
class _EditAction extends StatelessWidget {
  const _EditAction({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final fg = kNoteAccent.on(context);
    return Semantics(
      button: true,
      label: '编辑笔记',
      excludeSemantics: true,
      child: Material(
        color: kNoteAccent.fill(context),
        borderRadius: BorderRadius.circular(14),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 46),
          child: Center(
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.edit_rounded, size: 18, color: fg),
                const SizedBox(width: 5),
                Text(
                  '编辑',
                  style: TextStyle(
                    fontSize: 14.5,
                    fontWeight: FontWeight.w700,
                    color: fg,
                  ),
                ),
              ],
            ),
          ),
        ),
        ),
      ),
    );
  }
}

/// 底部次要操作：图标 + 文字，触控区不低于 44dp。
class _DetailAction extends StatelessWidget {
  const _DetailAction({
    required this.icon,
    required this.label,
    required this.onTap,
    this.active = false,
    this.accent = kNoteAccent,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final bool active;
  final AppAccent accent;

  @override
  Widget build(BuildContext context) {
    final color = active ? accent.ink(context) : noteSub(context);
    return Semantics(
      button: true,
      selected: active,
      label: label,
      excludeSemantics: true,
      child: Material(
        // 激活态（已置顶 / 已喜欢）给一块柔和的强调色底，状态一眼可见
        color: active
            ? accent.tint(context, lightAlpha: 0.12, darkAlpha: 0.22)
            : Colors.transparent,
        borderRadius: BorderRadius.circular(14),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 46, minWidth: 48),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(icon, size: 21, color: color),
                const SizedBox(height: 2),
                Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 10.5,
                    height: 1.15,
                    fontWeight: active ? FontWeight.w600 : FontWeight.w500,
                    color: color,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}