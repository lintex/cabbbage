import 'dart:io';

import 'package:cabbbage/controllers/health_controller.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:get_storage/get_storage.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    final dir = Directory.systemTemp.createTempSync('cabbbage_weight_unit_test');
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

  test('旧版公斤数值的体重记录读取时自动换算为斤且不重复放大', () async {
    final box = GetStorage();
    await box.write('health_weights', [
      {'date': '2026-12-24', 'value': 68.8},
      {'date': '2026-12-28', 'value': 69.0},
    ]);

    final c = Get.put(HealthController());
    expect(c.weights.length, 2);
    expect(c.weights[0].value, closeTo(137.6, 0.001));
    expect(c.weights[1].value, closeTo(138.0, 0.001));
    // 换算结果已写回本地存储
    final stored = box.read('health_weights') as List;
    expect((stored[0]['value'] as num).toDouble(), closeTo(137.6, 0.001));

    // 再次加载不会二次换算
    Get.delete<HealthController>();
    final c2 = Get.put(HealthController());
    expect(c2.weights[0].value, closeTo(137.6, 0.001));
    expect(c2.weights[1].value, closeTo(138.0, 0.001));
  });
}