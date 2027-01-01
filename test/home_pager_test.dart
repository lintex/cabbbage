import 'dart:io';

import 'package:cabbbage/components/my_drawer.dart';
import 'package:cabbbage/controllers/health_controller.dart';
import 'package:cabbbage/controllers/page_menu_controller.dart';
import 'package:cabbbage/pages/health_page.dart';
import 'package:cabbbage/theme/theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:get_storage/get_storage.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    final dir = Directory.systemTemp.createTempSync('cabbbage_home_pager_test');
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
      const MethodChannel('plugins.flutter.io/path_provider'),
      (call) async => dir.path,
    );
    await GetStorage.init();
  });

  setUp(() async {
    await GetStorage().erase();
    Get.reset();
  });

  group('抽屉里的仪表盘', () {
    testWidgets('在日记 / 健康记录页点击仪表盘会请求主页容器切回仪表盘', (tester) async {
      await tester.binding.setSurfaceSize(const Size(500, 1600));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      Get.put(PageMenuController());

      var shown = 0;
      final scaffoldKey = GlobalKey<ScaffoldState>();
      await tester.pumpWidget(GetMaterialApp(
        theme: lightMode,
        home: Scaffold(
          key: scaffoldKey,
          drawer: MyDrawer(onShowDashboard: () => shown++),
          body: const SizedBox.expand(),
        ),
      ));
      await tester.pump();

      scaffoldKey.currentState!.openDrawer();
      await tester.pumpAndSettle();
      await tester.tap(find.text('仪表盘'));
      await tester.pumpAndSettle();

      expect(shown, 1);
      expect(tester.takeException(), isNull);
    });
  });

  group('健康记录 Tab 切换', () {
    testWidgets('4 个 Tab 只能点击切换，左右滑动不再切换', (tester) async {
      tester.view.physicalSize = const Size(390 * 3, 1400 * 3);
      tester.view.devicePixelRatio = 3.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      Get.put(HealthController());
      await tester.pumpWidget(const MaterialApp(home: HealthPage()));
      await tester.pump();
      expect(tester.takeException(), isNull, reason: 'initial pump');

      final tabView = tester.widget<TabBarView>(find.byType(TabBarView));
      expect(tabView.physics, isA<NeverScrollableScrollPhysics>());
      final tabCtrl = tabView.controller!;
      expect(tabCtrl.index, 0);

      // 左滑 / 右滑都不切换 Tab
      await tester.drag(find.byType(TabBarView), const Offset(-300, 0));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull, reason: 'after left drag');
      expect(tabCtrl.index, 0);
      await tester.drag(find.byType(TabBarView), const Offset(300, 0));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull, reason: 'after right drag');
      expect(tabCtrl.index, 0);

      // 点击顶部 Tab 才切换
      await tester.tap(find.text('饮食'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull, reason: 'after tap 饮食');
      expect(tabCtrl.index, 1);
      await tester.tap(find.text('日历'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull, reason: 'after tap 日历');
      expect(tabCtrl.index, 3);
    });
  });
}
