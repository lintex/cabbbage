import 'dart:io';

import 'package:cabbbage/components/my_app_bar.dart';
import 'package:cabbbage/components/my_button.dart';
import 'package:cabbbage/services/update_service.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:path_provider/path_provider.dart';

String currentVersion = '';

/// 拼装用于展示的完整版本号。
/// 现行版本号为「两位年份.月日.时分」三段式（如 26.1223.1521），发版构建的
/// build-name 已是完整版本号，此时直接使用，不再追加 buildNumber（26122315），
/// 避免出现 26.1223.1521.26122315 这样的重复尾号。
final RegExp _dateVersionPattern = RegExp(r'^\d{2}\.\d{4}\.\d{4}$');

String formatAppVersion(String version, String buildNumber) {
  if (_dateVersionPattern.hasMatch(version) ||
      version.split('.').length >= 4) {
    return version;
  }
  final lastPart = version.split('.').last;
  final buildNum = int.tryParse(buildNumber);
  if (buildNum != null && int.tryParse(lastPart) == buildNum) {
    return version;
  }
  return buildNumber.isEmpty ? version : '$version.$buildNumber';
}

// 读取系统版本号
Future<String> getAppVersion() async {
  final info = await PackageInfo.fromPlatform();
  currentVersion = formatAppVersion(info.version, info.buildNumber);
  return currentVersion;
}

String _formatBytes(int bytes) {
  if (bytes < 1024) return '$bytes B';
  if (bytes < 1024 * 1024) {
    return '${(bytes / 1024).toStringAsFixed(1)} KB';
  }
  return '${(bytes / 1024 / 1024).toStringAsFixed(1)} MB';
}

class AboutPage extends StatefulWidget {
  const AboutPage({super.key});

  @override
  State<AboutPage> createState() => _AboutPageState();
}

class _AboutPageState extends State<AboutPage> {
  String _version = currentVersion;
  bool _loadingVersion = true;
  bool _checking = false;

  // 点击次数（连点 logo 7 次进入隐藏管理页）
  int _clickTimes = 1;

  @override
  void initState() {
    super.initState();
    _loadVersion();
  }

  Future<void> _loadVersion() async {
    try {
      final v = await getAppVersion();
      if (!mounted) return;
      setState(() {
        _version = v;
        _loadingVersion = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _loadingVersion = false;
      });
    }
  }

  Future<void> _checkUpdate() async {
    if (_checking) return;
    setState(() => _checking = true);
    try {
      if (_version.isEmpty) {
        await _loadVersion();
      }
      final latest = await UpdateService.fetchLatestRelease();
      if (!mounted) return;
      final installed = _version.isEmpty ? currentVersion : _version;
      if (UpdateService.isNewer(latest.version, installed)) {
        _showUpdateDialog(installed, latest);
      } else {
        _showLatestDialog(installed, latest);
      }
    } catch (e) {
      if (!mounted) return;
      _showErrorDialog(UpdateService.describeError(e));
    } finally {
      if (mounted) setState(() => _checking = false);
    }
  }

  void _showLatestDialog(String installed, LatestRelease latest) {
    Get.defaultDialog(
      title: '已是最新版本',
      titleStyle: const TextStyle(fontSize: 16),
      titlePadding: const EdgeInsets.only(top: 20),
      contentPadding: const EdgeInsets.all(24),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text('已安装版本: $installed'),
          const SizedBox(height: 6),
          Text('最新版本: ${latest.version}'),
        ],
      ),
      confirm: MyButton(
        text: '确定',
        color: Colors.lightGreen.shade300,
        onPressed: () => Get.back(),
      ),
    );
  }

  void _showUpdateDialog(String installed, LatestRelease latest) {
    Get.defaultDialog(
      title: '发现新版本',
      titleStyle: const TextStyle(fontSize: 16),
      titlePadding: const EdgeInsets.only(top: 20),
      contentPadding: const EdgeInsets.fromLTRB(20, 12, 20, 4),
      content: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 260),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text('已安装版本: $installed'),
            const SizedBox(height: 6),
            Text('最新版本: ${latest.version}'),
            if (latest.notes.isNotEmpty) ...[
              const SizedBox(height: 12),
              ConstrainedBox(
                constraints: const BoxConstraints(maxHeight: 150),
                child: SingleChildScrollView(
                  child: Text(
                    latest.notes,
                    style: TextStyle(
                      fontSize: 12,
                      height: 1.5,
                      color: Theme.of(context).colorScheme.inversePrimary,
                    ),
                  ),
                ),
              ),
            ],
            const SizedBox(height: 16),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                MyButton(
                  text: '稍后再说',
                  color: Colors.grey.shade300,
                  onPressed: () => Get.back(),
                ),
                const SizedBox(width: 12),
                MyButton(
                  text: '立即更新',
                  color: Colors.lightGreen,
                  onPressed: () {
                    Get.back();
                    Future.delayed(const Duration(milliseconds: 200), () {
                      if (mounted) _showDownloadDialog(latest);
                    });
                  },
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  void _showErrorDialog(String message) {
    Get.defaultDialog(
      title: '检查更新失败',
      titleStyle: const TextStyle(fontSize: 16),
      titlePadding: const EdgeInsets.only(top: 20),
      contentPadding: const EdgeInsets.fromLTRB(20, 12, 20, 4),
      content: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 260),
        child: Text(message, textAlign: TextAlign.center),
      ),
      confirm: MyButton(
        text: '确定',
        color: Colors.lightGreen.shade300,
        onPressed: () => Get.back(),
      ),
    );
  }

  void _showDownloadDialog(LatestRelease latest) {
    Get.dialog(
      _UpdateDownloadDialog(info: latest),
      barrierDismissible: false,
    );
  }

  @override
  Widget build(BuildContext context) {
    TextStyle greyText = TextStyle(
      color: Theme.of(context).colorScheme.inversePrimary,
      fontSize: 12,
    );
    TextStyle underlineText = TextStyle(
        color: Theme.of(context).colorScheme.inversePrimary,
        fontSize: 12,
        decoration: TextDecoration.underline);

    return Scaffold(
        appBar: const MyAppBar(title: "关于"),
        body: Center(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(15, 50, 15, 40),
            child: Column(
              children: [
                Expanded(
                  child: Column(
                    children: [
                      const SizedBox(
                        height: 95,
                      ),
                      // 点击7次跳转到管理界面
                      GestureDetector(
                        onTap: () => _clickTimes == 7
                            ? Get.toNamed('/manage')
                            : _clickTimes++,
                        child: Image.asset(
                          "assets/images/logo.png",
                          width: 70,
                        ),
                      ),
                      const SizedBox(
                        height: 15,
                      ),
                      const Text("再菜也要用心卷",
                          style: TextStyle(fontFamily: '字语相思体', fontSize: 28)),
                      const SizedBox(height: 15),
                      if (_loadingVersion)
                        const SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      else
                        Text(
                          _version.isEmpty ? "开笔记" : "开笔记 $_version",
                          style: TextStyle(
                            color: Theme.of(context).colorScheme.inversePrimary,
                          ),
                        ),
                      const SizedBox(
                        height: 25,
                      ),
                      MyButton(
                          text: _checking ? "检查中..." : "检查更新",
                          color: Colors.lightGreen,
                          onPressed: _checkUpdate),
                    ],
                  ),
                ),
                _bottomCopyright(greyText, underlineText)
              ],
            ),
          ),
        ));
  }

  Column _bottomCopyright(TextStyle greyText, TextStyle underlineText) {
    return Column(
      children: [
        Text(
          "小西软件 版权所有",
          style: greyText,
        ),
        const SizedBox(
          height: 5,
        ),
        Text(
          "Copyright ©️ 2024 SmallWest Software. All rights reserved.",
          style: greyText,
        ),
        const SizedBox(
          height: 5,
        ),
        Text(
          "ICP备案号：鄂B2-20240059-1745A",
          style: greyText,
        ),
        const SizedBox(
          height: 5,
        ),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(
              "用户协议",
              style: underlineText,
            ),
            Text(
              " · ",
              style: greyText,
            ),
            Text(
              "隐私政策",
              style: underlineText,
            ),
          ],
        ),
      ],
    );
  }
}

enum _UpdatePhase {
  downloading,
  needPermission,
  launching,
  launched,
  failed,
}

/// 下载并调起安装的弹窗。
class _UpdateDownloadDialog extends StatefulWidget {
  const _UpdateDownloadDialog({required this.info});

  final LatestRelease info;

  @override
  State<_UpdateDownloadDialog> createState() => _UpdateDownloadDialogState();
}

class _UpdateDownloadDialogState extends State<_UpdateDownloadDialog>
    with WidgetsBindingObserver {
  _UpdatePhase _phase = _UpdatePhase.downloading;
  int _received = 0;
  int _total = 0;
  String? _error;
  String? _apkPath;
  bool _canceled = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _startDownload();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed &&
        _phase == _UpdatePhase.needPermission &&
        _apkPath != null) {
      _launchInstall();
    }
  }

  Future<void> _startDownload() async {
    if (!Platform.isAndroid) {
      setState(() {
        _phase = _UpdatePhase.failed;
        _error =
            '当前平台暂不支持应用内安装，请前往 GitHub Releases 下载：\n${UpdateService.releasesPageUrl}';
      });
      return;
    }
    setState(() {
      _phase = _UpdatePhase.downloading;
      _received = 0;
      _total = widget.info.assetSize;
      _error = null;
      _canceled = false;
    });
    try {
      final dir = await getTemporaryDirectory();
      final safeVersion =
          widget.info.version.replaceAll(RegExp(r'[^0-9A-Za-z._-]'), '_');
      final target = File('${dir.path}/Cabbbage-$safeVersion.apk');
      await UpdateService.downloadApk(
        widget.info.downloadUrl,
        target,
        onProgress: (received, total) {
          if (!mounted) return;
          setState(() {
            _received = received;
            if (total > 0) _total = total;
          });
        },
        isCanceled: () => _canceled,
      );
      if (!mounted) return;
      _apkPath = target.path;
      await _launchInstall(requestPermission: true);
    } on UpdateCanceledException {
      // 用户取消，弹窗已关闭
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _phase = _UpdatePhase.failed;
        _error = UpdateService.describeError(e);
      });
    }
  }

  Future<void> _launchInstall({bool requestPermission = false}) async {
    final path = _apkPath;
    if (path == null) return;
    try {
      final allowed = await UpdateService.canInstallPackages();
      if (!allowed) {
        if (!mounted) return;
        setState(() => _phase = _UpdatePhase.needPermission);
        if (requestPermission) {
          await UpdateService.openInstallPermissionSettings();
        }
        return;
      }
      if (!mounted) return;
      setState(() {
        _phase = _UpdatePhase.launching;
        _error = null;
      });
      await UpdateService.installApk(path);
      if (!mounted) return;
      setState(() => _phase = _UpdatePhase.launched);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _phase = _UpdatePhase.failed;
        _error = '调起安装失败：${UpdateService.describeError(e)}';
      });
    }
  }

  Future<void> _openPermissionSettings() async {
    try {
      await UpdateService.openInstallPermissionSettings();
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _phase = _UpdatePhase.failed;
        _error = '无法打开授权设置：${UpdateService.describeError(e)}';
      });
    }
  }

  String get _title {
    switch (_phase) {
      case _UpdatePhase.downloading:
        return '正在下载新版本';
      case _UpdatePhase.needPermission:
        return '需要安装权限';
      case _UpdatePhase.launching:
        return '正在调起安装';
      case _UpdatePhase.launched:
        return '安装包已就绪';
      case _UpdatePhase.failed:
        return '更新失败';
    }
  }

  Widget _buildContent() {
    switch (_phase) {
      case _UpdatePhase.downloading:
        final hasTotal = _total > 0;
        final ratio = hasTotal
            ? (_received / _total).clamp(0.0, 1.0).toDouble()
            : null;
        return Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text('版本 ${widget.info.version}'),
            const SizedBox(height: 16),
            ClipRRect(
              borderRadius: BorderRadius.circular(6),
              child: LinearProgressIndicator(value: ratio, minHeight: 8),
            ),
            const SizedBox(height: 10),
            Text(
              hasTotal
                  ? '${_formatBytes(_received)} / ${_formatBytes(_total)} · ${(ratio! * 100).toStringAsFixed(0)}%'
                  : '已下载 ${_formatBytes(_received)}',
              style: TextStyle(
                fontSize: 12,
                color: Theme.of(context).colorScheme.inversePrimary,
              ),
            ),
          ],
        );
      case _UpdatePhase.needPermission:
        return Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.security_rounded, size: 36, color: Colors.orange),
            const SizedBox(height: 10),
            const Text(
              '请允许「开笔记」安装未知应用，授权后返回本页面会自动继续安装。',
              textAlign: TextAlign.center,
            ),
          ],
        );
      case _UpdatePhase.launching:
        return const Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            SizedBox(
              width: 28,
              height: 28,
              child: CircularProgressIndicator.adaptive(strokeWidth: 2),
            ),
            SizedBox(height: 12),
            Text('正在打开系统安装界面...', textAlign: TextAlign.center),
          ],
        );
      case _UpdatePhase.launched:
        return Column(
          mainAxisSize: MainAxisSize.min,
          children: const [
            Icon(Icons.check_circle_rounded, size: 36, color: Colors.green),
            SizedBox(height: 10),
            Text('安装包已下载完成\n请在系统安装界面完成安装', textAlign: TextAlign.center),
          ],
        );
      case _UpdatePhase.failed:
        return Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.error_outline_rounded,
                size: 36, color: Colors.redAccent),
            const SizedBox(height: 10),
            Text(
              _error ?? '未知错误',
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 13),
            ),
          ],
        );
    }
  }

  List<Widget> _buildActions() {
    switch (_phase) {
      case _UpdatePhase.downloading:
        return [
          MyButton(
            text: '取消下载',
            color: Colors.grey.shade300,
            onPressed: () {
              _canceled = true;
              Get.back();
            },
          ),
        ];
      case _UpdatePhase.needPermission:
        return [
          MyButton(
            text: '去设置',
            color: Colors.lightGreen,
            onPressed: _openPermissionSettings,
          ),
          MyButton(
            text: '继续安装',
            color: Colors.grey.shade300,
            onPressed: () => _launchInstall(),
          ),
        ];
      case _UpdatePhase.launching:
        return [
          MyButton(
            text: '请稍候',
            color: Colors.grey.shade300,
            onPressed: () {},
          ),
        ];
      case _UpdatePhase.launched:
        return [
          MyButton(
            text: '重新安装',
            color: Colors.grey.shade300,
            onPressed: () => _launchInstall(requestPermission: true),
          ),
          MyButton(
            text: '关闭',
            color: Colors.lightGreen.shade300,
            onPressed: () => Get.back(),
          ),
        ];
      case _UpdatePhase.failed:
        return [
          MyButton(
            text: '关闭',
            color: Colors.grey.shade300,
            onPressed: () => Get.back(),
          ),
          MyButton(
            text: '重试',
            color: Colors.lightGreen,
            onPressed: _apkPath != null
                ? () => _launchInstall(requestPermission: true)
                : _startDownload,
          ),
        ];
    }
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      onPopInvokedWithResult: (didPop, result) {
        if (didPop) _canceled = true;
      },
      child: AlertDialog(
        title: Text(_title, style: const TextStyle(fontSize: 16)),
        titlePadding: const EdgeInsets.fromLTRB(24, 20, 24, 0),
        contentPadding: const EdgeInsets.fromLTRB(24, 12, 24, 4),
        content: SizedBox(
          width: 260,
          child: _buildContent(),
        ),
        actionsPadding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
        actions: _buildActions(),
      ),
    );
  }
}
