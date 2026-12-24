import 'package:cabbbage/components/my_app_bar.dart';
import 'package:cabbbage/components/my_input_field.dart';
import 'package:cabbbage/components/my_quote_footer.dart';
import 'package:cabbbage/components/my_settings_tile.dart';
import 'package:cabbbage/components/my_trailing.dart';
import 'package:cabbbage/controllers/font_scale_controller.dart';
import 'package:cabbbage/controllers/settings_controller.dart';
import 'package:cabbbage/controllers/weather_controller.dart';
import 'package:cabbbage/services/widget_bridge.dart';
import 'package:cabbbage/tools/markdown_exporter.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';
import 'package:get_storage/get_storage.dart';

/// 设置页：昵称、UUID、深色模式（自动跟随系统 / 手动）、字体三档、系统管理、关于。
class SettingPage extends StatefulWidget {
  const SettingPage({super.key});

  @override
  State<SettingPage> createState() => _SettingPageState();
}

class _SettingPageState extends State<SettingPage> {
  final GetStorage box = GetStorage();

  String _userName = 'Guest';
  String _uuid = '';
  bool _autoDarkMode = true;
  bool _isDarkMode = false;
  bool _exporting = false;

  @override
  void initState() {
    super.initState();
    _userName = (box.read('userName') ?? 'Guest').toString();
    _uuid = (box.read('uuid') ?? '').toString();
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
      builder: (ctx) => AlertDialog(
        title: const Text('设置昵称'),
        content: MyInputField(
          controller: ctl,
          hint: '输入你想用的昵称',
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
      builder: (ctx) => AlertDialog(
        title: const Text('天气城市'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            MyInputField(
              controller: ctl,
              hint: '如：襄阳（留空则自动定位）',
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

  Future<void> _copyUuid() async {
    if (_uuid.isEmpty) {
      Get.snackbar('提示', '暂无 UUID',
          duration: const Duration(seconds: 1),
          snackPosition: SnackPosition.BOTTOM);
      return;
    }
    await Clipboard.setData(ClipboardData(text: _uuid));
    Get.snackbar('已复制', 'UUID 已复制到剪贴板',
        duration: const Duration(seconds: 1),
        snackPosition: SnackPosition.BOTTOM);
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
      builder: (ctx) => AlertDialog(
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

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final accent = Theme.of(context).focusColor;
    final fontCtrl = Get.find<FontScaleController>();
    final shortUuid = _uuid.isEmpty
        ? '未知'
        : '${_uuid.substring(0, _uuid.length < 8 ? _uuid.length : 8)}...';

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
          MySettingsTile(
            title: 'UUID',
            subtitle: '系统自动生成，点击复制',
            trailing: MyTrailing(text: shortUuid),
            onPressed: _copyUuid,
          ),
          MySettingsTile(
            title: '云端同步',
            subtitle: '登录账号，多设备同步数据',
            trailing: const MyTrailing(),
            onPressed: () => Get.toNamed('/cloud'),
          ),
          Obx(() {
            final weather = Get.find<WeatherController>();
            final manual = weather.manualCity;
            final detected = weather.city.value;
            final String subtitle;
            if (manual.isNotEmpty) {
              subtitle = '顶部天气图标按该城市显示，点击可修改';
            } else if (detected.isEmpty) {
              subtitle = '按网络 IP 自动定位，点击可手动设置城市';
            } else {
              subtitle = '自动定位：$detected，点击可手动设置城市';
            }
            return MySettingsTile(
              title: '天气城市',
              subtitle: subtitle,
              trailing: MyTrailing(text: manual.isEmpty ? '自动定位' : manual),
              onPressed: _editWeatherCity,
            );
          }),
          MySettingsTile(
            title: '自动切换黑夜模式',
            subtitle: '跟随系统深浅色自动切换',
            trailing: Switch(
              value: _autoDarkMode,
              activeColor: Colors.lightGreen,
              onChanged: (v) {
                setState(() => _autoDarkMode = v);
                box.write('autoDarkMode', v);
                _applyThemeMode();
              },
            ),
            onPressed: () {
              setState(() => _autoDarkMode = !_autoDarkMode);
              box.write('autoDarkMode', _autoDarkMode);
              _applyThemeMode();
            },
          ),
          if (!_autoDarkMode)
            MySettingsTile(
              title: '黑夜模式',
              subtitle: '手动切换深色 / 浅色',
              trailing: Switch(
                value: _isDarkMode,
                activeColor: Colors.lightGreen,
                onChanged: (v) {
                  setState(() => _isDarkMode = v);
                  box.write('isDarkMode', v);
                  _applyThemeMode();
                },
              ),
              onPressed: () {
                setState(() => _isDarkMode = !_isDarkMode);
                box.write('isDarkMode', _isDarkMode);
                _applyThemeMode();
              },
            ),
          const SizedBox(height: 4),
          Padding(
            padding: const EdgeInsets.fromLTRB(30, 14, 30, 0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('字体大小', style: TextStyle(fontSize: 18)),
                const SizedBox(height: 2),
                Text(
                  '调整全应用文字缩放，立即生效并自动记忆',
                  style: TextStyle(fontSize: 13, color: scheme.tertiary),
                ),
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
                          child: GestureDetector(
                            onTap: () => fontCtrl.setLevel(key),
                            child: Container(
                              padding: const EdgeInsets.symmetric(vertical: 10),
                              decoration: BoxDecoration(
                                color: selected ? accent : scheme.primary,
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: Column(
                                children: [
                                  Text(
                                    labels[key]!,
                                    style: TextStyle(
                                      fontSize: 15,
                                      fontWeight: FontWeight.bold,
                                      color: selected
                                          ? Colors.white
                                          : scheme.inversePrimary,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    scales[key]!,
                                    style: TextStyle(
                                      fontSize: 10,
                                      color: selected
                                          ? Colors.white70
                                          : scheme.tertiary,
                                    ),
                                  ),
                                ],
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
          MySettingsTile(
            title: '桌面小组件',
            subtitle: '马拉松比赛助手 · 待办事项 · 随机笔记',
            trailing: const MyTrailing(),
            onPressed: _showWidgetGuide,
          ),
          MySettingsTile(
            title: '导出全部数据（Markdown）',
            subtitle: _exporting ? '正在导出，请稍候…' : '各分类分别一个 .md 文件，可选择保存位置',
            trailing: const MyTrailing(),
            onPressed: _exportMarkdown,
          ),
          MySettingsTile(
            title: '系统管理',
            subtitle: '本地版本号等参数',
            trailing: const MyTrailing(),
            onPressed: () => Get.toNamed('/manage'),
          ),
          MySettingsTile(
            title: '关于开笔记',
            subtitle: '版本信息、检查更新',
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
