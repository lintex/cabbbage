import 'dart:io';

import 'package:cabbbage/controllers/health_controller.dart';
import 'package:cabbbage/models/health_models.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:get_storage/get_storage.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    final dir = Directory.systemTemp.createTempSync('cabbbage_diet_test');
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

  test('DietRecord 食物内容与热量字段可 JSON 往返', () {
    final rec = DietRecord(
      date: '2026-12-29',
      breakfast: 6,
      lunch: 8,
      dinner: 7,
      breakfastFood: '两个鸡蛋 + 一杯牛奶',
      lunchFood: '牛肉面',
      dinnerFood: '',
      breakfastKcal: 320,
      lunchKcal: 650,
      dinnerKcal: 0,
    );
    final back = DietRecord.fromJson(rec.toJson());
    expect(back.breakfastFood, '两个鸡蛋 + 一杯牛奶');
    expect(back.lunchFood, '牛肉面');
    expect(back.dinnerFood, '');
    expect(back.breakfastKcal, 320);
    expect(back.lunchKcal, 650);
    expect(back.dinnerKcal, 0);
    expect(back.totalKcal, 970);
    expect(back.hasFood, isTrue);
    expect(back.foodSummary, '早 两个鸡蛋 + 一杯牛奶 · 午 牛肉面');

    // 旧数据没有食物 / 热量字段时按空值与 0 处理
    final legacy = DietRecord.fromJson({
      'date': '2026-12-28',
      'breakfast': 0,
      'lunch': 7,
      'dinner': 7,
      'note': '旧版本的总体备注已不再使用',
    });
    expect(legacy.hasFood, isFalse);
    expect(legacy.totalKcal, 0);
    // 饮食总体备注字段已移除，旧 JSON 的 note 不再读出
    expect(legacy.toJson().containsKey('note'), isFalse);
    // 三餐是否记录过：填了食物 / 有热量 / 饱腹度不是默认值
    expect(legacy.hasBreakfastMeal, isFalse);
    expect(legacy.hasLunchMeal, isFalse);
    expect(legacy.hasDinnerMeal, isFalse);
    expect(rec.hasBreakfastMeal, isTrue);
    expect(rec.hasLunchMeal, isTrue);
    expect(rec.hasDinnerMeal, isFalse);
  });

  test('HealthController.upsertDiet 保存食物与热量并写入本地存储', () async {
    final box = GetStorage();
    await box.remove('health_diets');
    final c = Get.put(HealthController());

    c.upsertDiet(DietRecord(
      date: '2026-12-29',
      breakfast: 6,
      lunch: 8,
      dinner: 7,
      breakfastFood: '燕麦粥',
      lunchFood: '鸡胸肉沙拉',
      dinnerFood: '番茄炒蛋',
      breakfastKcal: 280,
      lunchKcal: 520,
      dinnerKcal: 430,
    ));

    final saved = c.dietOf('2026-12-29')!;
    expect(saved.breakfastFood, '燕麦粥');
    expect(saved.totalKcal, 1230);
    expect(saved.foodSummary, '早 燕麦粥 · 午 鸡胸肉沙拉 · 晚 番茄炒蛋');
    final stored = box.read('health_diets') as List;
    expect(stored.length, 1);
    expect(stored[0]['lunchFood'], '鸡胸肉沙拉');
    expect(stored[0]['dinnerKcal'], 430);
  });
}
