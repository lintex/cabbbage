import 'dart:io';

import 'package:cabbbage/components/my_app_bar.dart';
import 'package:cabbbage/components/my_quote_footer.dart';
import 'package:cabbbage/components/my_read_more_text.dart';
import 'package:cabbbage/models/note.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';

class NoteDetailPage extends StatelessWidget {
  const NoteDetailPage({super.key});

  @override
  Widget build(BuildContext context) {
    final Note note = Get.arguments;
    final scheme = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: const MyAppBar(title: '笔记详情'),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: note.cabId == 8 && note.text.isNotEmpty
            ? Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(12),
                    child: Image.file(
                      File(note.text),
                      width: double.infinity,
                      fit: BoxFit.contain,
                      errorBuilder: (context, error, stackTrace) => Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(24),
                        decoration: BoxDecoration(
                          color: scheme.primary,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Text(
                          '图片文件不存在或已被清理\n${note.text}',
                          style: TextStyle(fontSize: 12, color: scheme.tertiary),
                        ),
                      ),
                    ),
                  ),
                ],
              )
            : Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  MyReadMoreText(note.text, trimLines: 15),
                  // 随机语录：滚动内容最后一项
                  const MyQuoteFooter(),
                ],
              ),
      ),
    );
  }
}
