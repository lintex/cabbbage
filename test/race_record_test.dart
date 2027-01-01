import 'dart:io';

import 'package:cabbbage/components/my_input_field.dart';
import 'package:cabbbage/controllers/race_extra_controller.dart';
import 'package:cabbbage/controllers/race_record_controller.dart';
import 'package:cabbbage/models/database.dart';
import 'package:cabbbage/models/marathon.dart';
import 'package:cabbbage/models/race_extra.dart';
import 'package:cabbbage/models/race_record.dart';
import 'package:cabbbage/pages/raceAssistantPage/race_detail_page.dart';
import 'package:cabbbage/pages/race_record_page.dart';
import 'package:cabbbage/pages/raceRecordPage/race_record_edit_page.dart';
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
    final dir = Directory.systemTemp.createTempSync('cabbbage_race_record_test');
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
      const MethodChannel('plugins.flutter.io/path_provider'),
      (call) async => dir.path,
    );
    await GetStorage.init();
  });

  setUp(() async {
    final storage = GetStorage();
    await storage.remove(RaceRecordController.storageKey);
    await storage.remove(RaceRecordController.shoesStorageKey);
    await storage.remove('race_extras');
    Get.delete<RaceRecordController>(force: true);
    Get.delete<RaceExtraController>(force: true);
    Get.delete<Database>(force: true);
  });

  RaceRecordController freshCtrl() {
    final ctrl = RaceRecordController();
    Get.put<RaceRecordController>(ctrl);
    // 保证从干净的存储里读取过种子数据
    if (ctrl.records.isEmpty) ctrl.reload();
    return ctrl;
  }

  group('参赛记录模型与种子数据', () {
    test('种子里 66 场比赛按日期逆序排列（最新在前）', () {
      final ctrl = freshCtrl();
      expect(ctrl.records.length, 66);
      expect(ctrl.nextNo, 67);

      // 最新的 2026 福州马拉松排在最上面
      final r66 = ctrl.records.first;
      expect(r66.no, 66);
      expect(r66.name, '2026福州马拉松');
      expect(r66.date, '2026-12-27');
      expect(r66.startTime, '07:42');
      expect(r66.event, '全马');
      expect(r66.bib, 'E20509');
      expect(r66.finishTime, '3:59:10');
      expect(r66.rank, 9702);
      expect(r66.finishers, isNull);
      expect(r66.eventTotal, 20000);
      expect(r66.total, 35000);
      expect(r66.fullCount, 41);
      expect(r66.province, '福建省');
      expect(r66.city, '福州市');
      expect(r66.raceTypes, ['省会']);
      expect(r66.finishPercent, 49);
      expect(r66.ratioBasisLabel, '项目人数');
      expect(r66.finishPercentText, '49%');

      // 日期最早的 2017 襄阳马拉松排在最后
      final r1 = ctrl.records.last;
      expect(r1.no, 1);
      expect(r1.name, '2017襄阳马拉松');
      expect(r1.event, '健康跑');
      expect(r1.province, '湖北省');
      expect(r1.city, '襄阳市');
      expect(r1.finishPercentText, '--');

      // 整体日期不递增（最新 → 最早）
      for (var i = 1; i < ctrl.records.length; i++) {
        expect(ctrl.records[i - 1].date.compareTo(ctrl.records[i].date),
            greaterThanOrEqualTo(0));
      }
    });

    test('完赛比例：优先完赛人数，缺失时依次退回项目人数、总人数', () {
      // 完赛人数优先
      final withFinishers = RaceRecord(
        id: 'a',
        no: 1,
        name: 'A',
        rank: 1140,
        finishers: 5000,
        eventTotal: 20000,
        total: 35000,
      );
      expect(withFinishers.ratioDenominator, 5000);
      expect(withFinishers.ratioBasisLabel, '完赛人数');
      expect(withFinishers.finishPercent, 23);

      // 表格里没有完赛人数时，按项目人数算（与表格「比例」列一致）
      final byEvent = RaceRecord(
        id: 'b',
        no: 2,
        name: 'B',
        rank: 5109,
        eventTotal: 12000,
        total: 35000,
      );
      expect(byEvent.ratioDenominator, 12000);
      expect(byEvent.ratioBasisLabel, '项目人数');
      expect(byEvent.finishPercent, 43);

      // 项目人数也没有时，退回比赛总人数
      final byTotal = RaceRecord(
        id: 'c',
        no: 3,
        name: 'C',
        rank: 100,
        total: 1000,
      );
      expect(byTotal.ratioDenominator, 1000);
      expect(byTotal.ratioBasisLabel, '总人数');
      expect(byTotal.finishPercent, 10);

      // 没有排名或没有人数的记录显示 --
      expect(
        RaceRecord(id: 'd', no: 4, name: 'D', rank: 10).finishPercentText,
        '--',
      );
      expect(
        RaceRecord(id: 'e', no: 5, name: 'E', eventTotal: 1000).finishPercentText,
        '--',
      );
    });

    test('比例四舍五入到整数，与表格中的 17% / 45% 等取值一致', () {
      final ctrl = freshCtrl();
      final r19 = ctrl.byId('rr_seed_019')!;
      expect(r19.rank, 165);
      expect(r19.finishers, 1000);
      expect(r19.finishPercent, 17); // 16.5% → 17%

      final r55 = ctrl.byId('rr_seed_055')!;
      expect(r55.rank, 12015);
      expect(r55.eventTotal, 27000);
      expect(r55.finishPercent, 45); // 44.5% → 45%

      final r56 = ctrl.byId('rr_seed_056')!;
      expect(r56.finishPercent, 13); // 12.5% → 13%
    });

    test('赛事类型多选与省份规范化', () {
      final ctrl = freshCtrl();
      final multi = ctrl.records.firstWhere((r) => r.raceTypes.length == 3);
      expect(multi.raceTypes, ['A1', '标牌', '省会']);
      final r36 = ctrl.byId('rr_seed_036')!;
      expect(r36.province, '辽宁省');
      expect(ctrl.records.any((r) => r.province == '辽林省'), isFalse);
      // 种子里的 66 条记录都能在省份单选项里找到
      for (final r in ctrl.records) {
        expect(raceProvinceOptions.contains(r.province), isTrue,
            reason: '${r.no} ${r.province}');
      }
      // 已有城市都能在对应省份的城市列表里找到
      for (final r in ctrl.records) {
        if (r.city.isEmpty) continue;
        expect(raceProvinceCities[r.province]?.contains(r.city), isTrue,
            reason: '${r.no} ${r.province} ${r.city}');
      }
    });

    test('新增 / 编辑 / 删除会写入本地存储并按日期逆序排序', () {
      final ctrl = freshCtrl();
      final added = RaceRecord(
        id: 'custom_1',
        no: 67,
        name: '2027测试马拉松',
        date: '2027-03-21',
        event: '全马',
        raceTypes: const ['金标'],
      );
      ctrl.upsertRecord(added);
      expect(ctrl.records.length, 67);
      // 日期最新，排在最上面
      expect(ctrl.records.first.id, 'custom_1');
      expect(ctrl.nextNo, 68);

      // 把日期改成更早的日期后重新排序到末尾
      ctrl.upsertRecord(RaceRecord(
        id: 'custom_1',
        no: 67,
        name: '2027测试马拉松',
        date: '2016-01-01',
        event: '半马',
      ));
      expect(ctrl.records.last.id, 'custom_1');
      expect(ctrl.records.last.event, '半马');

      // 重新读到持久化后的数据
      final reloaded = RaceRecordController()..reload();
      expect(reloaded.records.last.id, 'custom_1');

      ctrl.deleteRecord('custom_1');
      expect(ctrl.records.length, 66);
    });
  });

  group('比赛助手已完赛自动添加到参赛记录', () {
    RaceExtraController extraCtrl() {
      final e = RaceExtraController();
      Get.put<RaceExtraController>(e);
      return e;
    }

    Marathon buildMarathon({
      required int id,
      required String name,
      required DateTime time,
      String? bib,
      String? start,
      String? finish,
      String? hotel,
      String? packet,
    }) {
      return Marathon()
        ..id = id
        ..name = name
        ..time = time
        ..bibNumber = bib
        ..start = start
        ..finish = finish
        ..hotel = hotel
        ..packet = packet;
    }

    test('标记已完赛后自动添加，映射赛事信息并去重', () {
      final ctrl = freshCtrl();
      final extra = RaceExtra(
        events: '半程马拉松',
        raceStatus: '已完赛',
      );
      final m = buildMarathon(
        id: 501,
        name: '2027襄阳半程马拉松',
        time: DateTime(2027, 10, 24, 7, 30),
        bib: 'B1024',
        start: '诸葛亮广场',
        finish: '襄阳奥体中心',
        hotel: '全季酒店',
        packet: '全民健身中心',
      );

      final rec = ctrl.addFromMarathon(m, extra);
      expect(rec, isNotNull);
      expect(rec!.no, 67);
      expect(rec.name, '2027襄阳半程马拉松');
      expect(rec.date, '2027-10-24');
      expect(rec.startTime, '07:30');
      expect(rec.event, '半马');
      expect(rec.bib, 'B1024');
      expect(rec.start, '诸葛亮广场');
      expect(rec.finish, '襄阳奥体中心');
      expect(rec.hotel, '全季酒店');
      expect(rec.packet, '全民健身中心');
      expect(ctrl.records.length, 67);

      // 再次标记不会重复添加
      expect(ctrl.addFromMarathon(m, extra), isNull);
      expect(ctrl.records.length, 67);
    });

    test('越野赛映射为越野跑项目 + 越野跑赛事类型', () {
      final ctrl = freshCtrl();
      final m = buildMarathon(
        id: 502,
        name: '2027西塞国越野赛',
        time: DateTime(2027, 5, 1, 8, 0),
      );
      final rec = ctrl.addFromMarathon(
        m,
        RaceExtra(events: '越野赛', raceStatus: '已完赛'),
      );
      expect(rec, isNotNull);
      expect(rec!.event, '越野跑');
      expect(rec.raceTypes, ['越野跑']);
    });

    test('补同步：只添加已完赛的赛事，已有记录不重复', () {
      final ctrl = freshCtrl();
      final extra = extraCtrl();
      final done = buildMarathon(
        id: 601,
        name: '2027武汉马拉松',
        time: DateTime(2027, 4, 11, 7, 30),
      );
      final upcoming = buildMarathon(
        id: 602,
        name: '2027北京马拉松',
        time: DateTime(2027, 11, 1, 7, 30),
      );
      extra.saveExtra(done.id, RaceExtra(events: '马拉松', raceStatus: '已完赛'));
      extra.saveExtra(
          upcoming.id, RaceExtra(events: '马拉松', raceStatus: '报名中'));

      final added = ctrl.syncCompletedMarathons([done, upcoming], extra);
      expect(added, 1);
      expect(ctrl.records.length, 67);
      // 2027-04-11 比种子里最新的 2026-12-27 新，排在第一条
      expect(ctrl.records.first.name, '2027武汉马拉松');
      expect(ctrl.records.first.event, '全马');

      // 再同步一次不重复
      expect(ctrl.syncCompletedMarathons([done, upcoming], extra), 0);
      expect(ctrl.records.length, 67);
    });
  });

  group('跑鞋单选（添加一次，以后直接选）', () {
    test('记住的跑鞋写入本地存储，历史记录里用过的跑鞋也自动可选', () async {
      final storage = GetStorage();
      await storage.remove(RaceRecordController.shoesStorageKey);
      final ctrl = freshCtrl();
      // 没有任何记忆时，历史记录里用过的跑鞋也是可选项
      expect(ctrl.shoeOptions, isEmpty);
      expect(ctrl.allShoeOptions, contains('特步 X160 5.0'));
      expect(ctrl.allShoeOptions, contains('Nike ZoomX Vaporfly Next% 2'));
      // 去重
      expect(ctrl.allShoeOptions.toSet().length, ctrl.allShoeOptions.length);

      // 添加一次新跑鞋：去掉首尾空格，重复添加不追加
      ctrl.rememberShoe(' 匹克 态极 3.0 ');
      ctrl.rememberShoe('匹克 态极 3.0');
      expect(ctrl.shoeOptions, ['匹克 态极 3.0']);
      expect(ctrl.allShoeOptions.first, '匹克 态极 3.0');

      // 重建控制器后（重新读取本地存储）仍然记得
      final reloaded = RaceRecordController()..reload();
      expect(reloaded.shoeOptions, ['匹克 态极 3.0']);
    });

    test('保存过的记录里的跑鞋会自动记住', () {
      final ctrl = freshCtrl();
      ctrl.upsertRecord(RaceRecord(
        id: 'shoe_1',
        no: 67,
        name: '2027新鞋测试马拉松',
        date: '2027-04-11',
        shoes: '安踏 C202 6.0',
      ));
      expect(ctrl.shoeOptions.contains('安踏 C202 6.0'), isTrue);
    });

    testWidgets('编辑页跑鞋点选历史跑鞋，也可添加新跑鞋后保存', (tester) async {
      tester.view.physicalSize = const Size(400, 860);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      Get.put<Database>(_FakeDatabase(<Marathon>[].obs));
      final ctrl = freshCtrl();

      await tester.pumpWidget(GetMaterialApp(
        home: const RaceRecordEditPage(),
        getPages: [
          GetPage(
            name: '/raceRecordEdit',
            page: () => const RaceRecordEditPage(),
          ),
        ],
      ));
      await tester.pump();

      // 填赛事名称（第几次比赛已自动填好 67）
      await tester.enterText(find.byType(MyInputField).at(1), '2027测试马拉松');

      // 滚到跑鞋字段
      await tester.scrollUntilVisible(
        find.text('跑鞋'),
        300,
        scrollable: find.byType(Scrollable).first,
        maxScrolls: 30,
      );
      await tester.pumpAndSettle();
      // 新建时省份、城市、跑鞋都为「请选择」
      expect(find.text('请选择'), findsNWidgets(3));

      // 点击跑鞋：弹出单选列表，历史记录里用过的跑鞋直接可选
      await tester.tap(find.text('跑鞋'));
      await tester.pumpAndSettle();
      expect(find.text('特步 X160 5.0'), findsOneWidget);
      expect(find.text('Nike ZoomX Vaporfly Next% 2'), findsOneWidget);

      // 点选历史跑鞋
      await tester.tap(find.text('特步 X160 5.0'));
      await tester.pumpAndSettle();
      expect(find.text('特步 X160 5.0'), findsOneWidget);
      expect(find.text('请选择'), findsNWidgets(2));

      // 再次打开，底部输入新跑鞋并添加
      await tester.tap(find.text('跑鞋'));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.descendant(
          of: find.byType(BottomSheet),
          matching: find.byType(TextField),
        ),
        '匹克 态极 3.0',
      );
      await tester.pump();
      await tester.tap(find.text('添加'));
      await tester.pumpAndSettle();
      expect(ctrl.shoeOptions, contains('匹克 态极 3.0'));

      // 保存记录：跑鞋写进记录
      await tester.tap(find.byTooltip('保存'));
      await tester.pumpAndSettle();
      await tester.pump(const Duration(seconds: 2));
      await tester.pumpAndSettle();

      final saved =
          ctrl.records.firstWhere((r) => r.name == '2027测试马拉松');
      expect(saved.shoes, '匹克 态极 3.0');
      expect(saved.no, 67);
    });
  });

  group('参赛记录页面', () {
    void setView(WidgetTester tester) {
      tester.view.physicalSize = const Size(400, 860);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
    }

    Future<void> pumpPages(
      WidgetTester tester, {
      required List<Marathon> marathons,
    }) async {
      setView(tester);
      Get.put<Database>(_FakeDatabase(<Marathon>[...marathons].obs));
      freshCtrl();
      extraCtrlForTest();
      await tester.pumpWidget(GetMaterialApp(
        home: const RaceRecordPage(),
        getPages: [
          GetPage(
            name: '/raceDetail',
            page: () => const RaceDetailPage(),
          ),
          GetPage(
            name: '/raceRecordEdit',
            page: () => const RaceRecordEditPage(),
          ),
        ],
      ));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));
    }

    testWidgets('列表按日期逆序展示 66 场，可进入详情、编辑并保存', (tester) async {
      await pumpPages(tester, marathons: const []);

      expect(find.text('共 66 场'), findsOneWidget);
      expect(find.textContaining('完赛 '), findsNothing);
      // 最新一场在最上面，卡片不再显示「第 N 场」票根
      expect(
        find.bySemanticsLabel(RegExp('^2026福州马拉松')),
        findsOneWidget,
      );
      expect(find.text('2026福州马拉松'), findsOneWidget);
      expect(find.text('第'), findsNothing);

      // 进入详情（共用的机票式比赛详情页）
      await tester.tap(find.text('2026福州马拉松'));
      await tester.pumpAndSettle();
      expect(find.text('比赛凭证'), findsOneWidget);
      expect(find.text('49%'), findsOneWidget);
      expect(find.text('排名 9702 ÷ 项目人数 20000'), findsOneWidget);

      // 进入编辑页，确认单选 / 多选控件与预填数据
      await tester.scrollUntilVisible(
        find.text('编辑参赛记录'),
        500,
        scrollable: find.byType(Scrollable).first,
        maxScrolls: 20,
      );
      await tester.ensureVisible(find.text('编辑参赛记录'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('编辑参赛记录'));
      await tester.pumpAndSettle();
      expect(find.text('编辑参赛记录'), findsOneWidget);
      expect(find.text('比赛项目'), findsOneWidget);

      // 赛事类型为多选，在页面靠下的位置
      await tester.scrollUntilVisible(
        find.text('赛事类型（可多选）'),
        300,
        scrollable: find.byType(Scrollable).first,
        maxScrolls: 30,
      );
      expect(find.text('赛事类型（可多选）'), findsOneWidget);
      expect(find.text('金标'), findsWidgets);
      expect(find.text('省会'), findsWidgets);

      // 滚到页面底部，确认「其他」区块与保存按钮都能正常构建
      await tester.scrollUntilVisible(
        find.text('保存记录'),
        400,
        scrollable: find.byType(Scrollable).first,
        maxScrolls: 30,
      );
      expect(find.text('保存记录'), findsOneWidget);

      // 修改比赛项目为「半马」后保存
      await tester.scrollUntilVisible(
        find.text('半马'),
        -300,
        scrollable: find.byType(Scrollable).first,
        maxScrolls: 30,
      );
      await tester.ensureVisible(find.text('半马'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('半马'));
      await tester.pump();
      await tester.tap(find.byTooltip('保存'));
      await tester.pumpAndSettle();
      // 等保存成功的提示条结束，避免测试结束时还有待处理的定时器
      await tester.pump(const Duration(seconds: 2));
      await tester.pumpAndSettle();

      final ctrl = Get.find<RaceRecordController>();
      final r66 = ctrl.byId('rr_seed_066')!;
      expect(r66.event, '半马');
      // 仍在详情页，滚回顶部后展示修改后的项目
      expect(find.text('比赛凭证'), findsOneWidget);
      await tester.drag(find.byType(Scrollable).first, const Offset(0, 1500));
      await tester.pumpAndSettle();
      expect(find.text('半马'), findsWidgets);
    });

    testWidgets('打开页面时把比赛助手中已完赛的赛事补进参赛记录', (tester) async {
      setView(tester);
      final m = Marathon()
        ..id = 700
        ..name = '2027襄马测试赛'
        ..time = DateTime(2027, 10, 24, 7, 30)
        ..bibNumber = 'A0001'
        ..isChosen = 1;
      Get.put<Database>(_FakeDatabase(<Marathon>[m].obs));
      final ctrl = freshCtrl();
      final extra = extraCtrlForTest();
      extra.saveExtra(m.id, RaceExtra(events: '马拉松', raceStatus: '已完赛'));

      await tester.pumpWidget(const GetMaterialApp(home: RaceRecordPage()));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));
      await tester.pump(const Duration(milliseconds: 300));

      expect(ctrl.records.length, 67);
      // 2027-10-24 比种子里最新的比赛都新，排在最上面
      expect(ctrl.records.first.name, '2027襄马测试赛');

      // 等「已同步完赛记录」提示条结束，避免留下待处理定时器 / 动画
      await tester.pump(const Duration(seconds: 3));
      await tester.pumpAndSettle();
    });
  });
}

RaceExtraController extraCtrlForTest() {
  final e = RaceExtraController();
  Get.put<RaceExtraController>(e);
  return e;
}