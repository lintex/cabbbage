import 'dart:io';

import 'package:cabbbage/components/my_input_field.dart';
import 'package:cabbbage/controllers/referee_record_controller.dart';
import 'package:cabbbage/models/referee_record.dart';
import 'package:cabbbage/pages/refereeRecordPage/referee_record_edit_page.dart';
import 'package:cabbbage/pages/referee_record_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:get_storage/get_storage.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    final dir = Directory.systemTemp.createTempSync('cabbbage_referee_test');
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
      const MethodChannel('plugins.flutter.io/path_provider'),
      (call) async => dir.path,
    );
    await GetStorage.init();
  });

  setUp(() async {
    final storage = GetStorage();
    await storage.remove(RefereeRecordController.storageKey);
    Get.delete<RefereeRecordController>(force: true);
  });

  RefereeRecordController freshCtrl() {
    final ctrl = RefereeRecordController();
    Get.put<RefereeRecordController>(ctrl);
    return ctrl;
  }

  group('执裁记录模型与控制器', () {
    test('首次为空，新增后按日期倒序排列，序号自增', () {
      final ctrl = freshCtrl();
      expect(ctrl.records, isEmpty);
      expect(ctrl.nextNo, 1);

      ctrl.upsertRecord(RefereeRecord(
        id: 'rf_1',
        no: 1,
        name: '2026襄阳马拉松',
        date: '2026-10-25',
        event: '全马',
        province: '湖北省',
        city: '襄阳市',
        raceTypes: const ['金标'],
        note: '终点裁判',
      ));
      ctrl.upsertRecord(RefereeRecord(
        id: 'rf_2',
        no: 2,
        name: '2027厦门马拉松',
        date: '2027-01-03',
        event: '全马',
      ));

      expect(ctrl.records.length, 2);
      expect(ctrl.records.first.name, '2027厦门马拉松');
      expect(ctrl.nextNo, 3);

      // 修改后回写并重新读取，数据仍然保留
      ctrl.upsertRecord(RefereeRecord(
        id: 'rf_1',
        no: 1,
        name: '2026襄阳马拉松',
        date: '2026-10-25',
        event: '半马',
        note: '检录裁判',
        raceTypes: const ['省会'],
      ));
      final reloaded = RefereeRecordController()..reload();
      expect(reloaded.records.length, 2);
      final edited = reloaded.byId('rf_1')!;
      expect(edited.event, '半马');
      expect(edited.note, '检录裁判');
      expect(edited.raceTypes, ['省会']);

      reloaded.deleteRecord('rf_2');
      expect(reloaded.records.length, 1);
      expect(reloaded.records.first.id, 'rf_1');
    });

    test('JSON 往返保留赛事基本信息字段', () {
      final r = RefereeRecord(
        id: 'rf_json',
        no: 5,
        name: '2026中岳嵩山越野赛',
        date: '2026-10-31',
        startTime: '07:00',
        event: '33公里',
        province: '河南省',
        city: '登封市',
        note: '补给站裁判',
        raceTypes: const ['越野跑'],
      );
      final copy = RefereeRecord.fromJson(r.toJson());
      expect(copy.no, 5);
      expect(copy.name, r.name);
      expect(copy.date, r.date);
      expect(copy.startTime, '07:00');
      expect(copy.event, '33公里');
      expect(copy.province, '河南省');
      expect(copy.city, '登封市');
      expect(copy.note, '补给站裁判');
      expect(copy.raceTypes, ['越野跑']);
    });
  });

  group('执裁记录页面', () {
    void setView(WidgetTester tester) {
      tester.view.physicalSize = const Size(400, 860);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
    }

    Future<void> pumpPages(WidgetTester tester) async {
      setView(tester);
      freshCtrl();
      await tester.pumpWidget(GetMaterialApp(
        home: const RefereeRecordPage(),
        getPages: [
          GetPage(
            name: '/refereeRecordEdit',
            page: () => const RefereeRecordEditPage(),
          ),
        ],
      ));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));
    }

    testWidgets('空状态可新增执裁记录，列表展示场次与基本信息', (tester) async {
      await pumpPages(tester);
      final ctrl = Get.find<RefereeRecordController>();

      expect(find.text('还没有执裁记录'), findsOneWidget);
      await tester.tap(find.text('添加执裁记录'));
      await tester.pumpAndSettle();

      // 新建页：第几次执裁自动填 1，只需填赛事名称
      expect(find.text('添加执裁记录'), findsOneWidget);
      expect(find.text('第几次执裁'), findsOneWidget);
      expect(find.text('完赛成绩'), findsNothing);
      expect(find.text('完赛比例'), findsNothing);
      await tester.enterText(find.byType(MyInputField).at(1), '2027测试执裁赛');
      await tester.tap(find.byTooltip('保存'));
      await tester.pumpAndSettle();
      await tester.pump(const Duration(seconds: 2));
      await tester.pumpAndSettle();

      expect(ctrl.records.length, 1);
      expect(ctrl.records.first.no, 1);
      expect(ctrl.records.first.name, '2027测试执裁赛');

      expect(find.text('共 1 场'), findsOneWidget);
      expect(find.text('2027测试执裁赛'), findsOneWidget);
      // 右侧超大号淡色场次数字
      expect(find.text('1'), findsOneWidget);
    });

    testWidgets('长按卡片确认删除', (tester) async {
      await pumpPages(tester);
      final ctrl = Get.find<RefereeRecordController>();
      ctrl.upsertRecord(RefereeRecord(
        id: 'rf_del',
        no: 1,
        name: '2026襄阳马拉松',
        date: '2026-10-25',
      ));
      await tester.pumpAndSettle();

      await tester.longPress(find.text('2026襄阳马拉松'));
      await tester.pumpAndSettle();
      expect(find.text('删除执裁记录'), findsOneWidget);
      await tester.tap(find.text('删除'));
      await tester.pumpAndSettle();
      await tester.pump(const Duration(seconds: 2));
      await tester.pumpAndSettle();

      expect(ctrl.records, isEmpty);
      expect(find.text('还没有执裁记录'), findsOneWidget);
    });
  });
}
