import 'package:cabbbage/components/my_icon.dart';
import 'package:cabbbage/controllers/settings_controller.dart';
import 'package:cabbbage/theme/app_colors.dart';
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

  /// 抽屉菜单项：模块入口用统一调色板的强调色，工具类入口用中性灰，
  /// 不再出现 Material 自带的一整排随机颜色（蓝/绿/粉/青/靛…）。
  Widget _item(
    BuildContext context, {
    required IconData icon,
    required String title,
    required VoidCallback onTap,
    AppAccent? accent,
  }) {
    return ListTile(
      leading: MyIcon(icon, color: (accent ?? kAccentGrey).ink(context)),
      title: Text(title),
      onTap: onTap,
    );
  }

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
                  _item(context,
                      icon: Icons.space_dashboard_outlined,
                      title: '仪表盘',
                      accent: kAccentGreen,
                      onTap: () => Get.back()),
                  _item(context,
                      icon: Icons.insights_outlined,
                      title: '日记',
                      accent: kAccentBlue,
                      onTap: () => Get.toNamed('/timeline')),
                  _item(context,
                      icon: CupertinoIcons.doc_text,
                      title: '笔记',
                      accent: kAccentPurple,
                      onTap: () => Get.toNamed('/note')),
                  _item(context,
                      icon: Icons.check_box_outlined,
                      title: '待办',
                      accent: kAccentBlue,
                      onTap: () => Get.toNamed('/todo')),
                  _item(context,
                      icon: Icons.monitor_heart_outlined,
                      title: '健康记录',
                      accent: kAccentGreen,
                      onTap: () => Get.toNamed('/health')),
                  _item(context,
                      icon: Icons.favorite_outline_rounded,
                      title: '性生活记录',
                      accent: kAccentPink,
                      onTap: () => Get.toNamed('/sexlife')),
                  _item(context,
                      icon: Icons.local_bar_outlined,
                      title: '喝酒记录',
                      accent: kAccentAmber,
                      onTap: () => Get.toNamed('/drink')),
                  _item(context,
                      icon: Icons.run_circle_outlined,
                      title: '比赛助手',
                      accent: kAccentOrange,
                      onTap: () => Get.toNamed('/marathon')),
                  _item(context,
                      icon: Icons.emoji_events_outlined,
                      title: '参赛记录',
                      accent: kAccentOrange,
                      onTap: () => Get.toNamed('/raceRecords')),
                  _item(context,
                      icon: Icons.apps_rounded,
                      title: '全部功能',
                      onTap: () => Get.toNamed('/grid')),
                  _item(context,
                      icon: CupertinoIcons.gear_alt,
                      title: '设置',
                      onTap: () => Get.toNamed('/settings')),
                  _item(context,
                      icon: CupertinoIcons.ellipses_bubble,
                      title: '反馈',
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
                      }),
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
