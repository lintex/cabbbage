import 'package:cabbbage/components/my_markdown_text.dart';
import 'package:flutter/material.dart';

/// 笔记列表卡片里的正文：按编辑页的所见即所得样式渲染 Markdown，
/// 默认最多显示 5 行，超出后折叠并在末尾显示「展开 / 收起」。
class MyReadMoreText extends StatelessWidget {
  const MyReadMoreText(
    this.text, {
    super.key,
    this.trimLines = 5,
    this.highlightQuery = '',
    this.highlightColor,
  });

  final String text;
  final int trimLines;

  /// 搜索关键词：非空时正文中命中的文字高亮显示（搜索结果卡片用）
  final String highlightQuery;
  final Color? highlightColor;

  @override
  Widget build(BuildContext context) {
    return MyMarkdownText(
      text,
      trimLines: trimLines,
      style: const TextStyle(fontSize: 16, overflow: TextOverflow.ellipsis),
      highlightQuery: highlightQuery,
      highlightColor: highlightColor,
    );
  }
}
