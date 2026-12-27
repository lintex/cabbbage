import 'dart:io';

import 'package:cabbbage/components/my_auto_load_more.dart';
import 'package:cabbbage/controllers/race_extra_controller.dart';
import 'package:cabbbage/models/database.dart';
import 'package:cabbbage/models/marathon.dart';
import 'package:cabbbage/pages/race_assistant_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:get_storage/get_storage.dart';

/// 不访问真实 Isar 的测试数据库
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

Widget _autoLoadHarness({
  required bool hasMore,
  required VoidCallback onLoadMore,
  int count = 60,
}) {
  return MaterialApp(
    home: Scaffold(
      body: SizedBox(
        height: 400,
        child: MyAutoLoadMore(
          hasMore: hasMore,
          onLoadMore: onLoadMore,
          child: ListView.builder(
            itemCount: count,
            itemExtent: 50,
            itemBuilder: (_, i) => Text('item $i'),
          ),
        ),
      ),
    ),
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('MyAutoLoadMore 触底自动加载', () {
    testWidgets('滚动到列表底部附近触发 onLoadMore', (tester) async {
      var calls = 0;
      await tester.pumpWidget(_autoLoadHarness(
        hasMore: true,
        onLoadMore: () => calls++,
      ));

      // 初始在顶部，不应触发
      expect(calls, 0);
      await tester.drag(find.byType(ListView), const Offset(0, -300));
      await tester.pump();
      expect(calls, 0, reason: '未接近底部不应触发加载');

      // 连续上滑到底部
      for (var i = 0; i < 12; i++) {
        await tester.drag(find.byType(ListView), const Offset(0, -1000));
        await tester.pump();
      }
      expect(calls, greaterThan(0));
    });

    testWidgets('hasMore 为 false 时触底不触发', (tester) async {
      var calls = 0;
      await tester.pumpWidget(_autoLoadHarness(
        hasMore: false,
        onLoadMore: () => calls++,
      ));
      for (var i = 0; i < 12; i++) {
        await tester.drag(find.byType(ListView), const Offset(0, -1000));
        await tester.pump();
      }
      expect(calls, 0);
    });
  });

  group('马拉松列表动态加载', () {
    setUpAll(() async {
      final dir = Directory.systemTemp.createTempSync('cabbbage_page_test');
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(
        const MethodChannel('plugins.flutter.io/path_provider'),
        (call) async => dir.path,
      );
      await GetStorage.init();
    });

    testWidgets('赛事超过一页时：首屏只展示 20 条，滚到底部自动加载后续赛事', (tester) async {
      final now = DateTime.now();
      final races = <Marathon>[];
      for (var i = 0; i < 45; i++) {
        races.add(Marathon()
          ..id = 1000 + i
          ..name = '测试赛事 $i'
          ..time = now.add(Duration(days: i + 1))
          ..isChosen = 1);
      }

      Get.put<Database>(_FakeDatabase(<Marathon>[...races].obs));
      Get.put<RaceExtraController>(RaceExtraController());

      tester.view.physicalSize = const Size(400, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(const GetMaterialApp(home: RaceAssistantPage()));
      await tester.pump();

      // 第 21 场（下标 20）属于第二页，首屏不应出现；第 1 场会同时出现在顶部「下一场」卡片和列表里
      expect(find.text('测试赛事 0'), findsWidgets);
      expect(find.text('测试赛事 20'), findsNothing);

      // 逐步向下滚动，触发自动加载
      var sawPage2 = false;
      for (var i = 0; i < 40; i++) {
        if (find.text('测试赛事 20').evaluate().isNotEmpty) sawPage2 = true;
        if (find.text('测试赛事 44').evaluate().isNotEmpty) break;
        await tester.drag(find.byType(ListView), const Offset(0, -1200));
        await tester.pump();
      }
      expect(sawPage2, isTrue, reason: '第二页赛事（第 21 场）应随滚动自动加载出现');
      expect(find.text('测试赛事 44'), findsOneWidget,
          reason: '滚到底部后应自动加载并展示到第 45 场赛事');
      expect(find.text('上滑加载更多…'), findsNothing,
          reason: '全部加载完后不应再显示加载提示');

      Get.reset();
    });
  });
}