import 'dart:io';

import 'package:cabbbage/components/my_input_field.dart';
import 'package:cabbbage/controllers/health_controller.dart';
import 'package:cabbbage/models/health_models.dart';
import 'package:cabbbage/pages/healthPage/diet_tab.dart';
import 'package:cabbbage/pages/healthPage/exercise_tab.dart';
import 'package:cabbbage/pages/healthPage/health_style.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:get_storage/get_storage.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    final dir = Directory.systemTemp.createTempSync('cabbbage_health_autosave');
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
      const MethodChannel('plugins.flutter.io/path_provider'),
      (call) async => dir.path,
    );
    await GetStorage.init();
  });

  tearDown(() {
    Get.reset();
  });

  testWidgets('锻炼记录输入后自动保存，无需保存按钮', (tester) async {
    tester.view.physicalSize = const Size(390 * 3, 1400 * 3);
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final c = Get.put(HealthController());
    await tester.pumpWidget(const MaterialApp(home: Scaffold(body: ExerciseTab())));
    await tester.pump();

    expect(find.text('保存当天锻炼'), findsNothing);
    expect(find.text('更新当天锻炼'), findsNothing);

    final field = find.descendant(
      of: find.byWidgetPredicate(
          (w) => w is HealthMetricField && w.label == '俯卧撑'),
      matching: find.byType(TextField),
    );
    await tester.ensureVisible(field);
    await tester.enterText(field, '25');
    await tester.pump(const Duration(milliseconds: 600));
    await tester.pump();

    final today = c.exerciseOf(
        '${DateTime.now().year}-${DateTime.now().month.toString().padLeft(2, '0')}-${DateTime.now().day.toString().padLeft(2, '0')}');
    expect(today, isNotNull);
    expect(today!.pushups, 25);
    expect(today.logs.single.type, ExerciseLog.typePushups);
    expect(today.logs.single.value, 25);

    // 修改已有数值同样自动保存；短时间内的连续输入合并成同一条记录
    await tester.enterText(field, '30');
    await tester.pump(const Duration(milliseconds: 600));
    await tester.pump();
    final updated = c.exerciseOf(today.date)!;
    expect(updated.pushups, 30);
    expect(updated.logs.length, 1);
    expect(updated.logs.single.value, 30);
  });

  testWidgets('饮食记录修改食物后自动保存，无需保存按钮', (tester) async {
    tester.view.physicalSize = const Size(390 * 3, 1800 * 3);
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final c = Get.put(HealthController());
    await tester.pumpWidget(const MaterialApp(home: Scaffold(body: DietTab())));
    await tester.pump();

    expect(find.text('保存当天饮食'), findsNothing);
    expect(find.text('更新当天饮食'), findsNothing);

    final foodField = find.descendant(
      of: find.byWidgetPredicate(
          (w) => w is MyInputField && w.label == '早餐食物'),
      matching: find.byType(TextField),
    );
    await tester.ensureVisible(foodField);
    await tester.enterText(foodField, '鸡蛋牛奶');
    await tester.pump(const Duration(milliseconds: 550));
    await tester.pump();

    final today = c.dietOf(
        '${DateTime.now().year}-${DateTime.now().month.toString().padLeft(2, '0')}-${DateTime.now().day.toString().padLeft(2, '0')}');
    expect(today, isNotNull);
    expect(today!.breakfastFood, '鸡蛋牛奶');
  });

  testWidgets('锻炼输入框聚焦清空占位的 0，失焦且为空时恢复 0', (tester) async {
    tester.view.physicalSize = const Size(390 * 3, 1400 * 3);
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final ctl = TextEditingController(text: '0');
    addTearDown(ctl.dispose);
    final focus = FocusNode();
    addTearDown(focus.dispose);

    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: HealthMetricField(
          controller: ctl,
          focusNode: focus,
          label: '俯卧撑',
          accent: kExercisePush,
        ),
      ),
    ));
    await tester.pump();

    expect(ctl.text, '0');

    // 聚焦：里面的 0 被去掉
    focus.requestFocus();
    await tester.pump();
    expect(ctl.text, isEmpty);

    // 失焦且没填内容：恢复成 0
    focus.unfocus();
    await tester.pump();
    expect(ctl.text, '0');

    // 填了内容后失焦：保留填写值
    focus.requestFocus();
    await tester.pump();
    await tester.enterText(find.byType(TextField), '25');
    focus.unfocus();
    await tester.pump();
    expect(ctl.text, '25');
  });
}
