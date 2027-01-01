import 'package:cabbbage/components/my_app_bar.dart';
import 'package:cabbbage/components/my_input_field.dart';
import 'package:cabbbage/components/my_quote_footer.dart';
import 'package:cabbbage/components/my_settings_tile.dart';
import 'package:cabbbage/components/my_trailing.dart';
import 'package:cabbbage/controllers/font_scale_controller.dart';
import 'package:cabbbage/controllers/settings_controller.dart';
import 'package:cabbbage/controllers/weather_controller.dart';
import 'package:cabbbage/services/cloud/cloud_sync_service.dart';
import 'package:cabbbage/services/widget_bridge.dart';
import 'package:cabbbage/tools/markdown_exporter.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:get_storage/get_storage.dart';
import 'package:cabbbage/theme/app_colors.dart';
import 'package:cabbbage/theme/glass.dart';

/// 设置页：昵称、深色模式（自动跟随系统 / 手动）、字体三档、系统管理、关于。
class SettingPage extends StatefulWidget {
  const SettingPage({super.key});

  @override
  State<SettingPage> createState() => _SettingPageState();
}

class _SettingPageState extends State<SettingPage> {
  final GetStorage box = GetStorage();

  String _userName = 'Guest';
  bool _autoDarkMode = true;
  bool _isDarkMode = false;
  bool _exporting = false;

  @override
  void initState() {
    super.initState();
    _userName = (box.read('userName') ?? 'Guest').toString();
    _autoDarkMode = box.read('autoDarkMode') ?? true;
    _isDarkMode = box.read('isDarkMode') ?? false;
  }

  void _applyThemeMode() {
    final mode = _autoDarkMode
        ? ThemeMode.system
        : (_isDarkMode ? ThemeMode.dark : ThemeMode.light);
    Get.changeThemeMode(mode);
  }

  Future<void> _editNickname() async {
    final ctl = TextEditingController(text: _userName);
    await showDialog<void>(
      context: context,
      builder: (ctx) => GlassAlertDialog(
        title: const Text('设置昵称'),
        content: MyInputField(
          controller: ctl,
          autofocus: true,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('取消'),
          ),
          TextButton(
            onPressed: () {
              final value = ctl.text.trim();
              if (value.isEmpty) return;
              box.write('userName', value);
              notifyCloudLocalChanged();
              if (Get.isRegistered<SettingsController>()) {
                Get.find<SettingsController>().setUserName(value);
              }
              setState(() => _userName = value);
              Navigator.pop(ctx);
              Get.snackbar('已保存', '昵称已设置为：$value',
                  duration: const Duration(seconds: 1),
                  snackPosition: SnackPosition.BOTTOM);
            },
            child: const Text('确定'),
          ),
        ],
      ),
    );
    ctl.dispose();
  }

  Future<void> _editWeatherCity() async {
    final weather = Get.find<WeatherController>();
    final ctl = TextEditingController(text: weather.manualCity);
    await showDialog<void>(
      context: context,
      builder: (ctx) => GlassAlertDialog(
        title: const Text('天气城市'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            MyInputField(
              controller: ctl,
              autofocus: true,
            ),
            const SizedBox(height: 8),
            Text(
              '留空时按网络 IP 自动定位当前城市',
              style: TextStyle(
                  fontSize: 12, color: Theme.of(ctx).colorScheme.tertiary),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('取消'),
          ),
          TextButton(
            onPressed: () {
              final value = ctl.text.trim();
              Navigator.pop(ctx);
              _saveWeatherCity(value);
            },
            child: const Text('确定'),
          ),
        ],
      ),
    );
    ctl.dispose();
  }

  Future<void> _saveWeatherCity(String value) async {
    final weather = Get.find<WeatherController>();
    await weather.setCity(value);
    if (mounted) setState(() {});
    Get.snackbar(
      '已保存',
      value.isEmpty ? '已恢复自动定位天气' : '天气城市已设置为：$value',
      duration: const Duration(seconds: 1),
      snackPosition: SnackPosition.BOTTOM,
    );
  }

  Future<void> _exportMarkdown() async {
    if (_exporting) return;
    setState(() => _exporting = true);
    try {
      final result = await MarkdownExporter.exportAll();
      if (!mounted) return;
      if (result == null) {
        Get.snackbar('已取消', '未选择保存位置',
            duration: const Duration(seconds: 1),
            snackPosition: SnackPosition.BOTTOM);
      } else {
        Get.snackbar(
          '导出成功',
          '已保存 ${result.count} 个 Markdown 文件到「${result.locationName}」',
          duration: const Duration(seconds: 3),
          snackPosition: SnackPosition.BOTTOM,
        );
      }
    } catch (e) {
      if (mounted) {
        Get.snackbar('导出失败', e.toString(),
            duration: const Duration(seconds: 3),
            snackPosition: SnackPosition.BOTTOM);
      }
    } finally {
      if (mounted) setState(() => _exporting = false);
    }
  }

  Future<void> _showWidgetGuide() async {
    final scheme = Theme.of(context).colorScheme;
    await showDialog<void>(
      context: context,
      builder: (ctx) => GlassAlertDialog(
        title: const Text('桌面小组件'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('长按桌面空白处 → 添加小部件 / 窗口小工具 → 开笔记，三个组件可单独添加：'),
            const SizedBox(height: 10),
            const Text('• 马拉松比赛助手：最近 3 场比赛倒计时'),
            const Text('• 待办事项：最近 3 条待办，右上角 ＋ 直接新增'),
            const Text('• 随机笔记：随机展示 3 条笔记'),
            const SizedBox(height: 10),
            Text(
              '组件数据随 App 数据变化自动刷新，点击任意组件进入对应页面。',
              style: TextStyle(fontSize: 12, color: scheme.tertiary),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('关闭'),
          ),
          TextButton(
            onPressed: () async {
              Navigator.pop(ctx);
              final ok = await WidgetBridge.syncNow();
              Get.snackbar(
                ok ? '已刷新' : '提示',
                ok ? '桌面小组件数据已刷新' : '当前设备不支持桌面小组件',
                duration: const Duration(seconds: 1),
                snackPosition: SnackPosition.BOTTOM,
              );
            },
            child: const Text('立即刷新'),
          ),
        ],
      ),
    );
  }

  /// 设置项之间的浅色分割线：左侧与设置项文字对齐（外 18 + 内 12），右侧留白 18。
  Widget _settingsDivider() => Padding(
        padding: const EdgeInsets.fromLTRB(30, 0, 18, 0),
        child: Container(height: 1, color: appLine(context)),
      );

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final accentFill = kAccentGreen.fill(context);
    final accentOn = kAccentGreen.on(context);
    final fontCtrl = Get.find<FontScaleController>();

    return Scaffold(
      appBar: const MyAppBar(title: '设置'),
      body: ListView(
        padding: const EdgeInsets.only(top: 8, bottom: 40),
        children: [
          MySettingsTile(
            title: '昵称',
            trailing: MyTrailing(text: _userName),
            onPressed: _editNickname,
          ),
          _settingsDivider(),
          MySettingsTile(
            title: '云端同步',
            trailing: const MyTrailing(),
            onPressed: () => Get.toNamed('/cloud'),
          ),
          _settingsDivider(),
          // 注意：WeatherController.manualCity 是普通 getter（读本地存储），
          // 不是 .obs 可观察变量，不能包在 Obx 里，否则 GetX 会抛
          // “[Get] the improper use of a GetX has been detected” 绿屏。
          // 城市修改后 _saveWeatherCity 里会 setState 重建。
          MySettingsTile(
            title: '天气城市',
            trailing: MyTrailing(
                text: Get.find<WeatherController>().manualCity.isEmpty
                    ? '自动定位'
                    : Get.find<WeatherController>().manualCity),
            onPressed: _editWeatherCity,
          ),
          _settingsDivider(),
          MySettingsTile(
            title: '自动切换黑夜模式',
            trailing: Switch(
              value: _autoDarkMode,
              activeColor: kAccentGreen.base,
              onChanged: (v) {
                setState(() => _autoDarkMode = v);
                box.write('autoDarkMode', v);
                notifyCloudLocalChanged();
                _applyThemeMode();
              },
            ),
            onPressed: () {
              setState(() => _autoDarkMode = !_autoDarkMode);
              box.write('autoDarkMode', _autoDarkMode);
              notifyCloudLocalChanged();
              _applyThemeMode();
            },
          ),
          if (!_autoDarkMode) ...[
            _settingsDivider(),
            MySettingsTile(
              title: '黑夜模式',
              trailing: Switch(
                value: _isDarkMode,
                activeColor: kAccentGreen.base,
                onChanged: (v) {
                  setState(() => _isDarkMode = v);
                  box.write('isDarkMode', v);
                  notifyCloudLocalChanged();
                  _applyThemeMode();
                },
              ),
              onPressed: () {
                setState(() => _isDarkMode = !_isDarkMode);
                box.write('isDarkMode', _isDarkMode);
                notifyCloudLocalChanged();
                _applyThemeMode();
              },
            ),
          ],
          _settingsDivider(),
          const SizedBox(height: 4),
          Padding(
            padding: const EdgeInsets.fromLTRB(30, 14, 30, 0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('字体大小', style: TextStyle(fontSize: 18)),
                const SizedBox(height: 10),
                Obx(() {
                  const keys = ['small', 'medium', 'large'];
                  const labels = {'small': '小', 'medium': '中', 'large': '大'};
                  const scales = {
                    'small': '0.88×',
                    'medium': '1.00×',
                    'large': '1.16×'
                  };
                  return Row(
                    children: keys.map((key) {
                      final selected = fontCtrl.level.value == key;
                      return Expanded(
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 4),
                          child: Semantics(
                            button: true,
                            selected: selected,
                            label: '字体${labels[key]} ${scales[key]}',
                            excludeSemantics: true,
                            child: Material(
                              color: selected ? accentFill : glassFill(context),
                              borderRadius: BorderRadius.circular(12),
                              clipBehavior: Clip.antiAlias,
                              child: InkWell(
                                onTap: () => fontCtrl.setLevel(key),
                                child: ConstrainedBox(
                                  constraints:
                                      const BoxConstraints(minHeight: 48),
                                  child: Padding(
                                    padding: const EdgeInsets.symmetric(
                                        vertical: 10),
                                    child: Column(
                                      mainAxisAlignment:
                                          MainAxisAlignment.center,
                                      children: [
                                        Text(
                                          labels[key]!,
                                          style: TextStyle(
                                            fontSize: 15,
                                            fontWeight: FontWeight.bold,
                                            color: selected
                                                ? accentOn
                                                : scheme.inversePrimary,
                                          ),
                                        ),
                                        const SizedBox(height: 2),
                                        Text(
                                          scales[key]!,
                                          style: TextStyle(
                                            fontSize: 10,
                                            color: selected
                                                ? accentOn
                                                    .withValues(alpha: 0.75)
                                                : scheme.tertiary,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                      );
                    }).toList(),
                  );
                }),
              ],
            ),
          ),
          const SizedBox(height: 14),
          _settingsDivider(),
          MySettingsTile(
            title: '自定义菜单',
            trailing: const MyTrailing(),
            onPressed: () => Get.toNamed('/pageMenu'),
          ),
          _settingsDivider(),
          MySettingsTile(
            title: '桌面小组件',
            trailing: const MyTrailing(),
            onPressed: _showWidgetGuide,
          ),
          _settingsDivider(),
          MySettingsTile(
            title: '导出全部数据（Markdown）',
            trailing: _exporting
                ? const SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const MyTrailing(),
            onPressed: _exportMarkdown,
          ),
          _settingsDivider(),
          MySettingsTile(
            title: '系统管理',
            trailing: const MyTrailing(),
            onPressed: () => Get.toNamed('/manage'),
          ),
          _settingsDivider(),
          MySettingsTile(
            title: '关于开笔记',
            trailing: const MyTrailing(),
            onPressed: () => Get.toNamed('/about'),
          ),
          // 随机语录：列表最后一项，随页面滚动
          const MyQuoteFooter(),
        ],
      ),
    );
  }
}
