import 'dart:io';

import 'package:flutter/material.dart';
import 'package:gal/gal.dart';
import 'package:get/get.dart';

/// 全屏查看笔记图片：左右滑动切换、双指缩放，右上角可保存到系统相册。
Future<void> showNoteImageViewer(
  BuildContext context,
  List<String> paths, {
  int initialIndex = 0,
}) {
  if (paths.isEmpty) return Future<void>.value();
  final safeIndex = initialIndex.clamp(0, paths.length - 1);
  return Navigator.of(context).push(
    MaterialPageRoute<void>(
      builder: (_) => NoteImageViewerPage(
        paths: List<String>.from(paths),
        initialIndex: safeIndex,
      ),
    ),
  );
}

class NoteImageViewerPage extends StatefulWidget {
  const NoteImageViewerPage({
    super.key,
    required this.paths,
    this.initialIndex = 0,
  });

  final List<String> paths;
  final int initialIndex;

  @override
  State<NoteImageViewerPage> createState() => _NoteImageViewerPageState();
}

class _NoteImageViewerPageState extends State<NoteImageViewerPage> {
  late final PageController _pageController;
  late int _index;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _index = widget.initialIndex;
    _pageController = PageController(initialPage: widget.initialIndex);
  }

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  Future<void> _saveCurrent() async {
    if (_saving) return;
    final path = widget.paths[_index];
    setState(() => _saving = true);
    try {
      final file = File(path);
      if (!await file.exists()) {
        _toast('图片文件不存在', success: false);
        return;
      }
      var hasAccess = await Gal.hasAccess(toAlbum: true);
      if (!hasAccess) {
        hasAccess = await Gal.requestAccess(toAlbum: true);
      }
      if (!hasAccess) {
        _toast('没有相册权限，请在系统设置中允许「开笔记」访问相册', success: false);
        return;
      }
      await Gal.putImage(path, album: '开笔记');
      if (!mounted) return;
      _toast('已保存到相册「开笔记」');
    } on GalException catch (e) {
      _toast(_galErrorText(e.type), success: false);
    } catch (e) {
      debugPrint('[图片] 保存到相册失败：$e');
      _toast('保存失败，请重试', success: false);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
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
      backgroundColor: Colors.black.withValues(alpha: 0.78),
      colorText: Colors.white,
      margin: const EdgeInsets.fromLTRB(16, 0, 16, 16),
    );
  }

  Widget _roundButton({
    required IconData icon,
    required VoidCallback? onTap,
    bool busy = false,
    String? tooltip,
  }) {
    return Material(
      color: Colors.black.withValues(alpha: 0.45),
      shape: const CircleBorder(),
      clipBehavior: Clip.antiAlias,
      child: IconButton(
        tooltip: tooltip,
        onPressed: onTap,
        icon: busy
            ? const SizedBox(
                width: 18,
                height: 18,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                ),
              )
            : Icon(icon, color: Colors.white, size: 22),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      body: SafeArea(
        child: Stack(
          children: [
            PageView.builder(
              controller: _pageController,
              itemCount: widget.paths.length,
              onPageChanged: (i) => setState(() => _index = i),
              itemBuilder: (context, index) {
                return InteractiveViewer(
                  minScale: 1.0,
                  maxScale: 5.0,
                  child: Center(
                    child: Image.file(
                      File(widget.paths[index]),
                      fit: BoxFit.contain,
                      errorBuilder: (context, error, stackTrace) => const Icon(
                        Icons.broken_image_outlined,
                        color: Colors.white54,
                        size: 64,
                      ),
                    ),
                  ),
                );
              },
            ),
            Positioned(
              top: 8,
              left: 8,
              child: _roundButton(
                icon: Icons.close_rounded,
                tooltip: '关闭',
                onTap: () => Navigator.of(context).pop(),
              ),
            ),
            if (widget.paths.length > 1)
              Positioned(
                top: 18,
                left: 0,
                right: 0,
                child: IgnorePointer(
                  child: Center(
                    child: Text(
                      '${_index + 1}/${widget.paths.length}',
                      style: const TextStyle(
                        color: Colors.white70,
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ),
              ),
            Positioned(
              top: 8,
              right: 8,
              child: _roundButton(
                icon: Icons.download_rounded,
                tooltip: '保存到相册',
                busy: _saving,
                onTap: _saving ? null : _saveCurrent,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// 圆角图片附件缩略图：点击预览大图；[onRemove] 不为空时右上角显示移除按钮。
class NoteImageThumb extends StatelessWidget {
  const NoteImageThumb({
    super.key,
    required this.path,
    this.size = 88,
    this.borderRadius = 12,
    this.onTap,
    this.onRemove,
  });

  final String path;
  final double size;
  final double borderRadius;
  final VoidCallback? onTap;
  final VoidCallback? onRemove;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final image = ClipRRect(
      borderRadius: BorderRadius.circular(borderRadius),
      child: Image.file(
        File(path),
        width: size,
        height: size,
        fit: BoxFit.cover,
        errorBuilder: (context, error, stackTrace) => Container(
          width: size,
          height: size,
          color: scheme.surfaceContainerHighest.withValues(alpha: 0.6),
          alignment: Alignment.center,
          child: Icon(
            Icons.broken_image_outlined,
            color: scheme.tertiary,
            size: size * 0.32,
          ),
        ),
      ),
    );
    return SizedBox(
      width: size,
      height: size,
      child: Stack(
        children: [
          Positioned.fill(
            child: Semantics(
              button: onTap != null,
              label: onTap != null ? '查看图片' : null,
              image: true,
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: onTap,
                child: image,
              ),
            ),
          ),
          if (onRemove != null)
            Positioned(
              top: 0,
              right: 0,
              child: Semantics(
                button: true,
                label: '移除图片',
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: onRemove,
                  child: SizedBox(
                    width: 36,
                    height: 36,
                    child: Center(
                      child: Container(
                        width: 22,
                        height: 22,
                        decoration: BoxDecoration(
                          color: Colors.black.withValues(alpha: 0.55),
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(
                          Icons.close_rounded,
                          color: Colors.white,
                          size: 15,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// 笔记图片附件网格（自动换行）。
class NoteAttachmentGrid extends StatelessWidget {
  const NoteAttachmentGrid({
    super.key,
    required this.paths,
    this.thumbSize = 88,
    this.spacing = 8,
    this.onTap,
    this.onRemove,
  });

  final List<String> paths;
  final double thumbSize;
  final double spacing;
  final ValueChanged<int>? onTap;
  final ValueChanged<int>? onRemove;

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: spacing,
      runSpacing: spacing,
      children: [
        for (var i = 0; i < paths.length; i++)
          NoteImageThumb(
            path: paths[i],
            size: thumbSize,
            onTap: onTap == null ? null : () => onTap!(i),
            onRemove: onRemove == null ? null : () => onRemove!(i),
          ),
      ],
    );
  }
}