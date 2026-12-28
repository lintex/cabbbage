import 'dart:math' as math;

import 'package:clipboard/clipboard.dart';
import 'package:cabbbage/components/note_image.dart';
import 'package:cabbbage/theme/app_colors.dart';
import 'package:cabbbage/theme/glass.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// 笔记编辑页统一视觉：全部取色自统一调色板（见 theme/app_colors.dart）。
/// 强调色与仪表盘「笔记」模块保持一致（紫）。
const AppAccent kNoteAccent = kAccentPurple;
const AppAccent kNoteRose = kAccentPink;
const AppAccent kNoteAmber = kAccentAmber;
const AppAccent kNoteBlue = kAccentBlue;
const AppAccent kNoteGreen = kAccentGreen;
const AppAccent kNoteRed = kAccentRed;

bool noteDark(BuildContext context) => appIsDark(context);

Color noteInk(BuildContext context) => appInk(context);

Color noteSub(BuildContext context) => appSub(context);

/// 强调色浅底（日间 11% / 暗黑 20%）。
Color noteTint(BuildContext context, AppAccent accent) =>
    accent.tint(context, lightAlpha: 0.11, darkAlpha: 0.20);

// ---------------------------------------------------------------------------
// 轻量 Markdown 解析（与分享模板的 normalizeShareText 保持同一套语法）：
//   标题   ## 标题
//   加粗   **文字**
//   引用   > 文字
//   行内代码 `代码`
// 编辑器里直接把这些语法渲染成对应样式，标记符号透明隐藏，做到所见即所得。
// ---------------------------------------------------------------------------

final RegExp _headingPrefixRe = RegExp(r'^#{1,6}[ \t]+');
final RegExp _quotePrefixRe = RegExp(r'^[ \t]*>[ \t]?');

int _lineStartOf(String text, int offset) {
  if (offset <= 0 || text.isEmpty) return 0;
  final pos = math.min(offset - 1, text.length - 1);
  final idx = text.lastIndexOf('\n', pos);
  return idx + 1;
}

int _lineEndOf(String text, int offset) {
  if (offset >= text.length) return text.length;
  final idx = text.indexOf('\n', math.max(0, offset));
  return idx == -1 ? text.length : idx;
}

bool _isSpaceCode(int code) =>
    code == 0x20 || code == 0x09 || code == 0x0A || code == 0x0D || code == 0x3000;

/// 一段行内样式标记（加粗 / 行内代码）在整篇文本中的范围。
/// [openStart, contentStart) 是起始标记，[contentEnd, closeEnd) 是结束标记。
class _InlineToken {
  const _InlineToken({
    required this.openStart,
    required this.contentStart,
    required this.contentEnd,
    required this.closeEnd,
  });

  final int openStart;
  final int contentStart;
  final int contentEnd;
  final int closeEnd;

  int get markerLength => contentStart - openStart;
  bool containsMarker(int offset) =>
      (offset >= openStart && offset < contentStart) ||
      (offset >= contentEnd && offset < closeEnd);
}

/// 找出一行里所有成对的加粗 / 行内代码标记（空的一对 `****` / `` `` `` 也算，
/// 刚点工具栏还没输入文字时它就是一对隐藏的空标记）。
List<_InlineToken> _tokensInLine(String line, int lineStart, String mark) {
  final tokens = <_InlineToken>[];
  if (mark == '**') {
    final codeTokens = <_InlineToken>[];
    for (final m in RegExp(r'`([^`]+)`').allMatches(line)) {
      codeTokens.add(_InlineToken(
        openStart: lineStart + m.start,
        contentStart: lineStart + m.start + 1,
        contentEnd: lineStart + m.end - 1,
        closeEnd: lineStart + m.end,
      ));
    }
    bool inCode(_InlineToken t) =>
        codeTokens.any((c) => t.openStart >= c.openStart && t.closeEnd <= c.closeEnd);

    for (final m in RegExp(r'\*\*(.+?)\*\*').allMatches(line)) {
      final t = _InlineToken(
        openStart: lineStart + m.start,
        contentStart: lineStart + m.start + 2,
        contentEnd: lineStart + m.end - 2,
        closeEnd: lineStart + m.end,
      );
      if (!inCode(t)) tokens.add(t);
    }
    for (final m in RegExp(r'(?<!\*)\*\*\*\*(?!\*)').allMatches(line)) {
      final t = _InlineToken(
        openStart: lineStart + m.start,
        contentStart: lineStart + m.start + 2,
        contentEnd: lineStart + m.start + 2,
        closeEnd: lineStart + m.end,
      );
      if (!inCode(t)) tokens.add(t);
    }
  } else {
    for (final m in RegExp(r'`([^`]+)`').allMatches(line)) {
      tokens.add(_InlineToken(
        openStart: lineStart + m.start,
        contentStart: lineStart + m.start + 1,
        contentEnd: lineStart + m.end - 1,
        closeEnd: lineStart + m.end,
      ));
    }
    for (final m in RegExp(r'(?<!`)``(?!`)').allMatches(line)) {
      tokens.add(_InlineToken(
        openStart: lineStart + m.start,
        contentStart: lineStart + m.start + 1,
        contentEnd: lineStart + m.start + 1,
        closeEnd: lineStart + m.end,
      ));
    }
  }
  tokens.sort((a, b) => a.openStart.compareTo(b.openStart));
  return tokens;
}

/// 选区片段是否已落在某个样式标记内（或完整覆盖其内容）：
/// 用于工具栏高亮判断，以及再次点击同一工具时取消样式。
bool _segmentCoversToken(int segStart, int segEnd, _InlineToken t) {
  final within = segStart >= t.contentStart && segEnd <= t.contentEnd;
  final includes = segStart <= t.openStart && segEnd >= t.closeEnd;
  final coversContent = segStart >= t.openStart &&
      segStart <= t.contentStart &&
      segEnd >= t.contentEnd &&
      segEnd <= t.closeEnd;
  return within || includes || coversContent;
}

/// 富文本编辑控制器：底层仍是普通文本（Markdown 轻标记，与旧笔记、云同步、
/// 分享模板完全兼容），但 [buildTextSpan] 会实时把标记渲染成可见样式，
/// 并把标记符号透明隐藏，编辑时所见即所得。
class NoteEditingController extends TextEditingController {
  NoteEditingController({super.text});

  // 行内代码 / 引用配色：统一取调色板的粉 / 紫（日间加深、夜间提亮）。
  Color get _codeLight => kAccentPink.light;
  Color get _codeDark => kAccentPink.dark;
  Color get _quoteLight => kAccentPurple.light;
  Color get _quoteDark => kAccentPurple.dark;

  @override
  TextSpan buildTextSpan({
    required BuildContext context,
    TextStyle? style,
    required bool withComposing,
  }) {
    final base = style ?? const TextStyle();
    final dark = noteDark(context);
    final codeColor = dark ? _codeDark : _codeLight;
    final quoteColor = dark ? _quoteDark : _quoteLight;
    final codeBg = codeColor.withValues(alpha: dark ? 0.18 : 0.10);

    final marker = base.copyWith(
      fontSize: 0.1,
      height: 1.0,
      color: Colors.transparent,
      fontWeight: FontWeight.w400,
      fontStyle: FontStyle.normal,
      decoration: TextDecoration.none,
      backgroundColor: Colors.transparent,
      letterSpacing: 0,
    );
    final headingStyle = base.copyWith(
      fontSize: (base.fontSize ?? 16) + 2,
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
          fontSize: (s.fontSize ?? (base.fontSize ?? 16)) - 1.5,
          fontWeight: FontWeight.w500,
          fontStyle: FontStyle.normal,
          color: codeColor,
          backgroundColor: codeBg,
        );

    final spans = <InlineSpan>[];

    void add(String text, TextStyle s) {
      if (text.isEmpty) return;
      spans.add(TextSpan(text: text, style: s));
    }

    // 行内解析：加粗与行内代码，未闭合的标记按普通文本显示（用户正在输入）。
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
            add('`', marker);
            if (end > i + 1) add(s.substring(i + 1, end), codeOf(lineStyle));
            add('`', marker);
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
            add('**', marker);
            if (end > i + 2) {
              addInline(s.substring(i + 2, end), boldOf(lineStyle),
                  allowBold: false);
            }
            add('**', marker);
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

      final hm = _headingPrefixRe.firstMatch(line);
      if (hm != null) {
        // 标题标记隐藏，内容放大加粗
        add(hm.group(0)!, marker);
        addInline(line.substring(hm.end), headingStyle);
        if (hasNewline) add('\n', base);
        continue;
      }

      final qm = _quotePrefixRe.firstMatch(line);
      if (qm != null) {
        // 引用：保留彩色「>」作为引用标识，正文整体着色 + 斜体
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

  // ------------------------------------------------------------------ 选区工具

  TextSelection _normalizedSelection(String text) {
    var start = selection.start;
    var end = selection.end;
    if (start < 0) start = text.length;
    if (end < 0) end = text.length;
    start = start.clamp(0, text.length);
    end = end.clamp(0, text.length);
    if (start > end) {
      final t = start;
      start = end;
      end = t;
    }
    return TextSelection(baseOffset: start, extentOffset: end);
  }

  /// 对当前行/选中行切换标题（`## `）或引用（`> `）前缀。
  void toggleHeading() => _toggleLinePrefix(_headingPrefixRe, '## ');
  void toggleQuote() => _toggleLinePrefix(_quotePrefixRe, '> ');

  bool get isHeadingActive => _currentLineMatches(_headingPrefixRe);
  bool get isQuoteActive => _currentLineMatches(_quotePrefixRe);

  bool _currentLineMatches(RegExp re) {
    final text = this.text;
    final sel = _normalizedSelection(text);
    final ls = _lineStartOf(text, sel.start);
    final le = _lineEndOf(text, ls);
    return re.hasMatch(text.substring(ls, le));
  }

  void _toggleLinePrefix(RegExp prefixRe, String prefix) {
    final text = this.text;
    final sel = _normalizedSelection(text);
    final start = sel.start;
    final end = sel.end;

    final lines = <({int start, int end, String text})>[];
    if (text.isEmpty) {
      lines.add((start: 0, end: 0, text: ''));
    } else {
      var cursor = _lineStartOf(text, start);
      final limit = (end > start && end > 0 && text.codeUnitAt(end - 1) == 0x0A)
          ? end - 1
          : end;
      while (true) {
        final le = _lineEndOf(text, cursor);
        lines.add((start: cursor, end: le, text: text.substring(cursor, le)));
        if (le >= text.length || le >= limit) break;
        cursor = le + 1;
      }
    }

    final nonEmpty = lines.where((l) => l.text.trim().isNotEmpty).toList();
    final allPrefixed = nonEmpty.isNotEmpty &&
        nonEmpty.every((l) => prefixRe.hasMatch(l.text));
    final edits = <_TextEdit>[];

    if (allPrefixed) {
      for (final l in nonEmpty) {
        final m = prefixRe.firstMatch(l.text);
        if (m != null && m.end > 0) {
          edits.add(_TextEdit(l.start, l.start + m.end, ''));
        }
      }
    } else {
      for (final l in lines) {
        final isCurrent = l.start <= start && start <= l.end;
        if (l.text.trim().isEmpty && !(sel.isCollapsed && isCurrent)) continue;
        if (prefixRe.hasMatch(l.text)) continue;
        edits.add(_TextEdit(l.start, l.start, prefix));
      }
    }
    if (edits.isEmpty) return;
    _applyEdits(text, edits, start, end);
  }

  // ------------------------------------------------------------------ 行内样式

  bool get isBoldActive => _isInlineActive('**');
  bool get isCodeActive => _isInlineActive('`');

  void toggleBold() => _toggleInline('**');
  void toggleCode() => _toggleInline('`');

  bool _isInlineActive(String mark) {
    final text = this.text;
    final sel = _normalizedSelection(text);
    if (sel.isCollapsed) {
      final ls = _lineStartOf(text, sel.start);
      final le = _lineEndOf(text, ls);
      final tokens = _tokensInLine(text.substring(ls, le), ls, mark);
      return tokens.any(
          (t) => sel.start >= t.contentStart && sel.start <= t.contentEnd);
    }
    final segs = _selectedLineSegments(text, sel.start, sel.end);
    for (final seg in segs) {
      var hasVisible = false;
      for (var i = seg.segStart; i < seg.segEnd; i++) {
        if (!_isSpaceCode(text.codeUnitAt(i))) {
          hasVisible = true;
          break;
        }
      }
      if (!hasVisible) continue;
      final tokens =
          _tokensInLine(text.substring(seg.lineStart, seg.lineEnd), seg.lineStart, mark);
      for (final t in tokens) {
        if (_segmentCoversToken(seg.segStart, seg.segEnd, t)) return true;
      }
      return false;
    }
    return false;
  }

  void _toggleInline(String mark) {
    final text = this.text;
    final sel = _normalizedSelection(text);

    // 光标（无选区）：在已有样式内则取消样式，否则插入一对空标记待输入
    if (sel.isCollapsed) {
      final ls = _lineStartOf(text, sel.start);
      final le = _lineEndOf(text, ls);
      final tokens = _tokensInLine(text.substring(ls, le), ls, mark);
      _InlineToken? covering;
      for (final t in tokens) {
        if (sel.start >= t.contentStart && sel.start <= t.contentEnd) {
          covering = t;
          break;
        }
      }
      if (covering != null) {
        _applyEdits(
          text,
          [
            _TextEdit(covering.openStart, covering.contentStart, ''),
            _TextEdit(covering.contentEnd, covering.closeEnd, ''),
          ],
          sel.start,
          sel.start,
        );
      } else {
        final insert = '$mark$mark';
        value = value.copyWith(
          text: text.replaceRange(sel.start, sel.start, insert),
          selection: TextSelection.collapsed(offset: sel.start + mark.length),
          composing: TextRange.empty,
        );
      }
      return;
    }

    // 有选区：按行切换（支持跨行选择，跳过空行）
    final segs = _selectedLineSegments(text, sel.start, sel.end);
    if (segs.isEmpty) return;
    final edits = <_TextEdit>[];
    for (final seg in segs) {
      final tokens =
          _tokensInLine(text.substring(seg.lineStart, seg.lineEnd), seg.lineStart, mark);
      _InlineToken? covering;
      for (final t in tokens) {
        if (_segmentCoversToken(seg.segStart, seg.segEnd, t)) {
          covering = t;
          break;
        }
      }
      if (covering != null) {
        edits.add(_TextEdit(covering.openStart, covering.contentStart, ''));
        edits.add(_TextEdit(covering.contentEnd, covering.closeEnd, ''));
      } else {
        var s = seg.segStart;
        var e = seg.segEnd;
        while (s < e && _isSpaceCode(text.codeUnitAt(s))) {
          s++;
        }
        while (e > s && _isSpaceCode(text.codeUnitAt(e - 1))) {
          e--;
        }
        if (s < e) {
          edits.add(_TextEdit(s, s, mark));
          edits.add(_TextEdit(e, e, mark));
        }
      }
    }
    if (edits.isEmpty) return;
    _applyEdits(text, edits, sel.start, sel.end);
  }

  List<({int lineStart, int lineEnd, int segStart, int segEnd})>
      _selectedLineSegments(String text, int start, int end) {
    final segs = <({int lineStart, int lineEnd, int segStart, int segEnd})>[];
    if (text.isEmpty) return segs;
    var cursor = _lineStartOf(text, start);
    while (true) {
      final le = _lineEndOf(text, cursor);
      final ss = math.max(start, cursor);
      final se = math.min(end, le);
      if (se > ss) {
        segs.add((lineStart: cursor, lineEnd: le, segStart: ss, segEnd: se));
      }
      if (le >= text.length || le >= end) break;
      cursor = le + 1;
    }
    return segs;
  }

  /// 应用一组不重叠的编辑（插入 / 删除标记），并按同一套偏移规则修正选区。
  void _applyEdits(String original, List<_TextEdit> edits, int selStart, int selEnd) {
    edits.sort((a, b) => a.start.compareTo(b.start));
    final cleaned = <_TextEdit>[];
    var lastEnd = -1;
    for (final e in edits) {
      if (e.start < lastEnd) continue;
      cleaned.add(e);
      lastEnd = e.end;
    }

    // 选区起点遇到插入点（如包裹加粗的左标记）时随之右移，落在新标记之后；
    // 选区终点遇到插入点（右标记）时保持原位，避免把结束标记也选进去。
    int mapOffset(int offset, {required bool isEnd}) {
      var delta = 0;
      for (final e in cleaned) {
        final d = e.replacement.length - (e.end - e.start);
        final isInsertion = e.start == e.end;
        if (e.end <= offset) {
          if (isInsertion && e.start == offset && isEnd) {
            // 选区终点停在插入的右标记之前
          } else {
            delta += d;
          }
        } else if (e.start < offset) {
          return e.start + delta + (offset - e.start).clamp(0, e.replacement.length);
        } else {
          break;
        }
      }
      return offset + delta;
    }

    final buf = StringBuffer();
    var cursor = 0;
    for (final e in cleaned) {
      buf.write(original.substring(cursor, e.start));
      buf.write(e.replacement);
      cursor = e.end;
    }
    buf.write(original.substring(cursor));
    final newText = buf.toString();
    final ns = mapOffset(selStart, isEnd: false).clamp(0, newText.length);
    final ne = mapOffset(selEnd, isEnd: true).clamp(0, newText.length);
    value = value.copyWith(
      text: newText,
      selection: TextSelection(baseOffset: ns, extentOffset: ne),
      composing: TextRange.empty,
    );
  }

  /// 粘贴剪贴板内容到光标处（替换当前选区）。
  Future<void> pasteAtCursor() async {
    final clip = await FlutterClipboard.paste();
    if (clip.isEmpty) return;
    final text = this.text;
    final sel = _normalizedSelection(text);
    final newText = text.replaceRange(sel.start, sel.end, clip);
    value = value.copyWith(
      text: newText,
      selection: TextSelection.collapsed(offset: sel.start + clip.length),
      composing: TextRange.empty,
    );
  }
}

class _TextEdit {
  const _TextEdit(this.start, this.end, this.replacement);
  final int start;
  final int end;
  final String replacement;
}

/// 隐藏标记的退格 / 前删保护：
/// 编辑器把 `**`、反引号、`## ` 透明隐藏了，如果用户退格恰好删在标记上，
/// 这里改成删除相邻的可见字符（标题则在行首退格时整段取消标题），
/// 避免标记被删坏后突然露出一堆原始符号。
class NoteEditGuardFormatter extends TextInputFormatter {
  const NoteEditGuardFormatter();

  @override
  TextEditingValue formatEditUpdate(
      TextEditingValue oldValue, TextEditingValue newValue) {
    // 输入法组词期间不干预
    if (oldValue.composing.isValid && !oldValue.composing.isCollapsed) {
      return newValue;
    }
    if (!oldValue.selection.isCollapsed) return newValue;
    final oldText = oldValue.text;
    final newText = newValue.text;
    if (newText.length != oldText.length - 1) return newValue;

    // 找到被删掉的那一个字符：以原光标为锚点判断是退格（删光标前）还是前删（删光标后），
    // 避免连续相同字符（如 `##`、`**`）时按公共前缀找错位置。
    final caret = oldValue.selection.start;
    int? delIndex;
    var isBackspace = false;
    if (caret > 0 &&
        oldText.replaceRange(caret - 1, caret, '') == newText) {
      delIndex = caret - 1;
      isBackspace = true;
    } else if (caret < oldText.length &&
        oldText.replaceRange(caret, caret + 1, '') == newText) {
      delIndex = caret;
    } else {
      return newValue;
    }
    final deleted = oldText.codeUnitAt(delIndex);

    // 1. 标题标记 `## ` 被删：整段取消标题
    final ls = _lineStartOf(oldText, delIndex);
    final le = _lineEndOf(oldText, ls);
    final line = oldText.substring(ls, le);
    final hm = _headingPrefixRe.firstMatch(line);
    if (hm != null && delIndex >= ls && delIndex < ls + hm.end) {
      final removed = oldText.replaceRange(ls, ls + hm.end, '');
      final newCaret = caret >= ls + hm.end ? caret - hm.end : ls;
      return TextEditingValue(
        text: removed,
        selection: TextSelection.collapsed(
            offset: newCaret.clamp(0, removed.length)),
      );
    }

    // 2. 加粗 / 行内代码的标记符号被删
    if (deleted == 0x2A /* * */ || deleted == 0x60 /* ` */) {
      final mark = deleted == 0x2A ? '**' : '`';
      final tokens = _tokensInLine(line, ls, mark);
      _InlineToken? token;
      for (final t in tokens) {
        if (t.containsMarker(delIndex)) {
          token = t;
          break;
        }
      }
      if (token != null) {
        final contentLen = token.contentEnd - token.contentStart;
        final inOpening = delIndex < token.contentStart;
        // 空标记对（如刚点加粗还没输入）：整对删掉
        if (contentLen == 0) {
          final removed =
              oldText.replaceRange(token.openStart, token.closeEnd, '');
          return TextEditingValue(
            text: removed,
            selection: TextSelection.collapsed(
                offset: token.openStart.clamp(0, removed.length)),
          );
        }
        int removeIndex;
        if (isBackspace) {
          if (inOpening) {
            // 光标在样式开头：优先删掉前一个可见字符；没有就把光标移到样式前
            if (token.openStart > 0) {
              removeIndex = token.openStart - 1;
            } else {
              return oldValue.copyWith(
                selection: const TextSelection.collapsed(offset: 0),
              );
            }
          } else {
            removeIndex = token.contentEnd - 1;
          }
        } else {
          if (inOpening) {
            removeIndex = token.contentStart;
          } else if (token.closeEnd < oldText.length) {
            removeIndex = token.closeEnd;
          } else {
            // 已经是行尾：把光标移到内容末尾，不破坏标记
            return oldValue.copyWith(
              selection: TextSelection.collapsed(offset: token.contentEnd),
            );
          }
        }
        final edited = oldText.replaceRange(removeIndex, removeIndex + 1, '');
        return TextEditingValue(
          text: edited,
          selection: TextSelection.collapsed(
              offset: removeIndex.clamp(0, edited.length)),
        );
      }
    }
    return newValue;
  }
}

// ---------------------------------------------------------------------------
// 共用组件
// ---------------------------------------------------------------------------

/// 笔记页统一胶囊标签（置顶 / 喜欢 / 日记 / 字数等）。
class NoteStatusPill extends StatelessWidget {
  const NoteStatusPill({
    super.key,
    required this.text,
    this.accent = kNoteAccent,
    this.icon,
  });

  final String text;
  final AppAccent accent;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final fg = accent.ink(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
      decoration: BoxDecoration(
        color: noteTint(context, accent),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 11, color: fg),
            const SizedBox(width: 3),
          ],
          Text(
            text,
            style: TextStyle(
              fontSize: 10.5,
              fontWeight: FontWeight.w600,
              color: fg,
              height: 1.2,
            ),
          ),
        ],
      ),
    );
  }
}

/// 顶部右侧「保存」胶囊按钮：新建页与编辑页共用同一套图标样式。
class NoteSavePill extends StatelessWidget {
  const NoteSavePill({super.key, required this.onPressed, this.label = '保存'});

  final VoidCallback onPressed;
  final String label;

  @override
  Widget build(BuildContext context) {
    final fg = kNoteAccent.on(context);
    return Semantics(
      button: true,
      label: label,
      excludeSemantics: true,
      child: Material(
        color: kNoteAccent.fill(context),
        shape: const StadiumBorder(),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onPressed,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 36),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.check_rounded, size: 16, color: fg),
                  const SizedBox(width: 4),
                  Text(
                    label,
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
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

/// 笔记正文编辑卡片：标题行（图标 + 正文 + 状态胶囊 + 字数）+ 所见即所得输入区。
class NoteEditorCard extends StatefulWidget {
  const NoteEditorCard({
    super.key,
    required this.controller,
    this.hint = '现在的想法是...',
    this.autofocus = false,
    this.minLines = 11,
    this.statusPills = const [],
    this.saveState,
    this.images = const [],
    this.onRemoveImage,
    this.onTapImage,
  });

  final NoteEditingController controller;
  final String hint;
  final bool autofocus;
  final int minLines;
  final List<Widget> statusPills;

  /// 编辑页显示自动保存状态（如「已保存」）；新建页为空。
  final String? saveState;

  /// 当前笔记的图片附件（本机路径）
  final List<String> images;
  final ValueChanged<int>? onRemoveImage;
  final ValueChanged<int>? onTapImage;

  @override
  State<NoteEditorCard> createState() => _NoteEditorCardState();
}

class _NoteEditorCardState extends State<NoteEditorCard> {
  late final FocusNode _focusNode;
  bool _focused = false;

  @override
  void initState() {
    super.initState();
    _focusNode = FocusNode()..addListener(_onFocusChanged);
  }

  void _onFocusChanged() {
    if (!mounted) return;
    if (_focused != _focusNode.hasFocus) {
      setState(() => _focused = _focusNode.hasFocus);
    }
  }

  @override
  void dispose() {
    _focusNode.removeListener(_onFocusChanged);
    _focusNode.dispose();
    super.dispose();
  }

  /// 字数统计：不计空白与 Markdown 标记符号，只数正文里真正看到的字符。
  int get _charCount {
    final plain = widget.controller.text
        .replaceAll(RegExp(r'^#{1,6}[ \t]+', multiLine: true), '')
        .replaceAll(RegExp(r'^[ \t]*>[ \t]?', multiLine: true), '')
        .replaceAll('**', '')
        .replaceAll('`', '')
        .replaceAll(RegExp(r'\s+'), '');
    return plain.runes.length;
  }

  @override
  Widget build(BuildContext context) {
    final dark = noteDark(context);
    const accent = kNoteAccent;
    final accentInk = accent.ink(context);

    return GlassPanel(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
      borderRadius: 18,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 30,
                height: 30,
                decoration: BoxDecoration(
                  color: noteTint(context, accent),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(Icons.notes_rounded,
                    size: 18, color: kNoteAccent.ink(context)),
              ),
              const SizedBox(width: 9),
              Text(
                '正文',
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 0.2,
                  color: noteInk(context),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Wrap(
                  spacing: 5,
                  runSpacing: 4,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: widget.statusPills,
                ),
              ),
              const SizedBox(width: 6),
              AnimatedBuilder(
                animation: widget.controller,
                builder: (context, _) => NoteStatusPill(
                  text: '$_charCount 字',
                  accent: kAccentGrey,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          AnimatedContainer(
            duration: const Duration(milliseconds: 160),
            padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
            decoration: BoxDecoration(
              color: glassFill(context),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: _focused
                    ? accent.base.withValues(alpha: dark ? 0.70 : 0.55)
                    : accent.base.withValues(alpha: dark ? 0.12 : 0.10),
                width: _focused ? 1.5 : 1,
              ),
            ),
            child: TextSelectionTheme(
              data: TextSelectionThemeData(
                cursorColor: accentInk,
                selectionColor:
                    accent.base.withValues(alpha: dark ? 0.42 : 0.26),
                selectionHandleColor: accentInk,
              ),
              child: TextField(
                controller: widget.controller,
                focusNode: _focusNode,
                autofocus: widget.autofocus,
                minLines: widget.minLines,
                maxLines: null,
                keyboardType: TextInputType.multiline,
                textCapitalization: TextCapitalization.sentences,
                inputFormatters: const [NoteEditGuardFormatter()],
                style: TextStyle(
                  fontSize: 16,
                  height: 1.75,
                  color: noteInk(context),
                  fontWeight: FontWeight.w400,
                ),
                decoration: InputDecoration(
                  isDense: true,
                  border: InputBorder.none,
                  hintText: widget.hint,
                  hintStyle: TextStyle(
                    fontSize: 15,
                    color: noteSub(context),
                    fontWeight: FontWeight.w400,
                  ),
                  contentPadding: EdgeInsets.zero,
                ),
              ),
            ),
          ),
          if (widget.images.isNotEmpty) ...[
            const SizedBox(height: 10),
            NoteAttachmentGrid(
              paths: widget.images,
              thumbSize: 92,
              onTap: widget.onTapImage == null
                  ? null
                  : (i) => widget.onTapImage!(i),
              onRemove: widget.onRemoveImage == null
                  ? null
                  : (i) => widget.onRemoveImage!(i),
            ),
          ],
          const SizedBox(height: 9),
          Row(
            children: [
              Icon(Icons.auto_awesome_rounded,
                  size: 12, color: noteSub(context)),
              const SizedBox(width: 4),
              Expanded(
                child: Text(
                  '选中文字点下方工具，样式即点即显',
                  style: TextStyle(fontSize: 10.5, color: noteSub(context)),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              if (widget.saveState != null) ...[
                Icon(Icons.cloud_done_rounded,
                    size: 13, color: kNoteAccent.ink(context)),
                const SizedBox(width: 3),
                Text(
                  widget.saveState!,
                  style: TextStyle(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w600,
                    color: noteSub(context),
                  ),
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }
}

/// 底部固定格式工具栏：新建页与编辑页共用，全部统一为 Material Rounded 图标。
class NoteFormatBar extends StatelessWidget {
  const NoteFormatBar({
    super.key,
    required this.controller,
    this.onPickImage,
  });

  final NoteEditingController controller;

  /// 添加图片附件（为空时不显示「图片」按钮）
  final VoidCallback? onPickImage;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      top: false,
      child: GlassPanel(
        margin: const EdgeInsets.fromLTRB(12, 4, 12, 10),
        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
        borderRadius: 16,
        child: AnimatedBuilder(
          animation: controller,
          builder: (context, _) {
            return Row(
              children: [
                _button(
                  context,
                  icon: Icons.title_rounded,
                  label: '标题',
                  active: controller.isHeadingActive,
                  onTap: controller.toggleHeading,
                ),
                _button(
                  context,
                  icon: Icons.format_bold_rounded,
                  label: '加粗',
                  active: controller.isBoldActive,
                  onTap: controller.toggleBold,
                ),
                _button(
                  context,
                  icon: Icons.format_quote_rounded,
                  label: '引用',
                  active: controller.isQuoteActive,
                  onTap: controller.toggleQuote,
                ),
                _button(
                  context,
                  icon: Icons.code_rounded,
                  label: '代码',
                  active: controller.isCodeActive,
                  onTap: controller.toggleCode,
                ),
                if (onPickImage != null)
                  _button(
                    context,
                    icon: Icons.image_rounded,
                    label: '图片',
                    active: false,
                    onTap: onPickImage!,
                  ),
                _button(
                  context,
                  icon: Icons.content_paste_rounded,
                  label: '粘贴',
                  active: false,
                  onTap: () => controller.pasteAtCursor(),
                ),
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _button(
    BuildContext context, {
    required IconData icon,
    required String label,
    required bool active,
    required VoidCallback onTap,
  }) {
    final color = active ? kNoteAccent.ink(context) : noteSub(context);
    return Expanded(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 2),
        child: Material(
          color: active ? noteTint(context, kNoteAccent) : Colors.transparent,
          borderRadius: BorderRadius.circular(11),
          child: InkWell(
            borderRadius: BorderRadius.circular(11),
            canRequestFocus: false,
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(icon, size: 20, color: color),
                  const SizedBox(height: 2),
                  Text(
                    label,
                    style: TextStyle(
                      fontSize: 10,
                      fontWeight: active ? FontWeight.w700 : FontWeight.w500,
                      color: color,
                      height: 1.1,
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