import 'dart:io';

import 'package:cabbbage/controllers/race_extra_controller.dart';
import 'package:cabbbage/models/database.dart';
import 'package:cabbbage/models/marathon.dart';
import 'package:cabbbage/pages/race_assistant_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:get_storage/get_storage.dart';

/// 不访问真实 Isar 的测试数据库：构造时 Database.fetchNotes() 会走这里被跳过。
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
    final dir = Directory.systemTemp.createTempSync('cabbbage_race_test');
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
      const MethodChannel('plugins.flutter.io/path_provider'),
      (call) async => dir.path,
    );
    await GetStorage.init();
  });

  testWidgets('进入日历视图自动滚动到当月（当月卡片在列表靠下位置时同样生效）', (tester) async {
    final now = DateTime.now();
    final currentMonth = DateTime(now.year, now.month, 1);
    final races = <Marathon>[];
    // 当前月之前的 10 个月各放一场比赛，让当月卡片远离首屏
    for (var i = 10; i >= 1; i--) {
      final m = Marathon()
        ..id = 100 + i
        ..name = '历史比赛 $i'
        ..time = DateTime(now.year, now.month - i, 10, 8)
        ..isChosen = 1;
      races.add(m);
    }
    final next = Marathon()
      ..id = 200
      ..name = '下个月的比赛'
      ..time = DateTime(now.year, now.month + 1, 10, 8)
      ..isChosen = 1;
    races.add(next);

    Get.put<Database>(_FakeDatabase(<Marathon>[...races].obs));
    Get.put<RaceExtraController>(RaceExtraController());

    tester.view.physicalSize = const Size(400, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(const GetMaterialApp(home: RaceAssistantPage()));
    await tester.pump();

    // 切换到日历视图
    await tester.tap(find.text('日历'));
    await tester.pump();
    await tester.pump();

    final scrollable =
        tester.state<ScrollableState>(find.byType(Scrollable).first);
    expect(scrollable.position.pixels, greaterThan(0), reason: '日历应自动滚动到当月');

    final currentLabel = '${currentMonth.year}年${currentMonth.month}月';
    final currentTop = tester.getTopLeft(find.text(currentLabel)).dy;
    expect(currentTop, greaterThanOrEqualTo(0));
    expect(currentTop, lessThan(260),
        reason: '当月卡片 ${currentMonth.year}-${currentMonth.month} 应滚动到接近顶部');

    final prevMonth = DateTime(now.year, now.month - 1, 1);
    final prevLabel = '${prevMonth.year}年${prevMonth.month}月';
    expect(tester.getTopLeft(find.text(prevLabel)).dy, lessThan(currentTop),
        reason: '上一个月的卡片应已经滚动到当月上方');

    Get.reset();
  });
}
