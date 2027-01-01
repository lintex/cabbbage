import 'dart:io';

import 'package:cabbbage/controllers/health_controller.dart';
import 'package:cabbbage/models/health_models.dart';
import 'package:cabbbage/tools/tools.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:get_storage/get_storage.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    final dir = Directory.systemTemp.createTempSync('cabbbage_health_split_test');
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

  test('锻炼每次新增拆成独立记录，调小数值只扣减不改条目数', () async {
    final box = GetStorage();
    await box.remove('health_exercises');
    final c = Get.put(HealthController());
    final date = Tools.dateStr(0);

    c.upsertExercise(ExerciseRecord(date: date, pushups: 10));
    var rec = c.exerciseOf(date)!;
    expect(rec.logs, hasLength(1));
    expect(rec.logs.single.type, ExerciseLog.typePushups);
    expect(rec.logs.single.value, 10);
    expect(rec.logs.single.time, isNotNull);

    // 过了一会又做了 20 个仰卧起坐：新增一条独立记录，不改第一条
    c.upsertExercise(ExerciseRecord(date: date, pushups: 10, situps: 20));
    rec = c.exerciseOf(date)!;
    expect(rec.logs, hasLength(2));
    expect(rec.logs[0].type, ExerciseLog.typePushups);
    expect(rec.logs[0].value, 10);
    expect(rec.logs[1].type, ExerciseLog.typeSitups);
    expect(rec.logs[1].value, 20);
    expect(rec.logs[1].time!.isBefore(rec.logs[0].time!), isFalse);

    // 修正已录入的俯卧撑数量：从最新同类记录里扣减
    c.upsertExercise(ExerciseRecord(date: date, pushups: 6, situps: 20));
    rec = c.exerciseOf(date)!;
    expect(rec.logs, hasLength(2));
    expect(rec.logs[0].value, 6);
    expect(rec.logs[1].value, 20);
  });

  test('旧锻炼记录没有 logs 时按当天各项总数补出逐项记录', () async {
    final box = GetStorage();
    await box.remove('health_exercises');
    await box.write('health_exercises', [
      {
        'date': '2026-12-30',
        'pushups': 10,
        'situps': 20,
        'squats': 0,
        'curl': 0,
        'run': 0,
        'ride': 0,
        'note': '',
        'steps': 0,
        'recordedAt': '2026-12-30T09:30:00.000',
      }
    ]);
    final c = Get.put(HealthController());
    final rec = c.exerciseOf('2026-12-30')!;
    expect(rec.logs, hasLength(2));
    expect(
      rec.logs.map((e) => e.type).toList(),
      [ExerciseLog.typePushups, ExerciseLog.typeSitups],
    );
    expect(rec.logs.first.time, DateTime(2026, 12, 30, 9, 30));
    expect(rec.logs.last.time, DateTime(2026, 12, 30, 9, 30));
  });

  test('ExerciseLog JSON 往返', () {
    final log = ExerciseLog(
      type: ExerciseLog.typeRun,
      value: 5.5,
      time: DateTime(2026, 12, 31, 7, 20),
    );
    final back = ExerciseLog.fromJson(log.toJson());
    expect(back.type, ExerciseLog.typeRun);
    expect(back.value, 5.5);
    expect(back.time, DateTime(2026, 12, 31, 7, 20));
  });
}
