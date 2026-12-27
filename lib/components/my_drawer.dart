import 'package:cabbbage/components/my_icon.dart';
import 'package:cabbbage/controllers/settings_controller.dart';
import 'package:cabbbage/theme/glass.dart';
import 'package:cabbbage/tools/app_version.dart';
import 'package:cabbbage/tools/tools.dart';
import 'package:feedback/feedback.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_email_sender/flutter_email_sender.dart';
import 'package:get/get.dart';
import 'package:get_storage/get_storage.dart';

class MyDrawer extends StatelessWidget {
  const MyDrawer({super.key});

  @override
  Widget build(BuildContext context) {
    final sc = Get.isRegistered<SettingsController>()
        ? Get.find<SettingsController>()
        : Get.put(SettingsController());
    final GetStorage box = GetStorage();
    sc.userName.value = (box.read('userName') ?? 'Guest').toString();

    return Drawer(
      width: 268,
      backgroundColor: Colors.transparent,
      surfaceTintColor: Colors.transparent,
      shadowColor: Colors.transparent,
      elevation: 0,
      child: GlassPanel(
        margin: const EdgeInsets.fromLTRB(10, 12, 8, 12),
        padding: const EdgeInsets.fromLTRB(10, 52, 10, 10),
        borderRadius: 28,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            GestureDetector(
              onTap: () => Get.toNamed('/settings'),
              child: Padding(
                padding: const EdgeInsets.only(left: 18),
                child: Obx(() => Text(
                      sc.userName.value.isEmpty ? 'Guest' : sc.userName.value,
                      style:
                          const TextStyle(fontSize: 25),
                    )),
              ),
            ),
            const SizedBox(height: 10),
            Expanded(
              child: ListView(
                padding: EdgeInsets.zero,
                children: [
                  ListTile(
                    leading: const MyIcon(
                      Icons.space_dashboard_outlined,
                      color: Colors.lightBlue,
                    ),
                    title: const Text("仪表盘"),
                    onTap: () => Get.back(),
                  ),
                  ListTile(
                    leading: const MyIcon(
                      Icons.insights_outlined,
                      color: Colors.blue,
                    ),
                    title: const Text("日记"),
                    onTap: () => Get.toNamed('/timeline'),
                  ),
                  ListTile(
                    leading: const MyIcon(
                      CupertinoIcons.doc_text,
                      color: Colors.green,
                    ),
                    title: const Text("笔记"),
                    onTap: () => Get.toNamed('/note'),
                  ),
                  ListTile(
                    leading: const MyIcon(
                      Icons.check_box_outlined,
                      color: Colors.lightGreen,
                    ),
                    title: const Text("待办"),
                    onTap: () => Get.toNamed('/todo'),
                  ),
                  ListTile(
                    leading: const MyIcon(
                      Icons.monitor_heart_outlined,
                      color: Colors.pinkAccent,
                    ),
                    title: const Text("健康记录"),
                    onTap: () => Get.toNamed('/health'),
                  ),
                  ListTile(
                    leading: const MyIcon(
                      Icons.favorite_outline_rounded,
                      color: Color(0xFFE45C86),
                    ),
                    title: const Text("性生活记录"),
                    onTap: () => Get.toNamed('/sexlife'),
                  ),
                  ListTile(
                    leading: const MyIcon(
                      Icons.local_bar_outlined,
                      color: Color(0xFFD4882A),
                    ),
                    title: const Text("喝酒记录"),
                    onTap: () => Get.toNamed('/drink'),
                  ),
                  ListTile(
                    leading: const MyIcon(
                      Icons.run_circle_outlined,
                      color: Colors.orange,
                    ),
                    title: const Text("比赛助手"),
                    onTap: () => Get.toNamed('/marathon'),
                  ),
                  ListTile(
                    leading: const MyIcon(
                      Icons.apps_rounded,
                      color: Colors.indigo,
                    ),
                    title: const Text("全部功能"),
                    onTap: () => Get.toNamed('/grid'),
                  ),
                  ListTile(
                    leading: const MyIcon(
                      CupertinoIcons.gear_alt,
                      color: Colors.teal,
                    ),
                    title: const Text("设置"),
                    onTap: () => Get.toNamed('/settings'),
                  ),
                  ListTile(
                    leading: const MyIcon(
                      CupertinoIcons.ellipses_bubble,
                      color: Colors.cyan,
                    ),
                    title: const Text("反馈"),
                    onTap: () {
                      BetterFeedback.of(context)
                          .show((UserFeedback feedback) async {
                        final screenshotFilePath =
                            await Tools.writeImageToStorage(
                                feedback.screenshot);

                        final Email email = Email(
                          body: feedback.text,
                          subject: 'Cabbbage Feedback',
                          recipients: ['cabbbage@qq.com'],
                          attachmentPaths: [screenshotFilePath],
                          isHTML: false,
                        );

                        String platformResponse;
                        try {
                          await FlutterEmailSender.send(email);
                          platformResponse = 'success';
                        } catch (error) {
                          debugPrint(error.toString());
                          platformResponse = error.toString();
                        }
                        if (platformResponse == 'success') {
                          Get.snackbar("Thanks", "感谢你的反馈!");
                        }
                      });
                    },
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.only(left: 15),
              child: GestureDetector(
                onTap: () => Get.toNamed('/about'),
                child: FutureBuilder<String>(
                  future: readAppVersion(),
                  builder: (context, snapshot) {
                    final version = snapshot.data ?? '';
                    return Text(
                      version.isEmpty ? '' : 'Version: $version',
                      // 跟随主题的三级文字色：白天是深灰、夜间是中灰，
                      // 避免写死的浅灰在白天浅色玻璃上看不清
                      style: TextStyle(
                        fontSize: 12,
                        color: Theme.of(context).colorScheme.tertiary,
                      ),
                    );
                  },
                ),
              ),
            ),
            const SizedBox(height: 20),
          ],
        ),
      ),
    );
  }
}
