import 'dart:math';

import 'package:cabbbage/components/my_markdown_text.dart';
import 'package:cabbbage/models/database.dart';
import 'package:cabbbage/models/note.dart';
import 'package:flutter/material.dart';
import 'package:isar/isar.dart';

/// 全局随机语录的文字内容：从「笔记」（cabId > 249）里随机取一条。
///
/// 语录不再是固定在屏幕底部的横条，而是作为各页面滚动列表的最后一项显示
/// （见 [MyQuoteFooter]），所以这里只用一份全局状态，页面按需监听即可。
final ValueNotifier<String> myQuoteText = ValueNotifier<String>('');

final Random _quoteRandom = Random();

/// 底部随机语录最多展示的字数，超出后截断并加省略号。
const int kQuotePreviewMaxChars = 20;

/// 提取一条笔记用于底部随机语录的预览文本：
/// 1. 只取笔记的第一行（跳过开头的空行）；
/// 2. 该行有多个句子时，只取第一句话（到第一个句末标点为止）；
/// 3. 超过 [maxChars] 个字时截断并加省略号「…」。
String quotePreviewFromNote(String raw, {int maxChars = kQuotePreviewMaxChars}) {
  // 1. 第一行非空内容（先去掉 Markdown 标记，避免语录里露出 ## / ** 等符号）
  String line = '';
  for (final l in raw.split(RegExp(r'\r?\n|\r'))) {
    final t = notePreviewText(l);
    if (t.isNotEmpty) {
      line = t;
      break;
    }
  }
  if (line.isEmpty) return '';

  // 2. 第一句话：中文句末标点，或后面跟空白/行尾的英文句点
  String sentence = line;
  final m = RegExp(r'^.*?(?:[。！？!?]+|\.(?=\s|$))').firstMatch(line);
  if (m != null) sentence = m.group(0)!.trim();
  if (sentence.isEmpty) return '';

  // 3. 超过 maxChars 个字截断并加省略号（按 Unicode 字符计数，避免拆坏 emoji）
  final runes = sentence.runes.toList();
  if (runes.length <= maxChars) return sentence;
  final head = String.fromCharCodes(runes.take(maxChars)).trimRight();
  return '$head…';
}

/// 重新随机取一条语录写入 [myQuoteText]。
/// 路由切换、回到前台、首次启动时调用。
Future<void> refreshMyQuote() async {
  try {
    final notes = await Database.isar.notes
        .filter()
        .cabIdGreaterThan(249)
        .findAll();
    final texts = <String>[];
    for (final n in notes) {
      final t = quotePreviewFromNote(n.text);
      if (t.isNotEmpty) texts.add(t);
    }
    myQuoteText.value =
        texts.isEmpty ? '' : texts[_quoteRandom.nextInt(texts.length)];
  } catch (_) {
    // Isar 尚未就绪等异常：这次不显示即可
  }
}

/// 回到前台时换一句（保持原来「重启/回到 App 会换一条」的手感）。
class QuoteLifecycleObserver with WidgetsBindingObserver {
  const QuoteLifecycleObserver();

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) refreshMyQuote();
  }
}

/// 随机语录：放在页面滚动内容的最后，随页面一起滚动，不再固定吸底。
/// 只展示笔记的第一行/第一句话，超过 20 个字自动截断加省略号；单行居中，使用默认系统字体。
class MyQuoteFooter extends StatelessWidget {
  const MyQuoteFooter({
    super.key,
    this.padding = const EdgeInsets.fromLTRB(34, 18, 34, 24),
  });

  /// 在列表里作为一项时按需调整上下留白。
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return ValueListenableBuilder<String>(
      valueListenable: myQuoteText,
      builder: (context, quote, _) {
        if (quote.isEmpty) return const SizedBox.shrink();
        return Padding(
          padding: padding,
          child: SizedBox(
            width: double.infinity,
            child: Text(
              quote,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 12,
                color: scheme.tertiary,
              ),
            ),
          ),
        );
      },
    );
  }
}