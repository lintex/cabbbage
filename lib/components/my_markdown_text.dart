import 'package:cabbbage/services/app_search_service.dart'
    show splitSearchHighlights;
import 'package:cabbbage/theme/app_colors.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';

/// 笔记正文只读场景（笔记列表卡片 / 日记时间线等）的 Markdown 渲染：
/// 与编辑页 `NoteEditingController.buildTextSpan`（note_editor.dart）同一套轻量语法——
///   标题   `## 标题`  → 标记隐藏，字号略大、加粗
///   加粗   `**文字**` → 标记隐藏、加粗
///   引用   `> 文字`   → 保留「>」并着色，正文着色 + 斜体
///   行内代码 `` `代码` `` → 反引号隐藏，等宽 + 底色
/// 这样列表和日记里看到的笔记与编辑页的所见即所得样式保持一致，
/// 不会露出 `##`、`**`、反引号等原始 Markdown 标记。
final Color _kMdCodeLight = kAccentPink.light;
final Color _kMdCodeDark = kAccentPink.dark;
final Color _kMdQuoteLight = kAccentPurple.light;
final Color _kMdQuoteDark = kAccentPurple.dark;

final RegExp _mdHeadingPrefixRe = RegExp(r'^#{1,6}[ \t]+');
final RegExp _mdQuotePrefixRe = RegExp(r'^[ \t]*>[ \t]?');

/// 把笔记原文解析成带样式的 [TextSpan]（不包含 Markdown 标记符号）。
///
/// [baseStyle] 是正文基础样式；[dark] 控制行内代码 / 引用的配色（与编辑页一致）。
/// [highlightQuery] 非空时，命中关键词的文字用 [highlightColor] 加粗高亮（搜索结果显示用）。
TextSpan buildNoteMarkdownSpan({
  required String text,
  required TextStyle baseStyle,
  required bool dark,
  String highlightQuery = '',
  Color? highlightColor,
}) {
  final base = baseStyle;
  final baseline = base.fontSize ?? 16;
  final codeColor = dark ? _kMdCodeDark : _kMdCodeLight;
  final quoteColor = dark ? _kMdQuoteDark : _kMdQuoteLight;
  final codeBg = codeColor.withValues(alpha: dark ? 0.18 : 0.10);
  final highlight = highlightColor == null
      ? null
      : TextStyle(color: highlightColor, fontWeight: FontWeight.w800);

  final headingStyle = base.copyWith(
    fontSize: baseline + 2,
    height: 1.5,
    fontWeight: FontWeight.w700,
  );
  final quoteStyle = base.copyWith(
    color: quoteColor,
    fontStyle: FontStyle.italic,
  );
  TextStyle boldOf(TextStyle s) =>
      s.copyWith(fontWeight: FontWeight.w800, fontStyle: FontStyle.normal);
  TextStyle codeOf(TextStyle s) => s.copyWith(
        fontFamily: 'monospace',
        fontFamilyFallback: const ['Menlo', 'Courier New', 'Courier'],
        fontSize: (s.fontSize ?? baseline) - 1.5,
        fontWeight: FontWeight.w500,
        fontStyle: FontStyle.normal,
        color: codeColor,
        backgroundColor: codeBg,
      );

  final spans = <InlineSpan>[];

  void add(String value, TextStyle s) {
    if (value.isEmpty) return;
    // 搜索关键词高亮：把这段文字按关键词切成高亮 / 普通片段
    if (highlight != null) {
      for (final seg in splitSearchHighlights(value, highlightQuery)) {
        if (seg.text.isEmpty) continue;
        spans.add(TextSpan(
          text: seg.text,
          style: seg.highlighted ? s.merge(highlight) : s,
        ));
      }
      return;
    }
    spans.add(TextSpan(text: value, style: s));
  }

  // 行内解析：加粗与行内代码。与编辑页规则一致（标记隐藏，未闭合的标记按普通文本显示）。
  // [allowBold] 为 false 时只解析行内代码（用于加粗内部，避免嵌套加粗）。
  void addInline(String s, TextStyle lineStyle, {bool allowBold = true}) {
    if (s.isEmpty) return;
    var i = 0;
    var plainStart = 0;
    while (i < s.length) {
      // 行内代码
      if (s.codeUnitAt(i) == 0x60) {
        final end = s.indexOf('`', i + 1);
        if (end != -1) {
          if (i > plainStart) add(s.substring(plainStart, i), lineStyle);
          if (end > i + 1) add(s.substring(i + 1, end), codeOf(lineStyle));
          i = end + 1;
          plainStart = i;
          continue;
        }
      }
      // 加粗
      if (allowBold && s.startsWith('**', i)) {
        final end = s.indexOf('**', i + 2);
        if (end != -1) {
          if (i > plainStart) add(s.substring(plainStart, i), lineStyle);
          if (end > i + 2) {
            addInline(s.substring(i + 2, end), boldOf(lineStyle),
                allowBold: false);
          }
          i = end + 2;
          plainStart = i;
          continue;
        }
      }
      i++;
    }
    if (plainStart < s.length) add(s.substring(plainStart), lineStyle);
  }

  final lines = text.split('\n');
  for (var li = 0; li < lines.length; li++) {
    final line = lines[li];
    final hasNewline = li < lines.length - 1;

    if (line.isEmpty) {
      if (hasNewline) add('\n', base);
      continue;
    }

    final hm = _mdHeadingPrefixRe.firstMatch(line);
    if (hm != null) {
      // 标题标记隐藏，内容放大加粗
      addInline(line.substring(hm.end), headingStyle);
      if (hasNewline) add('\n', base);
      continue;
    }

    final qm = _mdQuotePrefixRe.firstMatch(line);
    if (qm != null) {
      // 引用：与编辑页一致，保留彩色「>」作为引用标识，正文整体着色 + 斜体
      add(
        qm.group(0)!,
        base.copyWith(
          color: quoteColor,
          fontWeight: FontWeight.w800,
          fontStyle: FontStyle.normal,
        ),
      );
      addInline(line.substring(qm.end), quoteStyle);
      if (hasNewline) add('\n', base);
      continue;
    }

    addInline(line, base);
    if (hasNewline) add('\n', base);
  }

  return TextSpan(style: base, children: spans);
}

/// 把笔记内容压成单行纯文本预览（仪表盘随机笔记、底部语录等紧凑场景用）：
/// 去掉标题 / 引用 / 加粗 / 行内代码的 Markdown 标记，避免露出 `##`、`**` 等符号。
String notePreviewText(String raw) {
  final lines = raw.replaceAll('\r\n', '\n').split('\n');
  final parts = <String>[];
  for (final line in lines) {
    var l = line.replaceFirst(_mdHeadingPrefixRe, '');
    l = l.replaceFirst(_mdQuotePrefixRe, '');
    l = l.replaceAllMapped(RegExp(r'\*\*(.+?)\*\*'), (m) => m.group(1) ?? '');
    l = l.replaceAllMapped(RegExp(r'`([^`]+)`'), (m) => m.group(1) ?? '');
    final t = l.replaceAll(RegExp(r'\s+'), ' ').trim();
    if (t.isNotEmpty) parts.add(t);
  }
  return parts.join(' ');
}

/// 只读 Markdown 文本：按编辑页的所见即所得样式展示笔记正文。
///
/// [trimLines] 不为空时支持「先折叠到 N 行 + 展开/收起」；为空时完整展示。
class MyMarkdownText extends StatefulWidget {
  const MyMarkdownText(
    this.text, {
    super.key,
    this.style,
    this.trimLines,
    this.trimCollapsedText = '展开',
    this.trimExpandedText = '收起',
    this.colorClickableText,
    this.textAlign,
    this.highlightQuery = '',
    this.highlightColor,
  });

  final String text;
  final TextStyle? style;

  /// 折叠时最多显示的行数；null 表示完整展示（不折叠）。
  final int? trimLines;
  final String trimCollapsedText;
  final String trimExpandedText;
  final Color? colorClickableText;
  final TextAlign? textAlign;

  /// 搜索关键词：非空时正文中命中的文字高亮显示（搜索结果卡片用）
  final String highlightQuery;

  /// 高亮文字颜色；为空时默认取当前主题的紫色强调色
  final Color? highlightColor;

  @override
  State<MyMarkdownText> createState() => _MyMarkdownTextState();
}

class _MyMarkdownTextState extends State<MyMarkdownText> {
  bool _expanded = false;
  late final TapGestureRecognizer _moreRecognizer = TapGestureRecognizer()
    ..onTap = _toggle;
  late final TapGestureRecognizer _lessRecognizer = TapGestureRecognizer()
    ..onTap = _toggle;

  void _toggle() {
    if (!mounted) return;
    setState(() => _expanded = !_expanded);
  }

  @override
  void didUpdateWidget(covariant MyMarkdownText oldWidget) {
    super.didUpdateWidget(oldWidget);
    // 列表回收复用 / 内容变化时恢复折叠状态
    if (oldWidget.text != widget.text) _expanded = false;
  }

  @override
  void dispose() {
    _moreRecognizer.dispose();
    _lessRecognizer.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final dark = theme.brightness == Brightness.dark;
    final defaultTextStyle = DefaultTextStyle.of(context);
    final base = defaultTextStyle.style.merge(widget.style);
    final fullSpan = buildNoteMarkdownSpan(
      text: widget.text,
      baseStyle: base,
      dark: dark,
      highlightQuery: widget.highlightQuery,
      highlightColor: widget.highlightQuery.trim().isEmpty
          ? null
          : (widget.highlightColor ?? kAccentPurple.ink(context)),
    );
    final linkColor =
        widget.colorClickableText ?? kAccentGreen.ink(context);
    final linkStyle = base.copyWith(color: linkColor, fontWeight: FontWeight.w600);

    final trimLines = widget.trimLines;
    if (trimLines == null || widget.text.trim().isEmpty) {
      return Text.rich(fullSpan, textAlign: widget.textAlign);
    }

    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints constraints) {
        final maxWidth = constraints.maxWidth;
        if (!maxWidth.isFinite) {
          return Text.rich(fullSpan, textAlign: widget.textAlign);
        }
        final textDirection = Directionality.of(context);
        final textScaler = MediaQuery.textScalerOf(context);
        final locale = Localizations.maybeLocaleOf(context);
        final textAlign = widget.textAlign ??
            defaultTextStyle.textAlign ??
            TextAlign.start;

        final fullPainter = TextPainter(
          text: fullSpan,
          textAlign: textAlign,
          textDirection: textDirection,
          textScaler: textScaler,
          locale: locale,
          maxLines: trimLines,
          ellipsis: '…',
        )..layout(maxWidth: maxWidth);

        // 行数没超：完整展示，不需要「展开」
        if (!fullPainter.didExceedMaxLines) {
          return Text.rich(fullSpan, textAlign: widget.textAlign);
        }

        if (_expanded) {
          return Text.rich(
            TextSpan(
              style: base,
              children: [
                fullSpan,
                TextSpan(
                  text: '\n${widget.trimExpandedText}',
                  style: linkStyle,
                  recognizer: _lessRecognizer,
                ),
              ],
            ),
            textAlign: widget.textAlign,
          );
        }

        // 折叠：截出一定能和「… 展开」一起放进 trimLines 行的最长前缀。
        final runs = <_MarkdownRun>[];
        _collectRuns(fullSpan, runs);
        final plain = runs.map((r) => r.text).join();
        final totalChars = plain.length;

        TextSpan previewAt(int chars) {
          return TextSpan(
            style: base,
            children: [
              ..._sliceRuns(runs, chars),
              TextSpan(
                text: '… ${widget.trimCollapsedText}',
                style: linkStyle,
                recognizer: _moreRecognizer,
              ),
            ],
          );
        }

        bool fits(TextSpan span) {
          final painter = TextPainter(
            text: span,
            textAlign: textAlign,
            textDirection: textDirection,
            textScaler: textScaler,
            locale: locale,
            maxLines: trimLines,
          )..layout(maxWidth: maxWidth);
          return !painter.didExceedMaxLines;
        }

        var lo = 0;
        var hi = totalChars;
        while (lo < hi) {
          var mid = lo + (hi - lo + 1) ~/ 2;
          // 不把代理对（emoji 等）从中间切开
          if (mid > 0 &&
              mid < totalChars &&
              _isHighSurrogate(plain.codeUnitAt(mid - 1))) {
            mid -= 1;
          }
          if (mid <= lo) break;
          if (fits(previewAt(mid))) {
            lo = mid;
          } else {
            hi = mid - 1;
          }
        }

        return Text.rich(previewAt(lo), textAlign: widget.textAlign);
      },
    );
  }
}

bool _isHighSurrogate(int codeUnit) => codeUnit >= 0xD800 && codeUnit <= 0xDBFF;

class _MarkdownRun {
  const _MarkdownRun(this.text, this.style);
  final String text;
  final TextStyle? style;
}

void _collectRuns(InlineSpan span, List<_MarkdownRun> out,
    {TextStyle? inherited}) {
  if (span is! TextSpan) return;
  final effective = span.style ?? inherited;
  final text = span.text;
  if (text != null && text.isNotEmpty) {
    out.add(_MarkdownRun(text, effective));
  }
  final children = span.children;
  if (children != null) {
    for (final child in children) {
      _collectRuns(child, out, inherited: effective);
    }
  }
}

/// 截取前 [maxChars] 个 UTF-16 字符，保留每段原有样式。
List<TextSpan> _sliceRuns(List<_MarkdownRun> runs, int maxChars) {
  final out = <TextSpan>[];
  var remaining = maxChars;
  for (final run in runs) {
    if (remaining <= 0) break;
    var text = run.text;
    if (text.length > remaining) {
      var cut = remaining;
      if (cut > 0 && _isHighSurrogate(text.codeUnitAt(cut - 1))) cut -= 1;
      text = text.substring(0, cut);
      remaining = 0;
    } else {
      remaining -= text.length;
    }
    if (text.isNotEmpty) out.add(TextSpan(text: text, style: run.style));
  }
  return out;
}