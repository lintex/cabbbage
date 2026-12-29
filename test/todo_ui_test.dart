import 'package:cabbbage/components/my_checkbox.dart';
import 'package:cabbbage/components/todo_editor_dialog.dart';
import 'package:cabbbage/theme/theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';

Widget _wrap(Widget child, {double textScale = 1.0}) {
  return MaterialApp(
    theme: lightMode,
    home: Builder(
      builder: (context) => MediaQuery(
        data: MediaQuery.of(context)
            .copyWith(textScaler: TextScaler.linear(textScale)),
        child: Scaffold(
          body: Center(
            child: SizedBox(width: 300, child: child),
          ),
        ),
      ),
    ),
  );
}

void main() {
  group('待办选择框与文字对齐', () {
    for (final scale in [0.88, 1.0, 1.16]) {
      testWidgets('单行文字与选择框垂直居中（字号档位 $scale）', (tester) async {
        await tester.pumpWidget(_wrap(
          const MyCheckbox(
            taskCompleted: false,
            noteId: 1,
            text: '玻璃界面',
            fullText: true,
          ),
          textScale: scale,
        ));
        final checkboxCenter = tester.getCenter(find.byKey(const ValueKey('my-checkbox-circle'))).dy;
        final textCenter = tester.getCenter(find.text('玻璃界面')).dy;
        expect((checkboxCenter - textCenter).abs(), lessThan(0.6));
      });
    }

    testWidgets('多行文字与第一行垂直居中', (tester) async {
      const text = '比赛助手删除按钮移到修改页面，单独增加比赛详情页面';
      await tester.pumpWidget(_wrap(
        const MyCheckbox(
          taskCompleted: false,
          noteId: 1,
          text: text,
          fullText: true,
        ),
      ));
      final checkboxCenter = tester.getCenter(find.byKey(const ValueKey('my-checkbox-circle'))).dy;
      final paragraph = tester.renderObject<RenderParagraph>(find.text(text));
      final firstCharBox = paragraph.getBoxesForSelection(
        const TextSelection(baseOffset: 0, extentOffset: 1),
      ).first;
      final firstLineCenter =
          paragraph.localToGlobal(firstCharBox.toRect().center).dy;
      expect((checkboxCenter - firstLineCenter).abs(), lessThan(0.6));
    });

    testWidgets('点击文字触发 onTap', (tester) async {
      var tapped = 0;
      await tester.pumpWidget(_wrap(
        MyCheckbox(
          taskCompleted: false,
          noteId: 1,
          text: '玻璃界面',
          fullText: true,
          onTap: () => tapped++,
        ),
      ));
      await tester.tap(find.text('玻璃界面'));
      expect(tapped, 1);
    });
  });

  group('待办编辑弹窗', () {
    testWidgets('空内容拦截、保存返回文字、取消返回 null', (tester) async {
      String? result = 'sentinel';
      await tester.pumpWidget(MaterialApp(
        theme: lightMode,
        home: Scaffold(
          body: Builder(
            builder: (context) => TextButton(
              onPressed: () async {
                result = await showTodoEditorDialog(
                  context,
                  initialText: '原待办',
                  isEdit: true,
                );
              },
              child: const Text('open'),
            ),
          ),
        ),
      ));

      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();

      // 小号标题 + 大号输入框
      final title = tester.widget<Text>(find.text('编辑待办'));
      expect(title.style?.fontSize, 14);
      final field = tester.widget<TextField>(find.byType(TextField));
      expect(field.style?.fontSize, 18);
      expect(field.controller?.text, '原待办');
      expect(field.controller?.selection.baseOffset, 3);

      // 不能用文字按钮，底部是按钮
      expect(find.widgetWithText(FilledButton, '取消'), findsOneWidget);
      expect(find.widgetWithText(FilledButton, '保存'), findsOneWidget);

      // 清空后点保存：提示错误、弹窗不关闭
      await tester.enterText(find.byType(TextField), '   ');
      await tester.tap(find.widgetWithText(FilledButton, '保存'));
      await tester.pumpAndSettle();
      expect(find.text('待办内容不能为空'), findsOneWidget);
      expect(find.byType(Dialog), findsOneWidget);

      // 输入内容后保存
      await tester.enterText(find.byType(TextField), '  新待办内容  ');
      await tester.tap(find.widgetWithText(FilledButton, '保存'));
      await tester.pumpAndSettle();
      expect(result, '新待办内容');
      expect(find.byType(Dialog), findsNothing);

      // 再次打开并点取消
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(FilledButton, '取消'));
      await tester.pumpAndSettle();
      expect(result, isNull);
    });
  });
}