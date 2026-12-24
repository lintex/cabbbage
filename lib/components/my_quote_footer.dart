import 'dart:math';

import 'package:cabbbage/models/database.dart';
import 'package:cabbbage/models/note.dart';
import 'package:flutter/material.dart';
import 'package:isar/isar.dart';

/// 全局底部随机语录的 key，路由切换时通过它换一句。
final GlobalKey<MyQuoteFooterState> myQuoteFooterKey =
    GlobalKey<MyQuoteFooterState>();

/// 全局底部随机语录：从「笔记」（cabId > 249）里随机取一条文字，
/// 不加引号、单行显示，过长自动省略为 "..."。
class MyQuoteFooter extends StatefulWidget {
  const MyQuoteFooter({super.key});

  @override
  State<MyQuoteFooter> createState() => MyQuoteFooterState();
}

class MyQuoteFooterState extends State<MyQuoteFooter>
    with WidgetsBindingObserver {
  final Random _random = Random();
  String _quote = '';

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _pick();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // 回到前台时换一句
    if (state == AppLifecycleState.resumed) _pick();
  }

  /// 重新随机取一条（路由切换时调用）
  void repick() => _pick();

  Future<void> _pick() async {
    try {
      final notes = await Database.isar.notes
          .filter()
          .cabIdGreaterThan(249)
          .findAll();
      final texts = <String>[];
      for (final n in notes) {
        final t = n.text.replaceAll(RegExp(r'\s+'), ' ').trim();
        if (t.isNotEmpty) texts.add(t);
      }
      if (!mounted) return;
      if (texts.isEmpty) {
        if (_quote.isNotEmpty) setState(() => _quote = '');
        return;
      }
      setState(() => _quote = texts[_random.nextInt(texts.length)]);
    } catch (_) {
      // Isar 尚未就绪等异常：这次不显示即可
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_quote.isEmpty) return const SizedBox.shrink();
    // 弹出键盘时隐藏，避免夹在键盘上方
    if (MediaQuery.of(context).viewInsets.bottom > 0) {
      return const SizedBox.shrink();
    }
    final scheme = Theme.of(context).colorScheme;
    return Material(
      color: scheme.surface,
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(34, 6, 34, 6),
          child: SizedBox(
            width: double.infinity,
            child: Text(
              _quote,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 12,
                color: scheme.tertiary,
                fontFamily: '字语相思体',
              ),
            ),
          ),
        ),
      ),
    );
  }
}