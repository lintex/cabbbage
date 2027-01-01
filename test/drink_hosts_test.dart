import 'dart:io';

import 'package:cabbbage/controllers/drink_controller.dart';
import 'package:cabbbage/pages/drink_page.dart';
import 'package:cabbbage/theme/theme.dart';
import 'package:cabbbage/tools/tools.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:get_storage/get_storage.dart';

Future<void> _pumpDrinkPage(WidgetTester tester) async {
  tester.view.physicalSize = const Size(1080, 2400);
  tester.view.devicePixelRatio = 3.0;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    GetMaterialApp(theme: lightMode, home: const DrinkPage()),
  );
  await tester.pumpAndSettle();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    final dir = Directory.systemTemp.createTempSync('cabbbage_drink_hosts_test');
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

  testWidgets('新记录通过搜索添加多个主人家，保存后保留全部人名', (tester) async {
    final ctrl = Get.put(DrinkController());
    await _pumpDrinkPage(tester);

    await tester.tap(find.text('记一笔'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('主人家').last);
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextField).last, '张三');
    await tester.pumpAndSettle();
    await tester.tap(find.text('添加“张三”'));
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextField).last, '李四');
    await tester.pumpAndSettle();
    await tester.tap(find.text('添加“李四”'));
    await tester.pumpAndSettle();

    expect(find.textContaining('完成 · 已选 2 人'), findsOneWidget);
    await tester.tap(find.textContaining('完成 · 已选').first);
    await tester.pumpAndSettle();

    await tester.ensureVisible(find.text('保存记录'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('保存记录'));
    await tester.pumpAndSettle();

    expect(ctrl.records.length, 1);
    expect(ctrl.records.first.hosts, ['张三', '李四']);
    expect(find.text('张三、李四'), findsWidgets);
  });

  testWidgets('编辑已有记录时从名单多选主人家，保存后保留全部人名', (tester) async {
    await GetStorage().write('drink_people', ['张三', '李四', '王五']);
    await GetStorage().write('drink_records', [
      {
        'id': 'r1',
        'date': Tools.dateStr(0),
        'time': '19:00',
        'hosts': ['张三'],
        'companions': <String>[],
        'place': '家',
        'baijiuLiang': 0,
        'baijiuBrand': '',
        'beerBottles': 0,
        'beerBrand': '',
        'drunkenness': 3,
        'cost': 0,
        'note': '',
      }
    ]);
    final ctrl = Get.put(DrinkController());
    await _pumpDrinkPage(tester);

    await tester.tap(find.text('张三').first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('主人家').last);
    await tester.pumpAndSettle();

    await tester.tap(find.text('李四').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('王五').last);
    await tester.pumpAndSettle();
    expect(find.textContaining('完成 · 已选 3 人'), findsOneWidget);

    await tester.tap(find.textContaining('完成 · 已选').first);
    await tester.pumpAndSettle();

    await tester.ensureVisible(find.text('保存记录'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('保存记录'));
    await tester.pumpAndSettle();

    expect(ctrl.records.first.hosts, ['张三', '李四', '王五']);
    final raw = GetStorage().read('drink_records');
    expect((raw as List).first['hosts'], ['张三', '李四', '王五']);
  });

  testWidgets('选完人直接关闭选择弹窗（不点完成）也不会丢失已选的人', (tester) async {
    await GetStorage().write('drink_people', ['张三', '李四', '王五']);
    final ctrl = Get.put(DrinkController());
    await _pumpDrinkPage(tester);

    await tester.tap(find.text('记一笔'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('主人家').last);
    await tester.pumpAndSettle();

    await tester.tap(find.text('张三').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('李四').last);
    await tester.pumpAndSettle();

    // 点选择弹窗右上角关闭（不点底部完成）
    await tester.tap(
      find.widgetWithIcon(IconButton, Icons.close_rounded).last,
    );
    await tester.pumpAndSettle();

    await tester.ensureVisible(find.text('保存记录'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('保存记录'));
    await tester.pumpAndSettle();

    expect(ctrl.records.first.hosts, ['张三', '李四']);
  });
}
