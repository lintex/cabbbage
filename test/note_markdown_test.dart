import 'package:cabbbage/components/my_markdown_text.dart';
import 'package:cabbbage/components/my_read_more_text.dart';
import 'package:cabbbage/theme/app_colors.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

String _plain(InlineSpan span) {
  final buffer = StringBuffer();
  void walk(InlineSpan s) {
    if (s is TextSpan) {
      if (s.text != null) buffer.write(s.text);
      for (final child in s.children ?? const <InlineSpan>[]) {
        walk(child);
      }
    }
  }

  walk(span);
  return buffer.toString();
}

List<TextSpan> _leaves(InlineSpan span) {
  final out = <TextSpan>[];
  void walk(InlineSpan s) {
    if (s is! TextSpan) return;
    final text = s.text;
    if (text != null && text.isNotEmpty) out.add(s);
    for (final child in s.children ?? const <InlineSpan>[]) {
      walk(child);
    }
  }

  walk(span);
  return out;
}

void main() {
  group('笔记只读 Markdown 渲染', () {
    const base = TextStyle(fontSize: 16);

    test('标题、加粗、行内代码、引用的标记符号都不显示，且样式与编辑页一致', () {
      final span = buildNoteMarkdownSpan(
        text: '## 最浪漫的事\n**秘密**和`代码`\n> 引用的话',
        baseStyle: base,
        dark: false,
      );
      expect(_plain(span), '最浪漫的事\n秘密和代码\n> 引用的话');

      final leaves = _leaves(span);
      final heading = leaves.firstWhere((s) => s.text == '最浪漫的事');
      // 标题样式与编辑页一致：基础字号 +2、字重 w700
      expect(heading.style?.fontSize, 18);
      expect(heading.style?.fontWeight, FontWeight.w700);

      final bold = leaves.firstWhere((s) => s.text == '秘密');
      expect(bold.style?.fontWeight, FontWeight.w800);

      final code = leaves.firstWhere((s) => s.text == '代码');
      expect(code.style?.fontFamily, 'monospace');

      final quoteMark = leaves.firstWhere((s) => s.text!.startsWith('>'));
      expect(quoteMark.style?.color, kAccentPurple.light);
      final quoteText = leaves.firstWhere((s) => s.text == '引用的话');
      expect(quoteText.style?.fontStyle, FontStyle.italic);
    });

    test('深色模式下代码与引用使用深色配色', () {
      final span = buildNoteMarkdownSpan(
        text: '`code`\n> quote',
        baseStyle: base,
        dark: true,
      );
      final leaves = _leaves(span);
      expect(
          leaves.firstWhere((s) => s.text == 'code').style?.color,
          kAccentPink.dark);
      expect(
          leaves.firstWhere((s) => s.text == 'quote').style?.color,
          kAccentPurple.dark);
    });

    test('未闭合的标记按普通文本显示', () {
      final span = buildNoteMarkdownSpan(
        text: '**还没写完',
        baseStyle: base,
        dark: false,
      );
      expect(_plain(span), '**还没写完');
    });

    test('搜索关键词高亮：命中片段带高亮样式，其余文字保持原样', () {
      const highlightColor = Color(0xFF5B4AD9);
      final span = buildNoteMarkdownSpan(
        text: 'Even when life seems uncertain, keep padding.#英语',
        baseStyle: base,
        dark: false,
        highlightQuery: 'w',
        highlightColor: highlightColor,
      );
      expect(_plain(span), 'Even when life seems uncertain, keep padding.#英语');
      final hits = _leaves(span)
          .where((s) => s.style?.color == highlightColor)
          .toList();
      expect(hits.map((s) => s.text!.toLowerCase()).join(), 'w');
      for (final h in hits) {
        expect(h.style?.fontWeight, FontWeight.w800);
        expect(h.text!.toLowerCase(), 'w');
      }
    });

    test('搜索关键词高亮在 Markdown 标记隐藏后同样生效（忽略大小写）', () {
      const highlightColor = Color(0xFF5B4AD9);
      final span = buildNoteMarkdownSpan(
        text: '## 标题 Keep\n**Keep** 和 `keep`',
        baseStyle: base,
        dark: false,
        highlightQuery: 'KEEP',
        highlightColor: highlightColor,
      );
      expect(_plain(span), '标题 Keep\nKeep 和 keep');
      final hits = _leaves(span)
          .where((s) => s.style?.color == highlightColor)
          .map((s) => s.text)
          .join('|');
      expect(hits, 'Keep|Keep|keep');
    });

    test('notePreviewText 去掉各类标记并压成单行', () {
      expect(
        notePreviewText('## 最浪漫的事\n\n**秘密** 和 `代码`\n> 引用'),
        '最浪漫的事 秘密 和 代码 引用',
      );
      expect(notePreviewText('普通的一句话'), '普通的一句话');
    });

    testWidgets('MyMarkdownText 完整展示时不会露出 ## 标记', (tester) async {
      await tester.pumpWidget(const MaterialApp(
        home: Scaffold(
          body: MyMarkdownText('## 最浪漫的事\n**秘密**'),
        ),
      ));
      expect(find.textContaining('最浪漫的事', findRichText: true),
          findsOneWidget);
      final rich = tester
          .widget<RichText>(find.descendant(
              of: find.byType(MyMarkdownText),
              matching: find.byType(RichText)));
      expect(_plain(rich.text), '最浪漫的事\n秘密');
    });

    testWidgets('MyReadMoreText 高亮搜索关键词', (tester) async {
      const highlightColor = Color(0xFF5B4AD9);
      await tester.pumpWidget(const MaterialApp(
        home: Scaffold(
          body: SizedBox(
            width: 320,
            child: MyReadMoreText(
              'Even when life seems uncertain, keep padding.#英语',
              highlightQuery: 'w',
              highlightColor: highlightColor,
            ),
          ),
        ),
      ));
      final rich = tester.widget<RichText>(
        find.descendant(
          of: find.byType(MyReadMoreText),
          matching: find.byType(RichText),
        ),
      );
      final hits = _leaves(rich.text)
          .where((s) => s.style?.color == highlightColor)
          .map((s) => s.text!.toLowerCase())
          .join();
      expect(hits, 'w');
    });

    testWidgets('MyReadMoreText 长文折叠后显示「… 展开」', (tester) async {
      final longText = List.generate(12, (i) => '第${i + 1}行 **加粗文字**').join('\n');
      await tester.pumpWidget(MaterialApp(
        home: Scaffold(
          body: SizedBox(width: 220, child: MyReadMoreText(longText)),
        ),
      ));
      expect(find.textContaining('展开', findRichText: true), findsOneWidget);
      final rich = tester.widget<RichText>(
        find.descendant(
          of: find.byType(MyReadMoreText),
          matching: find.byType(RichText),
        ),
      );
      final shown = _plain(rich.text);
      expect(shown.contains('**'), isFalse);
      expect(shown.contains('第12行'), isFalse);
    });

    testWidgets('MyReadMoreText 点击「展开」后显示全文和「收起」，不触发外层卡片点击',
        (tester) async {
      final longText = List.generate(12, (i) => '第${i + 1}行 **加粗文字**').join('\n');
      var cardTapped = false;
      await tester.pumpWidget(MaterialApp(
        home: Scaffold(
          body: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () => cardTapped = true,
            child: SizedBox(width: 220, child: MyReadMoreText(longText)),
          ),
        ),
      ));
      await tester.tapOnText(find.textRange.ofSubstring('展开'));
      await tester.pump();
      expect(cardTapped, isFalse);
      expect(find.textContaining('收起', findRichText: true), findsOneWidget);
      final rich = tester.widget<RichText>(
        find.descendant(
          of: find.byType(MyReadMoreText),
          matching: find.byType(RichText),
        ),
      );
      expect(_plain(rich.text).contains('第12行'), isTrue);
    });
  });
}