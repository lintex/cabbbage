import 'dart:io';

import 'package:cabbbage/controllers/health_controller.dart';
import 'package:cabbbage/models/health_models.dart';
import 'package:cabbbage/pages/healthPage/calendar_tab.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:get_storage/get_storage.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    final dir = Directory.systemTemp.createTempSync('cabbbage_health_test');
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

  testWidgets('日历视图能正常渲染三环且不触发 GetX improper use',
      (tester) async {
    final controller = Get.put(HealthController());
    final now = DateTime.now();
    final key =
        '${now.year}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}';
    // 给今天补三类数据，确保格子会画出三环
    controller.upsertWeight(key, 68.5);
    controller.upsertExercise(ExerciseRecord(date: key, steps: 6000));
    controller.upsertDiet(
      DietRecord(date: key, breakfast: 8, lunch: 9, dinner: 7),
    );

    await tester.pumpWidget(
      const MaterialApp(home: Scaffold(body: HealthCalendarTab())),
    );
    await tester.pump();
    expect(tester.takeException(), isNull);
    expect(find.text('健康日历'), findsOneWidget);
    // 今天所在格有数据，应绘制三环
    expect(find.byType(CustomPaint), findsWidgets);

    // 切换到上个月再切回本月，也不应报错
    await tester.tap(find.byTooltip('上个月'));
    await tester.pump();
    expect(tester.takeException(), isNull);
    await tester.tap(find.byTooltip('下个月'));
    await tester.pump();
    expect(tester.takeException(), isNull);

    // 数据更新后（响应式刷新）依然正常
    controller.upsertWeight(key, 69.0);
    await tester.pump();
    expect(tester.takeException(), isNull);
  });
}
