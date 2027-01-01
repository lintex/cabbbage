import 'package:cabbbage/components/my_icon.dart';
import 'package:cabbbage/controllers/page_menu_controller.dart';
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
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';

class MyDrawer extends StatelessWidget {
  const MyDrawer({super.key, this.onShowDashboard});

  /// 点击「仪表盘」时调用：主页容器内切回仪表盘页。
  /// 为空时（仪表盘独立页面）只关闭抽屉即可。
  final VoidCallback? onShowDashboard;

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
    final menu = Get.find<PageMenuController>();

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
            Row(
              children: [
                Expanded(
                  child: GestureDetector(
                    onTap: () => Get.toNamed('/settings'),
                    child: Padding(
                      padding: const EdgeInsets.only(left: 18),
                      child: Obx(() => Text(
                            sc.userName.value.isEmpty
                                ? 'Guest'
                                : sc.userName.value,
                            style: const TextStyle(fontSize: 25),
                          )),
                    ),
                  ),
                ),
                Tooltip(
                  message: '自定义菜单',
                  child: GlassIconButton(
                    icon: const Icon(Icons.tune_rounded),
                    size: 36,
                    iconSize: 18,
                    onPressed: () {
                      Navigator.of(context).pop();
                      Get.toNamed('/pageMenu');
                    },
                  ),
                ),
                const SizedBox(width: 6),
              ],
            ),
            const SizedBox(height: 10),
            Expanded(
              child: Obx(() {
                final pages = menu.drawerPages;
                return ListView(
                  padding: EdgeInsets.zero,
                  children: [
                    // 自定义显示与排序的页面
                    for (final entry in pages)
                      _item(
                        context,
                        icon: entry.icon,
                        title: entry.title,
                        accent: entry.accent,
                        onTap: () {
                          Navigator.of(context).pop();
                          // 仪表盘：在主页容器内切回仪表盘页；
                          // 其他页面正常推入对应路由
                          if (entry.id == 'dashboard') {
                            onShowDashboard?.call();
                          } else {
                            Get.toNamed(entry.route);
                          }
                        },
                      ),
                    // 固定入口：全部功能（隐藏页面的兜底入口）与反馈
                    _item(
                      context,
                      icon: Icons.apps_rounded,
                      title: '全部功能',
                      onTap: () {
                        Navigator.of(context).pop();
                        Get.toNamed('/grid');
                      },
                    ),
                    _item(
                      context,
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
                      },
                    ),
                  ],
                );
              }),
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