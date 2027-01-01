import 'package:cabbbage/components/my_auto_load_more.dart';
import 'package:cabbbage/components/my_card.dart';
import 'package:cabbbage/models/database.dart';
import 'package:cabbbage/models/note.dart';
import 'package:cabbbage/pages/note_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';

/// 笔记页测试用的简化数据库：不接触 Isar，只保留列表数据和页面用到的接口。
class _FakeDatabase extends Database {
  @override
  Future<void> fetchNotes({bool refreshDayCounts = false}) async {}
}

void main() {
  tearDown(Get.reset);

  testWidgets('笔记页开始搜索时保留搜索框状态，不打断拼音输入法组合输入', (tester) async {
    tester.view.physicalSize = const Size(390 * 3, 1200 * 3);
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final fake = _FakeDatabase();
    fake.currentNotes.add(Note()
      ..text = 'Even when life seems uncertain, keep padding.#英语'
      ..cabId = 250
      ..createdTime = DateTime(2027, 1, 1));
    Get.put<Database>(fake);

    await tester.pumpWidget(const GetMaterialApp(home: NotePage()));
    await tester.pump();

    await tester.tap(find.byType(TextField));
    await tester.pump();
    final stateBefore = tester.state<EditableTextState>(find.byType(EditableText));

    // 模拟拼音输入法：刚输入第一个字母 w，处于组合态（composing）
    tester.testTextInput.updateEditingValue(const TextEditingValue(
      text: 'w',
      selection: TextSelection.collapsed(offset: 1),
      composing: TextRange(start: 0, end: 1),
    ));
    await tester.pump();

    // 开始搜索（_query 从空变为非空）后：搜索框所在层级不变、输入框 State 不重建、组合态保留
    expect(find.byType(MyAutoLoadMore), findsOneWidget);
    expect(
      tester.state<EditableTextState>(find.byType(EditableText)),
      same(stateBefore),
    );
    expect(stateBefore.textEditingValue.text, 'w');
    expect(stateBefore.textEditingValue.composing, const TextRange(start: 0, end: 1));

    // 等防抖结束、搜索结果刷新后仍保持
    await tester.pump(const Duration(milliseconds: 250));
    await tester.pump();
    expect(find.byType(MyAutoLoadMore), findsOneWidget);
    expect(
      tester.state<EditableTextState>(find.byType(EditableText)),
      same(stateBefore),
    );
    expect(stateBefore.textEditingValue.composing, const TextRange(start: 0, end: 1));
  });

  testWidgets('笔记搜索结果卡片高亮搜索关键词', (tester) async {
    const highlightColor = Color(0xFF5B4AD9);
    final note = Note()
      ..text = 'Even when life seems uncertain, keep padding.#英语'
      ..cabId = 250;
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: MyCard(
          note: note,
          highlightQuery: 'w',
          highlightColor: highlightColor,
        ),
      ),
    ));

    final highlighted = <String>[];
    void walk(InlineSpan span) {
      if (span is! TextSpan) return;
      if (span.text != null &&
          span.text!.isNotEmpty &&
          span.style?.color == highlightColor) {
        highlighted.add(span.text!);
      }
      for (final child in span.children ?? const <InlineSpan>[]) {
        walk(child);
      }
    }

    final richTexts = tester.widgetList<RichText>(
      find.descendant(of: find.byType(MyCard), matching: find.byType(RichText)),
    );
    for (final rich in richTexts) {
      walk(rich.text);
    }
    expect(highlighted.map((t) => t.toLowerCase()).join(), 'w');
  });
}
