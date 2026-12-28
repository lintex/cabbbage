import 'package:cabbbage/components/my_app_bar.dart';
import 'package:cabbbage/components/my_button.dart';
import 'package:cabbbage/components/my_input_field.dart';
import 'package:cabbbage/components/my_section_card.dart';
import 'package:cabbbage/services/cloud/cloud_api.dart';
import 'package:cabbbage/services/cloud/cloud_auth_service.dart';
import 'package:cabbbage/services/cloud/cloud_config.dart';
import 'package:cabbbage/services/cloud/cloud_models.dart';
import 'package:cabbbage/services/cloud/cloud_sync_service.dart';
import 'package:cabbbage/tools/tools.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:get_storage/get_storage.dart';
import 'package:cabbbage/theme/app_colors.dart';
import 'package:cabbbage/theme/glass.dart';

/// 云端同步页：登录 / 注册 / 登出、同步状态展示、手动同步与自动同步开关。
class CloudSyncPage extends StatefulWidget {
  const CloudSyncPage({super.key});

  @override
  State<CloudSyncPage> createState() => _CloudSyncPageState();
}

class _CloudSyncPageState extends State<CloudSyncPage> {
  final CloudAuthService _auth = Get.find<CloudAuthService>();
  final CloudSyncService _sync = Get.find<CloudSyncService>();
  final TextEditingController _emailCtrl = TextEditingController();
  final TextEditingController _passwordCtrl = TextEditingController();

  bool _registerMode = false;
  bool _busy = false;
  String _formError = '';
  String _hint = '';

  @override
  void initState() {
    super.initState();
    if (_auth.loggedIn.value) {
      _sync.refreshPendingCount();
    }
  }

  @override
  void dispose() {
    _emailCtrl.dispose();
    _passwordCtrl.dispose();
    super.dispose();
  }

  // ---------------- 登录 / 注册 ----------------

  Future<void> _submit() async {
    if (_busy) return;
    final email = _emailCtrl.text.trim();
    final password = _passwordCtrl.text;
    if (email.isEmpty || !email.contains('@')) {
      setState(() => _formError = '请输入正确的邮箱');
      return;
    }
    if (_registerMode && password.length < 8) {
      setState(() => _formError = '注册密码至少 8 位');
      return;
    }
    if (password.isEmpty) {
      setState(() => _formError = '请输入密码');
      return;
    }
    setState(() {
      _busy = true;
      _formError = '';
      _hint = '';
    });
    try {
      if (_registerMode) {
        await _auth.register(email, password);
      } else {
        await _auth.login(email, password);
      }
      final uid = _auth.user.value?.id ?? '';
      final owner = (GetStorage().read('cloud_owner_uid') ?? '').toString();
      if (owner.isNotEmpty && owner != uid) {
        // 本机数据属于另一个账号：必须确认清空后才能切换，避免数据串号
        final confirmed = await _confirmSwitchAccount();
        if (!confirmed) {
          await _auth.logout(notifyServer: false);
          if (mounted) setState(() => _hint = '已取消切换账号，本地数据保持不变');
          return;
        }
        await _sync.switchAccountAndSync();
      } else {
        await _sync.onLoggedIn();
      }
      if (!mounted) return;
      _passwordCtrl.clear();
      setState(() => _hint = '');
    } on CloudApiException catch (e) {
      if (mounted) setState(() => _formError = e.message);
    } catch (e) {
      if (mounted) setState(() => _formError = '操作失败：$e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<bool> _confirmSwitchAccount() async {
    final result = await showDialog<bool>(
      context: context,
      builder: (ctx) => GlassAlertDialog(
        title: const Text('切换账号'),
        content: const Text('本机数据已绑定另一个账号。切换账号会清空本机数据，并以新账号的云端数据为准，是否继续？'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('取消'),
          ),
          TextButton(
            style: TextButton.styleFrom(foregroundColor: appDanger(ctx)),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('清空并切换'),
          ),
        ],
      ),
    );
    return result == true;
  }

  Future<void> _logout() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => GlassAlertDialog(
        title: const Text('退出登录'),
        content: const Text('退出后本机数据会保留，重新登录同一账号可继续同步。'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('取消'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('退出'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    await _auth.logout();
    _sync.onLoggedOut();
    if (mounted) setState(() => _hint = '已退出登录');
  }

  Future<void> _deleteAccount() async {
    if (_sync.syncing.value) return;
    final pwdCtrl = TextEditingController();
    final password = await showDialog<String>(
      context: context,
      builder: (ctx) => GlassAlertDialog(
        title: const Text('注销账号'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              '注销后将永久删除云端全部同步数据（笔记、赛事、健康记录、图片等）与账号本身，且同时清空本机数据，无法恢复。',
            ),
            const SizedBox(height: 12),
            MyInputField(
              controller: pwdCtrl,
              label: '登录密码',
              hint: '输入密码以确认注销',
              obscureText: true,
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('取消'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, pwdCtrl.text),
            child: Text('永久注销', style: TextStyle(color: appDanger(ctx))),
          ),
        ],
      ),
    );
    pwdCtrl.dispose();
    if (password == null) return;
    if (password.isEmpty) {
      if (mounted) setState(() => _hint = '未输入密码，已取消注销');
      return;
    }
    setState(() => _busy = true);
    try {
      await _auth.api.deleteAccount(password);
      await _auth.logout(notifyServer: false);
      await _sync.wipeAfterAccountDeleted();
      if (!mounted) return;
      _passwordCtrl.clear();
      setState(() => _hint = '账号已注销，云端与本机数据已清空');
    } on CloudApiException catch (e) {
      if (mounted) setState(() => _hint = '注销失败：${e.message}');
    } catch (e) {
      if (mounted) setState(() => _hint = '注销失败：$e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _cleanupOrphans() async {
    if (_sync.syncing.value) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => GlassAlertDialog(
        title: const Text('清理云端孤儿图片'),
        content: const Text(
          '将先同步一次，再删除云端 R2 中未被任何图片笔记引用、且上传超过 24 小时的图片文件。\n\n本机图片不会受影响，正在使用的图片也不会被删除。是否继续？',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('取消'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('开始清理'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    final res = await _sync.cleanupOrphanImages();
    if (!mounted) return;
    if (res == null) {
      final err = _sync.lastError.value;
      if (err.isNotEmpty) {
        Get.snackbar('清理未完成', err,
            duration: const Duration(seconds: 3),
            snackPosition: SnackPosition.BOTTOM);
      }
      return;
    }
    final msg = res.deleted > 0
        ? '已删除 ${res.deleted} 个云端孤儿图片'
        : '没有需要清理的云端孤儿图片';
    Get.snackbar('清理完成', msg,
        duration: const Duration(seconds: 2),
        snackPosition: SnackPosition.BOTTOM);
  }

  Future<void> _syncNow() async {
    final outcome = await _sync.syncNow();
    if (!mounted) return;
    if (outcome == SyncOutcome.success) {
      Get.snackbar('同步完成', '云端与本地已一致',
          duration: const Duration(seconds: 1),
          snackPosition: SnackPosition.BOTTOM);
    } else if (outcome == SyncOutcome.unauthorized) {
      Get.snackbar('登录已过期', '请重新登录后再同步',
          duration: const Duration(seconds: 2),
          snackPosition: SnackPosition.BOTTOM);
    } else if (outcome == SyncOutcome.notConfigured) {
      Get.snackbar('尚未配置', '请先修改 cloud_config.dart 中的 baseUrl',
          duration: const Duration(seconds: 2),
          snackPosition: SnackPosition.BOTTOM);
    }
  }

  String _fmtTime(int ms) {
    if (ms <= 0) return '尚未同步';
    final d = DateTime.fromMillisecondsSinceEpoch(ms);
    return '${Tools.fmtYMD(d)} ${Tools.fmtTime(d)}';
  }

  // ---------------- 界面 ----------------

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: const MyAppBar(title: '云端同步'),
      body: Obx(() {
        final loggedIn = _auth.loggedIn.value;
        return ListView(
          padding: const EdgeInsets.only(top: 8, bottom: 40),
          children: [
            if (!CloudConfig.isConfigured) _buildConfigWarning(context, scheme),
            if (loggedIn)
              ..._buildLoggedIn(context, scheme)
            else
              ..._buildLoginForm(context, scheme),
            _buildNotes(scheme),
          ],
        );
      }),
    );
  }

  Widget _buildConfigWarning(BuildContext context, ColorScheme scheme) {
    return MySectionCard(
      child: Text(
        '尚未配置云同步服务地址：请先把 lib/services/cloud/cloud_config.dart 中的 baseUrl 改成你部署好的 Worker 地址（见 docs/cloud-sync.md）。',
        style: TextStyle(fontSize: 13, height: 1.5, color: scheme.inversePrimary),
      ),
    );
  }

  List<Widget> _buildLoginForm(BuildContext context, ColorScheme scheme) {
    return [
      MySectionCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              _registerMode ? '注册账号' : '登录账号',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.bold,
                color: scheme.inversePrimary,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              '数据会保存到你的 Cloudflare D1 数据库，按账号严格隔离，多设备登录同一账号即可同步。',
              style: TextStyle(fontSize: 12, height: 1.4, color: scheme.tertiary),
            ),
            const SizedBox(height: 12),
            MyInputField(
              controller: _emailCtrl,
              label: '邮箱',
              hint: 'you@example.com',
              keyboardType: TextInputType.emailAddress,
            ),
            const SizedBox(height: 10),
            MyInputField(
              controller: _passwordCtrl,
              label: '密码',
              hint: _registerMode ? '至少 8 位' : '输入登录密码',
              obscureText: true,
            ),
            if (_formError.isNotEmpty) ...[
              const SizedBox(height: 8),
              Text(
                _formError,
                style: TextStyle(fontSize: 13, color: appDanger(context)),
              ),
            ],
            if (_hint.isNotEmpty) ...[
              const SizedBox(height: 8),
              Text(
                _hint,
                style: TextStyle(fontSize: 13, color: scheme.tertiary),
              ),
            ],
            const SizedBox(height: 14),
            Row(
              children: [
                Expanded(
                  child: MyButton(
                    text: _busy ? '请稍候…' : (_registerMode ? '注册并登录' : '登录'),
                    onPressed: () {
                      if (!_busy) _submit();
                    },
                    color: kAccentGreen.fill(context),
                    textColor: kAccentGreen.on(context),
                  ),
                ),
                const SizedBox(width: 8),
                TextButton(
                  onPressed: _busy
                      ? null
                      : () => setState(() {
                            _registerMode = !_registerMode;
                            _formError = '';
                            _hint = '';
                          }),
                  child: Text(_registerMode ? '已有账号？去登录' : '没有账号？去注册'),
                ),
              ],
            ),
          ],
        ),
      ),
    ];
  }

  List<Widget> _buildLoggedIn(BuildContext context, ColorScheme scheme) {
    final user = _auth.user.value;
    final syncing = _sync.syncing.value;
    return [
      MySectionCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(Icons.cloud_done_rounded, color: scheme.inversePrimary),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    user?.email ?? '',
                    style: TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.bold,
                      color: scheme.inversePrimary,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              '账号 ID：${user?.id ?? ''}',
              style: TextStyle(fontSize: 12, color: scheme.tertiary),
            ),
            const SizedBox(height: 12),
            _infoRow(scheme, '同步状态', syncing ? '正在同步…' : '空闲'),
            _infoRow(scheme, '待同步变更', '${_sync.pendingChanges.value} 条'),
            _infoRow(scheme, '上次同步', _fmtTime(_sync.lastSyncAt.value)),
            if (_sync.lastError.value.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Text(
                  '提示：${_sync.lastError.value}',
                  style: TextStyle(fontSize: 13, color: appDanger(context)),
                ),
              ),
            if (_sync.notice.value.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Text(
                  '附件提示：${_sync.notice.value}',
                  style: TextStyle(fontSize: 13, color: scheme.tertiary),
                ),
              ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: MyButton(
                    text: syncing ? '同步中…' : '立即同步',
                    onPressed: () {
                      if (!_sync.syncing.value) _syncNow();
                    },
                    color: kAccentGreen.fill(context),
                    textColor: kAccentGreen.on(context),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: MyButton(
                    text: '退出登录',
                    onPressed: _logout,
                    color: scheme.surface,
                    textColor: scheme.inversePrimary,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 4),
            Row(
              children: [
                Expanded(
                  child: Text(
                    '自动同步（约 45 秒一次，回到前台时也会同步）',
                    style: TextStyle(fontSize: 13, color: scheme.tertiary),
                  ),
                ),
                Switch(
                  value: _sync.autoSync.value,
                  activeColor: kAccentGreen.base,
                  onChanged: (v) => _sync.setAutoSync(v),
                ),
              ],
            ),
            const SizedBox(height: 2),
            Row(
              children: [
                TextButton.icon(
                  onPressed: syncing ? null : _cleanupOrphans,
                  icon: const Icon(Icons.cleaning_services_rounded, size: 18),
                  label: const Text('清理云端孤儿图片'),
                ),
                const Spacer(),
                TextButton.icon(
                  onPressed: syncing || _busy ? null : _deleteAccount,
                  style: TextButton.styleFrom(foregroundColor: appDanger(context)),
                  icon: const Icon(Icons.person_off_outlined, size: 18),
                  label: const Text('注销账号'),
                ),
              ],
            ),
          ],
        ),
      ),
    ];
  }

  Widget _infoRow(ColorScheme scheme, String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label, style: TextStyle(fontSize: 14, color: scheme.tertiary)),
          Text(value, style: TextStyle(fontSize: 14, color: scheme.inversePrimary)),
        ],
      ),
    );
  }

  Widget _buildNotes(ColorScheme scheme) {
    return MySectionCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '同步说明',
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.bold,
              color: scheme.inversePrimary,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            '· 同步内容：笔记 / 待办 / 日记 / 图片记录、马拉松赛事及扩展状态、体重 / 锻炼 / 饮食记录、语录、参赛清单、课程表、昵称与字体等设置。\n'
            '· 无网络时照常读写本地，网络恢复或回到 App 时自动同步；同一记录冲突时以修改时间较新的一次为准。\n'
            '· 图片记录连原图一起同步：图片文件上传到 Cloudflare R2（单张 ≤ 10MB），其它设备同步后自动下载到本机；服务端未开通 R2 时降级为只同步文字。\n'
            '· 删除图片记录时会尝试一并删除云端的图片文件。UUID、版本号等设备信息不同步。\n'
            '· 如云端仍有残留的孤儿图片，可用下方「清理云端孤儿图片」手动清理（只删除未被任何图片笔记引用且上传超过 24 小时的文件）。\n'
            '· 不同账号的数据在服务端按 user_id 完全隔离，所有接口都会校验登录身份。',
            style: TextStyle(fontSize: 13, height: 1.5, color: scheme.tertiary),
          ),
        ],
      ),
    );
  }
}
