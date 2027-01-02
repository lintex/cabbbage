import 'dart:io';

import 'package:cabbbage/components/my_input_field.dart';
import 'package:cabbbage/controllers/race_extra_controller.dart';
import 'package:cabbbage/controllers/race_record_controller.dart';
import 'package:cabbbage/controllers/referee_record_controller.dart';
import 'package:cabbbage/models/database.dart';
import 'package:cabbbage/models/marathon.dart';
import 'package:cabbbage/models/race_extra.dart';
import 'package:cabbbage/models/referee_record.dart';
import 'package:cabbbage/pages/raceAssistantPage/race_detail_page.dart';
import 'package:cabbbage/pages/refereeRecordPage/referee_record_edit_page.dart';
import 'package:cabbbage/pages/referee_record_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:get_storage/get_storage.dart';

/// 不访问真实 Isar 的测试数据库。
class _FakeDatabase extends Database {
  _FakeDatabase(this.fake);

  final RxList fake;

  @override
  List get rawMarathons => fake;

  @override
  Future<void> fetchMarathons() async {}

  @override
  Future<void> fetchNotes({bool refreshDayCounts = false}) async {}
}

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
    await storage.remove(RaceRecordController.storageKey);
    await storage.remove(RaceRecordController.shoesStorageKey);
    await storage.remove('race_extras');
    Get.delete<RefereeRecordController>(force: true);
    Get.delete<RaceRecordController>(force: true);
    Get.delete<RaceExtraController>(force: true);
    Get.delete<Database>(force: true);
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

  group('从比赛助手添加', () {
    Marathon race({int id = 1, String name = '2027厦门越野挑战赛'}) {
      return Marathon()
        ..id = id
        ..name = name
        ..time = DateTime(2027, 1, 3, 7, 30)
        ..start = '厦门国际会展中心'
        ..finish = '环岛路'
        ..bibNumber = 'A1234';
    }

    test('复用比赛助手的赛事名称、日期、起跑时间、项目与类型，重复添加返回 null', () {
      final ctrl = freshCtrl();
      final m = race();
      final ex = RaceExtra(events: '越野赛', raceStatus: '执裁');

      final first = ctrl.addFromMarathon(m, ex);
      expect(first, isNotNull);
      expect(first!.no, 1);
      expect(first.name, '2027厦门越野挑战赛');
      expect(first.date, '2027-01-03');
      expect(first.startTime, '07:30');
      expect(first.event, '越野跑');
      expect(first.raceTypes, ['越野跑']);
      expect(first.note, '');

      // 同一场赛事（同名同日期）不重复添加
      expect(ctrl.addFromMarathon(m, ex), isNull);
      expect(ctrl.records.length, 1);
    });

    testWidgets('比赛凭证页点文字按钮分别加入参赛记录与执裁记录', (tester) async {
      tester.view.physicalSize = const Size(400, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final m = race(id: 7);
      final ex = RaceExtra(events: '马拉松', raceStatus: '已中签');
      Get.put<Database>(_FakeDatabase(<Marathon>[m].obs));
      final extraCtrl = Get.put<RaceExtraController>(RaceExtraController());
      extraCtrl.saveExtra(m.id, ex);
      final recordCtrl = Get.put<RaceRecordController>(RaceRecordController());
      freshCtrl();

      await tester.pumpWidget(GetMaterialApp(
        home: const Scaffold(),
        getPages: [
          GetPage(name: '/raceDetail', page: () => const RaceDetailPage()),
        ],
      ));
      await tester.pump();

      // 详情通过路由参数打开（从比赛助手进入比赛凭证）
      Get.toNamed('/raceDetail', arguments: m);
      await tester.pumpAndSettle();

      await tester.scrollUntilVisible(
        find.text('删除赛事'),
        300,
        scrollable: find.byType(Scrollable).first,
        maxScrolls: 20,
      );
      expect(find.text('添加到参赛记录'), findsOneWidget);
      expect(find.text('添加到执裁记录'), findsOneWidget);

      // 添加到参赛记录：复用赛事数据，按钮随后隐藏
      await tester.tap(find.text('添加到参赛记录'));
      await tester.pumpAndSettle();
      await tester.pump(const Duration(seconds: 2));
      await tester.pumpAndSettle();
      // 参赛记录原有 66 场种子，新增后为 67 场，最新一场排在最前
      expect(recordCtrl.records.length, 67);
      final r = recordCtrl.records.first;
      expect(r.name, '2027厦门越野挑战赛');
      expect(r.date, '2027-01-03');
      expect(r.startTime, '07:30');
      expect(r.event, '全马');
      expect(r.bib, 'A1234');
      expect(r.start, '厦门国际会展中心');
      expect(find.text('添加到参赛记录'), findsNothing);

      // 添加到执裁记录：只带赛事基本信息，按钮随后隐藏
      await tester.tap(find.text('添加到执裁记录'));
      await tester.pumpAndSettle();
      await tester.pump(const Duration(seconds: 2));
      await tester.pumpAndSettle();
      final rc = Get.find<RefereeRecordController>();
      expect(rc.records.length, 1);
      final ref = rc.records.first;
      expect(ref.name, '2027厦门越野挑战赛');
      expect(ref.date, '2027-01-03');
      expect(ref.startTime, '07:30');
      expect(ref.event, '全马');
      expect(find.text('添加到执裁记录'), findsNothing);
    });
  });
}
