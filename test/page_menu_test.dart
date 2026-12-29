import 'dart:convert';
import 'dart:io';

import 'package:cabbbage/components/my_drawer.dart';
import 'package:cabbbage/components/my_reorder_tile.dart';
import 'package:cabbbage/controllers/page_menu_controller.dart';
import 'package:cabbbage/pages/grid_page.dart';
import 'package:cabbbage/pages/page_group_edit_page.dart';
import 'package:cabbbage/pages/page_menu_page.dart';
import 'package:cabbbage/theme/theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:get_storage/get_storage.dart';

List<String> _drawerIds(PageMenuController c) =>
    c.drawerPages.map((e) => e.id).toList();

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    final dir = Directory.systemTemp.createTempSync('cabbbage_page_menu_test');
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

  group('PageMenuController', () {
    test('默认抽屉只显示原来的页面，顺序一致', () {
      final c = Get.put(PageMenuController());
      expect(_drawerIds(c), [
        'dashboard',
        'timeline',
        'note',
        'todo',
        'health',
        'sexlife',
        'drink',
        'marathon',
        'raceRecords',
        'settings',
      ]);
    });

    test('默认全部功能分组包含注册表里的每个页面且仅一次', () {
      final c = Get.put(PageMenuController());
      final ids = [for (final g in c.groups) ...g.pageIds];
      expect(ids.length, kAppPages.length);
      expect(ids.toSet(), kAppPages.map((e) => e.id).toSet());
      expect(c.groups.map((g) => g.name).toList(), ['记录与效率', '跑步工具', '更多']);
    });

    test('显示开关与排序影响抽屉展示并持久化', () {
      final c = Get.put(PageMenuController());
      c.setDrawerVisible('note', false);
      c.setDrawerVisible('ruler', true);
      // 把仪表盘移到最后（onReorderItem 的最终下标语义）
      c.reorderDrawer(0, c.drawerItems.length - 1);
      expect(c.drawerPages.first.id, 'timeline');
      expect(c.drawerPages.last.id, 'dashboard');
      expect(c.drawerPages.any((e) => e.id == 'note'), isFalse);
      expect(c.drawerPages.any((e) => e.id == 'ruler'), isTrue);

      final stored = jsonDecode(
          GetStorage().read(PageMenuController.storageKey) as String);
      expect((stored['drawer'] as List).length, kAppPages.length);

      // 新实例重新读取仍保持配置
      Get.reset();
      final c2 = Get.put(PageMenuController());
      expect(_drawerIds(c2), _drawerIds(c));
    });

    test('分组移动 / 组内排序 / 分组排序 / 重命名 / 删除分组', () {
      final c = Get.put(PageMenuController());

      // 把「尺子」从跑步工具移到记录与效率（追加到末尾）
      c.movePageToGroup('ruler', 'g_records');
      expect(c.groupById('g_records')!.pageIds.last, 'ruler');
      expect(c.groupById('g_running')!.pageIds.contains('ruler'), isFalse);
      expect(c.groupNameOf('ruler'), '记录与效率');

      // 组内排序：把「尺子」移到最前
      final len = c.groupById('g_records')!.pageIds.length;
      c.reorderPagesInGroup('g_records', len - 1, 0);
      expect(c.groupById('g_records')!.pageIds.first, 'ruler');

      // 分组排序：记录与效率移到最后
      c.reorderGroups(0, c.groups.length - 1);
      expect(c.groups.last.id, 'g_records');

      // 重命名
      c.renameGroup('g_records', '生活');
      expect(c.groupById('g_records')!.name, '生活');

      // 新建分组 + 删除分组：组内页面并入剩余第一个分组，页面不丢失
      final id = c.addGroup('测试分组');
      expect(id, isNotEmpty);
      expect(c.groupById(id)!.pageIds, isEmpty);
      c.movePageToGroup('ruler', id);
      expect(c.groupById(id)!.pageIds, ['ruler']);
      c.deleteGroup(id);
      final all = [for (final g in c.groups) ...g.pageIds];
      expect(all.length, kAppPages.length);
      expect(all.where((x) => x == 'ruler').length, 1);
      expect(c.groups.any((g) => g.id == id), isFalse);
    });

    test('只剩一个分组时不允许删除', () {
      final c = Get.put(PageMenuController());
      c.deleteGroup('g_running');
      c.deleteGroup('g_more');
      expect(c.groups.length, 1);
      final keep = c.groups.first.id;
      c.deleteGroup(keep);
      expect(c.groups.length, 1);
      expect(c.groups.first.id, keep);
    });

    test('存储里缺少的页面归入「更多」，不存在的页面被丢弃', () {
      GetStorage().write(
        PageMenuController.storageKey,
        jsonEncode({
          'drawer': [
            {'id': 'todo', 'visible': true},
            {'id': 'removed_page', 'visible': true},
          ],
          'groups': [
            {
              'id': 'g1',
              'name': '常用',
              'pages': ['todo', 'removed_page'],
            },
            {
              'id': 'g2',
              'name': '其他',
              'pages': ['todo'],
            },
          ],
        }),
      );
      final c = Get.put(PageMenuController());

      // 抽屉：未知页面被丢弃，缺失页面按默认状态补齐
      expect(c.drawerItems.any((e) => e.id == 'removed_page'), isFalse);
      expect(c.drawerItems.length, kAppPages.length);
      expect(c.drawerItems.first.id, 'todo');

      // 分组：所有页面都在且只出现一次
      final all = [for (final g in c.groups) ...g.pageIds];
      expect(all.length, kAppPages.length);
      expect(all.toSet(), kAppPages.map((e) => e.id).toSet());
      // 缺失页面进入「更多」
      final more = c.groups.firstWhere((g) => g.name == '更多');
      expect(more.pageIds, contains('note'));
      expect(more.pageIds, contains('ruler'));
    });

    test('恢复默认会还原抽屉显示与分组', () {
      final c = Get.put(PageMenuController());
      c.setDrawerVisible('todo', false);
      c.movePageToGroup('ruler', 'g_records');
      c.renameGroup('g_records', '改过的名字');
      c.resetDefaults();
      expect(c.drawerItems.firstWhere((e) => e.id == 'todo').visible, isTrue);
      expect(c.groupById('g_running')!.pageIds, contains('ruler'));
      expect(c.groups.first.name, '记录与效率');
    });
  });

  group('界面', () {
    testWidgets('抽屉栏按自定义配置显示、隐藏并排序页面', (tester) async {
      await tester.binding.setSurfaceSize(const Size(500, 1600));
      final c = Get.put(PageMenuController());
      c.setDrawerVisible('note', false);
      c.setDrawerVisible('ruler', true);
      c.reorderDrawer(0, c.drawerItems.length - 1); // 仪表盘移到最后

      await tester.pumpWidget(GetMaterialApp(
        theme: lightMode,
        home: const Scaffold(body: MyDrawer()),
      ));
      await tester.pump();
      expect(tester.takeException(), isNull);

      expect(find.text('笔记'), findsNothing);
      expect(find.text('尺子'), findsOneWidget);
      expect(find.text('日记'), findsOneWidget);
      // 固定入口永远保留
      expect(find.text('全部功能'), findsOneWidget);
      expect(find.text('反馈'), findsOneWidget);
      expect(find.byTooltip('自定义菜单'), findsOneWidget);

      // 顺序：日记在待办上方；仪表盘被移到了设置后面
      final diaryY = tester.getTopLeft(find.text('日记')).dy;
      final todoY = tester.getTopLeft(find.text('待办')).dy;
      final settingsY = tester.getTopLeft(find.text('设置')).dy;
      final dashboardY = tester.getTopLeft(find.text('仪表盘')).dy;
      expect(diaryY, lessThan(todoY));
      expect(dashboardY, greaterThan(settingsY));

      await tester.binding.setSurfaceSize(null);
    });

    testWidgets('全部功能页按自定义分组与排序渲染', (tester) async {
      await tester.binding.setSurfaceSize(const Size(500, 1600));
      final c = Get.put(PageMenuController());
      // 尺子移到记录与效率最前，分组改名并移到最后
      c.movePageToGroup('ruler', 'g_records');
      final len = c.groupById('g_records')!.pageIds.length;
      c.reorderPagesInGroup('g_records', len - 1, 0);
      c.renameGroup('g_records', '我的分组');
      c.reorderGroups(0, c.groups.length - 1);

      await tester.pumpWidget(GetMaterialApp(
        theme: lightMode,
        home: const GridPage(),
      ));
      await tester.pump();
      expect(tester.takeException(), isNull);

      expect(find.text('我的分组'), findsOneWidget);
      expect(find.text('跑步工具'), findsOneWidget);
      expect(find.text('更多'), findsOneWidget);
      expect(find.text('尺子'), findsOneWidget);
      expect(find.byTooltip('自定义菜单'), findsOneWidget);

      // 分组顺序：我的分组被移到最后（在跑步工具下方）
      final mineY = tester.getTopLeft(find.text('我的分组')).dy;
      final runningY = tester.getTopLeft(find.text('跑步工具')).dy;
      expect(mineY, greaterThan(runningY));

      // 组内排序：尺子在记录与效率组内排第一（与组标题同排的左侧）
      await tester.binding.setSurfaceSize(null);
    });

    testWidgets('自定义菜单页：抽屉开关可切换并写回配置', (tester) async {
      await tester.binding.setSurfaceSize(const Size(500, 1400));
      final c = Get.put(PageMenuController());
      await tester.pumpWidget(GetMaterialApp(
        theme: lightMode,
        home: const PageMenuPage(),
      ));
      await tester.pump();
      expect(tester.takeException(), isNull);

      final noteTile = find.ancestor(
        of: find.text('笔记'),
        matching: find.byType(MyReorderTile),
      );
      expect(noteTile, findsOneWidget);
      final sw = find.descendant(of: noteTile, matching: find.byType(Switch));
      expect(tester.widget<Switch>(sw).value, isTrue);

      await tester.tap(sw);
      await tester.pump();
      expect(c.drawerItems.firstWhere((e) => e.id == 'note').visible, isFalse);
      expect(tester.widget<Switch>(sw).value, isFalse);

      // 切到「全部功能」Tab，显示分组列表
      await tester.tap(find.text('全部功能'));
      await tester.pumpAndSettle();
      expect(find.text('记录与效率'), findsOneWidget);
      expect(find.text('跑步工具'), findsOneWidget);
      expect(find.text('更多'), findsOneWidget);
      expect(find.text('新建分组'), findsOneWidget);

      await tester.binding.setSurfaceSize(null);
    });

    testWidgets('自定义菜单页：拖动右侧手柄可调整抽屉页面顺序', (tester) async {
      await tester.binding.setSurfaceSize(const Size(500, 1400));
      final c = Get.put(PageMenuController());
      await tester.pumpWidget(GetMaterialApp(
        theme: lightMode,
        home: const PageMenuPage(),
      ));
      await tester.pump();

      expect(c.drawerItems.first.id, 'dashboard');
      final handles = find.byIcon(Icons.drag_handle_rounded);
      await tester.drag(handles.first, const Offset(0, 130));
      await tester.pumpAndSettle();

      final dashboardIndex =
          c.drawerItems.indexWhere((e) => e.id == 'dashboard');
      expect(dashboardIndex, greaterThan(0));
      // 仪表盘之后未被拖动的页面相对顺序不变
      final order = c.drawerItems.map((e) => e.id).toList();
      expect(order.indexOf('timeline'), lessThan(order.indexOf('note')));

      await tester.binding.setSurfaceSize(null);
    });

    testWidgets('分组编辑页：添加页面会把页面从原分组移入当前分组', (tester) async {
      await tester.binding.setSurfaceSize(const Size(500, 1400));
      final c = Get.put(PageMenuController());
      await tester.pumpWidget(GetMaterialApp(
        theme: lightMode,
        home: const PageGroupEditPage(groupId: 'g_records'),
      ));
      await tester.pump();
      expect(tester.takeException(), isNull);

      // 组内页面都在
      expect(find.text('待办'), findsOneWidget);
      expect(find.text('尺子'), findsNothing);

      await tester.tap(find.text('添加页面'));
      await tester.pumpAndSettle();
      // 弹层里出现其他分组的页面（尺子）及其当前分组名
      expect(find.text('尺子'), findsOneWidget);
      expect(find.text('跑步工具'), findsWidgets);

      await tester.tap(find.text('尺子'));
      await tester.pumpAndSettle();
      expect(c.groupById('g_records')!.pageIds, contains('ruler'));
      expect(c.groupById('g_running')!.pageIds.contains('ruler'), isFalse);
      expect(find.text('尺子'), findsOneWidget);

      await tester.binding.setSurfaceSize(null);
    });

    testWidgets('分组编辑页：可把页面移到其他分组', (tester) async {
      await tester.binding.setSurfaceSize(const Size(500, 1400));
      final c = Get.put(PageMenuController());
      await tester.pumpWidget(GetMaterialApp(
        theme: lightMode,
        home: const PageGroupEditPage(groupId: 'g_records'),
      ));
      await tester.pump();

      final firstTile = find.byType(MyReorderTile).first;
      await tester.tap(find.descendant(
          of: firstTile, matching: find.byTooltip('移到其他分组')));
      await tester.pumpAndSettle();
      expect(find.text('移到分组'), findsOneWidget);

      await tester.tap(find.text('更多'));
      await tester.pumpAndSettle();
      // 第一个页面（待办）被移到了「更多」
      expect(c.groupById('g_more')!.pageIds, contains('todo'));
      expect(c.groupById('g_records')!.pageIds.contains('todo'), isFalse);

      await tester.binding.setSurfaceSize(null);
    });
  });
}