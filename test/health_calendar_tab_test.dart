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

  testWidgets('日历视图按有数据的项目显示图标且不触发 GetX improper use',
      (tester) async {
    final controller = Get.put(HealthController());
    final now = DateTime.now();
    final key =
        '${now.year}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}';
    // 给今天补体重 / 饮食 / 步数 / 俯卧撑，其余锻炼项目不填
    controller.upsertWeight(key, 68.5);
    controller.upsertExercise(
      ExerciseRecord(date: key, steps: 6000, pushups: 20),
    );
    controller.upsertDiet(
      DietRecord(date: key, breakfast: 8, lunch: 9, dinner: 7),
    );

    await tester.pumpWidget(
      const MaterialApp(home: Scaffold(body: HealthCalendarTab())),
    );
    await tester.pump();
    expect(tester.takeException(), isNull);
    expect(find.text('健康日历'), findsOneWidget);
    // 有数据的项目：图例 1 个 + 今天格子里 1 个 = 2 个
    expect(find.byIcon(Icons.monitor_weight_outlined), findsNWidgets(2));
    expect(find.byIcon(Icons.free_breakfast_rounded), findsNWidgets(2));
    expect(find.byIcon(Icons.lunch_dining_rounded), findsNWidgets(2));
    expect(find.byIcon(Icons.dinner_dining_rounded), findsNWidgets(2));
    expect(find.byIcon(Icons.directions_walk_rounded), findsNWidgets(2));
    expect(find.byIcon(Icons.sports_gymnastics_rounded), findsNWidgets(2));
    // 没有数据的项目只在图例里出现，格子里不显示
    expect(find.byIcon(Icons.directions_bike_rounded), findsOneWidget);
    expect(find.byIcon(Icons.fitness_center_rounded), findsOneWidget);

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
