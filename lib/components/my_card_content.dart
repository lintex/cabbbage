import 'dart:io';
import 'package:cabbbage/components/my_checkbox.dart';
import 'package:cabbbage/components/my_markdown_text.dart';
import 'package:cabbbage/components/my_read_more_text.dart';
import 'package:cabbbage/components/note_image.dart';
import 'package:cabbbage/models/note.dart';
import 'package:flutter/material.dart';

class MyCardContent extends StatelessWidget {
  final Note note;
  const MyCardContent({
    super.key,
    required this.note,
    this.textCollapsed = true,
    this.highlightQuery = '',
    this.highlightColor,
  });
  final bool textCollapsed;

  /// 搜索关键词：非空时正文中命中的文字高亮显示（搜索结果卡片用）
  final String highlightQuery;
  final Color? highlightColor;

  @override
  Widget build(BuildContext context) {
    // 旧版独立图片笔记（cabId = 8）：圆角展示，点击查看大图并保存到相册
    if (note.cabId == 8) {
      final scheme = Theme.of(context).colorScheme;
      return GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => showNoteImageViewer(context, <String>[note.text]),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(12),
          child: SizedBox(
            width: 150,
            height: 150,
            child: Image.file(
              File(note.text),
              fit: BoxFit.cover,
              errorBuilder: (context, error, stackTrace) => Container(
                color: scheme.surfaceContainerHighest.withValues(alpha: 0.6),
                alignment: Alignment.center,
                child: Icon(
                  Icons.broken_image_outlined,
                  color: scheme.tertiary,
                  size: 36,
                ),
              ),
            ),
          ),
        ),
      );
    }

    final hasText = note.text.trim().isNotEmpty;
    final hasImages = note.images.isNotEmpty;

    Widget textPart;
    switch (note.cabId) {
      // 0 为未完成待办
      case 0 || 1:
        bool taskCompleted = note.cabId == 1 ? true : false;
        textPart = MyCheckbox(
            taskCompleted: taskCompleted, noteId: note.id, text: note.text);
      case >= 250:
        textPart = hasText
            ? (textCollapsed
                ? MyReadMoreText(note.text,
                    highlightQuery: highlightQuery,
                    highlightColor: highlightColor)
                : MyMarkdownText(note.text,
                    highlightQuery: highlightQuery,
                    highlightColor: highlightColor))
            : const SizedBox.shrink();
      default:
        // 日记等其它类型：同样按所见即所得样式渲染
        textPart = hasText
            ? MyMarkdownText(note.text,
                highlightQuery: highlightQuery, highlightColor: highlightColor)
            : const SizedBox.shrink();
    }

    if (!hasImages) return textPart;

    final showTextPart = hasText || note.cabId == 0 || note.cabId == 1;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (showTextPart) textPart,
        if (showTextPart) const SizedBox(height: 8),
        NoteAttachmentGrid(
          paths: note.images,
          thumbSize: 88,
          onTap: (i) =>
              showNoteImageViewer(context, note.images, initialIndex: i),
        ),
      ],
    );
  }
}