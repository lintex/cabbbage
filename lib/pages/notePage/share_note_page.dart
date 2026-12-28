import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:cabbbage/components/my_app_bar.dart';
import 'package:cabbbage/models/note.dart';
import 'package:cabbbage/pages/notePage/note_share_templates.dart';
import 'package:cabbbage/theme/app_colors.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:gal/gal.dart';
import 'package:get/get.dart';

/// 分享笔记：把当前笔记文字套进图片模板，生成高清 PNG 并保存到系统相册。
class ShareNotePage extends StatefulWidget {
  const ShareNotePage({super.key});

  @override
  State<ShareNotePage> createState() => _ShareNotePageState();
}

class _ShareNotePageState extends State<ShareNotePage> {
  final GlobalKey _previewKey = GlobalKey();
  late Note _note;
  late String _text;
  late DateTime _date;
  int _selected = 0;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    final arg = Get.arguments;
    _note = arg is Note ? arg : (Note()..text = '');
    _text = _note.text;
    _date = _note.createdTime ?? _note.lastEditedTime ?? DateTime.now();
  }

  String get _thumbText {
    final runes = _text.runes.toList();
    if (runes.length <= 40) return _text;
    return '${String.fromCharCodes(runes.take(40))}…';
  }

  Future<void> _saveToGallery() async {
    if (_saving) return;
    if (_text.trim().isEmpty) {
      _toast('这条笔记没有文字内容，无法生成图片', success: false);
      return;
    }
    setState(() => _saving = true);
    try {
      // 等待当前帧绘制完成，确保预览内容已就绪
      await WidgetsBinding.instance.endOfFrame;
      final boundary = _previewKey.currentContext?.findRenderObject();
      if (boundary is! RenderRepaintBoundary) {
        throw Exception('预览画布未就绪');
      }
      // 360×480 逻辑画布 × 3 = 1080×1440 高清图片
      final ui.Image image = await boundary.toImage(pixelRatio: 3.0);
      final byteData = await image.toByteData(format: ui.ImageByteFormat.png);
      image.dispose();
      if (byteData == null) throw Exception('图片生成失败');
      final Uint8List bytes = byteData.buffer.asUint8List();

      bool hasAccess = await Gal.hasAccess(toAlbum: true);
      if (!hasAccess) {
        hasAccess = await Gal.requestAccess(toAlbum: true);
      }
      if (!hasAccess) {
        _toast('没有相册权限，请在系统设置中允许「开笔记」访问相册', success: false);
        return;
      }
      final name = '开笔记_${_fmtFileName(DateTime.now())}';
      await Gal.putImageBytes(bytes, album: '开笔记', name: name);
      if (!mounted) return;
      _toast('已保存到相册「开笔记」');
    } on GalException catch (e) {
      _toast(_galErrorText(e.type), success: false);
    } catch (e) {
      debugPrint('[分享] 保存图片失败：$e');
      _toast('保存失败，请重试', success: false);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  String _fmtFileName(DateTime d) {
    String two(int n) => n.toString().padLeft(2, '0');
    return '${d.year}${two(d.month)}${two(d.day)}_${two(d.hour)}${two(d.minute)}${two(d.second)}';
  }

  String _galErrorText(GalExceptionType type) {
    switch (type) {
      case GalExceptionType.accessDenied:
        return '没有相册权限，保存失败';
      case GalExceptionType.notEnoughSpace:
        return '手机存储空间不足，保存失败';
      case GalExceptionType.notSupportedFormat:
        return '图片格式不受支持，保存失败';
      case GalExceptionType.unexpected:
        return '保存失败，请重试';
    }
  }

  void _toast(String msg, {bool success = true}) {
    Get.snackbar(
      success ? '成功' : '提示',
      msg,
      duration: const Duration(seconds: 2),
      snackPosition: SnackPosition.BOTTOM,
      margin: const EdgeInsets.fromLTRB(16, 0, 16, 16),
    );
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final accent = kAccentGreen.ink(context);
    final current = noteShareTemplates[_selected];

    return Scaffold(
      appBar: const MyAppBar(title: '分享笔记'),
      body: SafeArea(
        child: Column(
          children: [
            // 预览区
            Expanded(
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final maxW = math.max(0.0, constraints.maxWidth - 48);
                  final maxH = math.max(0.0, constraints.maxHeight - 20);
                  final scale = math
                      .min(maxW / NoteShareCard.width, maxH / NoteShareCard.height)
                      .clamp(0.05, 1.2)
                      .toDouble();
                  return Center(
                    child: SizedBox(
                      width: NoteShareCard.width * scale,
                      height: NoteShareCard.height * scale,
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(16 * scale),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withValues(alpha: isDark ? 0.45 : 0.16),
                              blurRadius: 22,
                              offset: const Offset(0, 10),
                            ),
                          ],
                        ),
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(16 * scale),
                          child: FittedBox(
                            fit: BoxFit.contain,
                            child: RepaintBoundary(
                              key: _previewKey,
                              child: NoteShareCard(
                                templateId: current.id,
                                text: _text,
                                date: _date,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
            // 模板选择条
            SizedBox(
              height: 116,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 16),
                itemCount: noteShareTemplates.length,
                separatorBuilder: (_, __) => const SizedBox(width: 12),
                itemBuilder: (context, index) => _buildTemplateItem(
                  context,
                  index,
                  accent,
                  scheme,
                  isDark,
                ),
              ),
            ),
            const SizedBox(height: 8),
            // 保存按钮
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: ElevatedButton(
                onPressed: _saving ? null : _saveToGallery,
                style: ElevatedButton.styleFrom(
                  backgroundColor: kAccentGreen.fill(context),
                  foregroundColor: kAccentGreen.on(context),
                  disabledBackgroundColor: scheme.primary,
                  disabledForegroundColor: scheme.tertiary,
                  elevation: 0,
                  minimumSize: const Size.fromHeight(48),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(15),
                  ),
                ),
                child: _saving
                    ? Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: kAccentGreen.on(context),
                            ),
                          ),
                          const SizedBox(width: 10),
                          const Text('正在生成图片…',
                              style: TextStyle(fontSize: 16)),
                        ],
                      )
                    : const Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.download_rounded, size: 20),
                          SizedBox(width: 8),
                          Text(
                            '保存到相册',
                            style: TextStyle(
                                fontSize: 16, fontWeight: FontWeight.w600),
                          ),
                        ],
                      ),
              ),
            ),
            const SizedBox(height: 8),
            Text(
              '将生成 1080×1440 图片 · 保存到相册「开笔记」',
              style: TextStyle(fontSize: 11.5, color: scheme.tertiary),
            ),
            const SizedBox(height: 10),
          ],
        ),
      ),
    );
  }

  Widget _buildTemplateItem(
    BuildContext context,
    int index,
    Color accent,
    ColorScheme scheme,
    bool isDark,
  ) {
    final template = noteShareTemplates[index];
    final selected = index == _selected;
    return Semantics(
      button: true,
      selected: selected,
      label: '模板：${template.name}',
      excludeSemantics: true,
      child: GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () => setState(() => _selected = index),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Stack(
            clipBehavior: Clip.none,
            children: [
              AnimatedContainer(
                duration: const Duration(milliseconds: 160),
                width: 68,
                height: 88,
                padding: const EdgeInsets.all(2.5),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(
                    color: selected ? accent : Colors.transparent,
                    width: 2,
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: isDark ? 0.35 : 0.10),
                      blurRadius: 6,
                      offset: const Offset(0, 2),
                    ),
                  ],
                ),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(6),
                  child: FittedBox(
                    fit: BoxFit.cover,
                    child: IgnorePointer(
                      child: NoteShareCard(
                        templateId: template.id,
                        text: _thumbText,
                        date: _date,
                      ),
                    ),
                  ),
                ),
              ),
              if (selected)
                Positioned(
                  right: -4,
                  top: -4,
                  child: Container(
                    width: 18,
                    height: 18,
                    decoration: BoxDecoration(
                      color: accent,
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: isDark ? scheme.surface : Colors.white,
                        width: 1.5,
                      ),
                    ),
                    child: Icon(
                      Icons.check_rounded,
                      size: 12,
                      color: kAccentGreen.on(context),
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 5),
          Text(
            template.name,
            style: TextStyle(
              fontSize: 11,
              fontWeight: selected ? FontWeight.w600 : FontWeight.w400,
              color: selected ? accent : scheme.tertiary,
            ),
          ),
        ],
      ),
      ),
    );
  }
}