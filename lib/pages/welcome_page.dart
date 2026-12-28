import 'package:cabbbage/components/my_button.dart';
import 'package:cabbbage/theme/app_colors.dart';
import 'package:cabbbage/models/database.dart';
import 'package:cabbbage/models/seed_data.dart';
import 'package:cabbbage/tools/tools.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:get_storage/get_storage.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:cabbbage/theme/glass.dart';

class WelcomePage extends StatelessWidget {
  const WelcomePage({super.key});

  @override
  Widget build(BuildContext context) {
    Database db = Get.find();

    return Scaffold(
        appBar: GlassBar(title: const Text('开笔记', style: TextStyle(fontSize: 18))),
        body: Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Image.asset(
                "assets/images/logo.png",
                width: 100,
              ),
              const SizedBox(height: 18),
              const Text(
                '开笔记',
                style: TextStyle(fontSize: 24, fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 6),
              Text(
                '又卷又菜的笔记 App',
                style: TextStyle(fontSize: 13, color: appSub(context)),
              ),
              const SizedBox(height: 30),
              MyButton(
                  text: "进入程序",
                  color: kAccentGreen.light,
                  onPressed: () async {
                    GetStorage box = GetStorage();
                    box.write('isFirstRun', false);
                    // 记录安装包的 buildNumber，供 isFirstRun() 判断；版本展示统一读取 PackageInfo
                    final info = await PackageInfo.fromPlatform();
                    final buildNumber = int.tryParse(info.buildNumber) ?? 0;
                    if (buildNumber > 0) {
                      box.write('buildNumber', buildNumber);
                    }

                    if (!box.hasData('userName')) {
                      box.write('userName', 'Guest');
                    }
                    // 生成UUID
                    if (!box.hasData('uuid')) {
                      box.write('uuid', Tools.getUUID());
                    }

                    if (!box.hasData('autoDarkMode')) {
                      box.write('autoDarkMode', true);
                    }
                    if (!box.hasData('isDarkMode')) {
                      box.write('isDarkMode', false);
                    }
                    // 写入马拉松默认数据（仅当本地没有任何赛事时）
                    await db.fetchMarathons();
                    if (db.rawMarathons.isEmpty) {
                      for (final m in SeedData.marathons) {
                        await db.addMarathon(
                            m.name, m.time, m.start, m.finish, '', '', '', 0);
                      }
                    }
                    // 写入示例笔记（仅当没有任何笔记时）
                    await db.fetchNotes();
                    if (db.currentNotes.isEmpty) {
                      for (final text in SeedData.noteTexts) {
                        await db.addNote(text);
                      }
                    }
                    Get.offNamed('/dashboard');
                  }),
            ],
          ),
        ));
  }
}
