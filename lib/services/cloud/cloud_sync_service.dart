import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:cabbbage/services/cloud/cloud_adapters.dart';
import 'package:cabbbage/services/cloud/cloud_api.dart';
import 'package:cabbbage/services/cloud/cloud_auth_service.dart';
import 'package:cabbbage/services/cloud/cloud_config.dart';
import 'package:cabbbage/services/cloud/cloud_models.dart';
import 'package:flutter/widgets.dart';
import 'package:get/get.dart';
import 'package:get_storage/get_storage.dart';
import 'package:path_provider/path_provider.dart';

/// 云同步引擎：本地优先 + 快照差分 + 增量同步 + 离线重试。
///
/// 工作方式：
///   1. 本地读写永远只走原来的 Isar / GetStorage，不依赖网络；
///   2. 每个账号在本地保存一份「影子状态」（上次与云端一致时的数据）与增量游标 cursor；
///   3. 同步时对比「本地当前数据」与「影子状态」得到增删改列表，分批调用 `/api/sync` 推送，
///      同时拉取服务端 `seq > cursor` 的变更并写回本地；
///   4. 冲突由服务端按 updatedAt 做 Last-Write-Wins 裁决，被拒绝的记录以服务端版本为准；
///   5. 网络异常 / 服务端错误时保留影子状态不变，按退避时间自动重试，网络恢复后继续同步。
class CloudSyncService extends GetxController with WidgetsBindingObserver {
  final GetStorage _box = GetStorage();

  static const String _kOwnerUid = 'cloud_owner_uid';
  static const String _kAutoSync = 'cloud_auto_sync';
  static const String _kEditsPrefix = 'cloud_edits_';
  static const String _kBindingPendingPrefix = 'cloud_binding_pending_';
  static const String _kAdoptBaselinePrefix = 'cloud_adopt_baseline_';
  static const String _deletedState = 'x:';

  /// 与 Worker 端 validateChange 校验规则保持一致
  static final RegExp _collectionRe = RegExp(r'^[a-z][a-z0-9_]{0,39}$');
  static final RegExp _recordIdRe = RegExp(r'^[A-Za-z0-9_.:-]{1,128}$');

  /// 是否正在同步
  final RxBool syncing = false.obs;

  /// 本地待同步的变更条数（粗略值，每次同步 / 刷新时更新）
  final RxInt pendingChanges = 0.obs;

  /// 上次同步成功时间（毫秒时间戳，0 表示尚未同步）
  final RxInt lastSyncAt = 0.obs;

  /// 最近一次错误信息（空串表示正常）
  final RxString lastError = ''.obs;

  /// 非致命提示（例如服务端未绑定 R2、单张图片过大未上传；文字数据仍会正常同步）
  final RxString notice = ''.obs;

  /// 是否开启自动同步（周期同步 + 回到前台同步 + 失败重试）
  final RxBool autoSync = true.obs;

  Timer? _periodicTimer;
  Timer? _debounceTimer;
  Timer? _retryTimer;
  Timer? _stampTimer;
  int _retryIndex = 0;
  bool _running = false;
  bool _adoptBaselineAfterSync = false;
  bool _bindingNewOwner = false;
  bool _stampRunning = false;
  bool _stampAgain = false;
  bool _stampAfterSync = false;
  int _skippedOversized = 0;

  // 内存中的当前账号同步状态
  String? _activeUid;
  int _cursor = 0;
  final Map<String, Map<String, String>> _shadow = <String, Map<String, String>>{};

  /// 本机待同步记录的改动时间：'collection|rid' -> {'s': 本地状态, 't': 毫秒时间戳}
  /// 用于 LWW 冲突裁决时使用记录真实的修改时间，而不是「本次同步发生的时间」
  final Map<String, Map<String, dynamic>> _localEdits =
      <String, Map<String, dynamic>>{};

  static String _editsKey(String uid) => '$_kEditsPrefix$uid';

  static String _bindingPendingKey(String uid) => '$_kBindingPendingPrefix$uid';

  static String _adoptBaselineKey(String uid) => '$_kAdoptBaselinePrefix$uid';

  CloudAuthService get _auth => Get.find<CloudAuthService>();

  @override
  void onInit() {
    super.onInit();
    autoSync.value = _box.read(_kAutoSync) != false;
    try {
      WidgetsBinding.instance.addObserver(this);
    } catch (_) {
      // 单元测试等没有 WidgetsBinding 的场景忽略
    }
    _periodicTimer = Timer.periodic(CloudConfig.autoSyncInterval, (_) {
      if (!autoSync.value || !_auth.loggedIn.value || _running) return;
      syncNow(silent: true);
    });
    // 启动后稍等片刻同步一次（等首帧渲染、Isar 与本地数据加载完成）
    Future<void>.delayed(const Duration(seconds: 3), () {
      if (autoSync.value && _auth.loggedIn.value) syncNow(silent: true);
    });
  }

  @override
  void onClose() {
    _periodicTimer?.cancel();
    _debounceTimer?.cancel();
    _retryTimer?.cancel();
    _stampTimer?.cancel();
    try {
      WidgetsBinding.instance.removeObserver(this);
    } catch (_) {}
    super.onClose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // 从后台回到前台时补一次同步（也覆盖「断网期间改动，恢复网络后自动同步」）
    if (state == AppLifecycleState.resumed &&
        autoSync.value &&
        _auth.loggedIn.value) {
      syncNow(silent: true);
    }
  }

  /// 设置页 / 同步页开关自动同步
  Future<void> setAutoSync(bool value) async {
    autoSync.value = value;
    await _box.write(_kAutoSync, value);
    if (value && _auth.loggedIn.value) {
      await syncNow();
    }
  }

  /// 本地数据发生改动时调用（防抖 2 秒后自动同步）；
  /// 同时记录每条待同步记录的真实修改时间，供服务端 LWW 冲突裁决使用。
  void notifyLocalChanged() {
    if (!_auth.loggedIn.value) return;
    // 连续输入（自动保存每 300ms 一次）时只打一次时间戳，避免每次都全库扫描
    _stampTimer?.cancel();
    _stampTimer = Timer(const Duration(milliseconds: 500), () {
      unawaited(_stampLocalChanges());
    });
    _debounceTimer?.cancel();
    _debounceTimer = Timer(const Duration(seconds: 2), () {
      if (_auth.loggedIn.value && autoSync.value) syncNow(silent: true);
    });
  }

  /// 对比本地数据与影子状态，给每条待同步的新增 / 修改 / 删除记录打上修改时间。
  /// 同一记录内容未变化时保留第一次记录的修改时间，避免每次同步都被刷新成「现在」。
  /// [fromSync] 为 true 时表示在同步流程内部主动补戳（此时 [_running] 为 true 也要执行）。
  Future<void> _stampLocalChanges({bool fromSync = false}) async {
    if (!_auth.loggedIn.value) return;
    final uid = _auth.user.value?.id;
    if (uid == null || !CloudConfig.isConfigured) return;
    if (_running && !fromSync) {
      _stampAfterSync = true;
      return;
    }
    if (_stampRunning) {
      _stampAgain = true;
      return;
    }
    _stampRunning = true;
    try {
      do {
        _stampAgain = false;
        await _loadState(uid);
        final local = await CloudAdapters.collectAll();
        final now = DateTime.now().millisecondsSinceEpoch;
        final prevMap = Map<String, Map<String, dynamic>>.from(_localEdits);
        final next = <String, Map<String, dynamic>>{};
        for (final collection in CloudConfig.collections) {
          final shadowCol = _shadow[collection] ?? const <String, String>{};
          final localCol =
              local[collection] ?? const <String, Map<String, dynamic>>{};
          localCol.forEach((rid, data) {
            final state = _aliveState(data);
            if (shadowCol[rid] == state) return;
            final key = '$collection|$rid';
            final prev = _localEdits[key];
            if (prev != null && prev['s'] == state) {
              next[key] = prev;
            } else {
              next[key] = <String, dynamic>{'s': state, 't': now};
            }
          });
          shadowCol.forEach((rid, shState) {
            if (shState == _deletedState) return;
            if (localCol.containsKey(rid)) return;
            final key = '$collection|$rid';
            final prev = _localEdits[key];
            if (prev != null && prev['s'] == _deletedState) {
              next[key] = prev;
            } else {
              next[key] = <String, dynamic>{'s': _deletedState, 't': now};
            }
          });
        }
        final changed = !_sameEdits(prevMap, next);
        _localEdits
          ..clear()
          ..addAll(next);
        if (changed) await _saveState(uid);
      } while (_stampAgain);
    } catch (_) {
      // 记录修改时间失败不影响正常同步，后续用记录内时间 / 当前时间兜底
    } finally {
      _stampRunning = false;
    }
  }

  static bool _sameEdits(
    Map<String, Map<String, dynamic>> a,
    Map<String, Map<String, dynamic>> b,
  ) {
    if (a.length != b.length) return false;
    for (final entry in a.entries) {
      final other = b[entry.key];
      if (other == null) return false;
      if (other['s'] != entry.value['s'] || other['t'] != entry.value['t']) {
        return false;
      }
    }
    return true;
  }

  /// 清理已经与影子状态一致的编辑时间记录
  void _pruneLocalEdits() {
    if (_localEdits.isEmpty) return;
    _localEdits.removeWhere((key, entry) {
      final sep = key.indexOf('|');
      if (sep <= 0) return true;
      final collection = key.substring(0, sep);
      final rid = key.substring(sep + 1);
      final state = entry['s'];
      final shadowState = _shadow[collection]?[rid];
      if (state == _deletedState) {
        return shadowState == _deletedState || shadowState == null;
      }
      return shadowState == state;
    });
  }

  /// 刷新「待同步条数」（打开同步页时调用）
  Future<void> refreshPendingCount() async {
    if (!_auth.loggedIn.value) {
      pendingChanges.value = 0;
      return;
    }
    final uid = _auth.user.value?.id;
    if (uid == null) return;
    await _loadState(uid);
    try {
      final diff = await _buildDiff();
      pendingChanges.value = diff.length;
    } catch (_) {
      // 统计失败不影响正常同步
    }
  }

  /// 账号注销成功后：清空本机数据、同步状态与账号归属，回到全新未登录状态。
  Future<void> wipeAfterAccountDeleted() async {
    await CloudAdapters.wipeLocalUserData();
    await CloudSyncStateStore.deleteAll();
    await purgeLegacyCloudStorageKeys();
    await _box.remove(_kOwnerUid);
    _activeUid = null;
    _cursor = 0;
    _shadow.clear();
    _localEdits.clear();
    lastSyncAt.value = 0;
    pendingChanges.value = 0;
    lastError.value = '';
    notice.value = '';
    _adoptBaselineAfterSync = false;
    _bindingNewOwner = false;
    _retryTimer?.cancel();
    _retryTimer = null;
    await CloudAdapters.refreshLocalViews();
  }

  /// 登录成功后调用：首次绑定该账号时上传本地数据；同一账号恢复同步；
  /// 若本机数据已绑定其他账号则拒绝自动同步，需调用 [switchAccountAndSync]。
  Future<void> onLoggedIn() async {
    final uid = _auth.user.value?.id;
    if (uid == null) return;
    final owner = (_box.read(_kOwnerUid) ?? '').toString();
    if (owner.isEmpty) {
      await _box.write(_kOwnerUid, uid);
      // 首次绑定：先探查云端是否已有数据（新设备 / 重装后登录已有账号的情况）
      // 持久化该标记，避免首次同步失败 / 中途退出后再次启动时丢失
      await _box.write(_bindingPendingKey(uid), true);
      _bindingNewOwner = true;
    } else if (owner != uid) {
      // 未确认切换账号：不推送，避免把上一个账号的本地数据上传到新账号
      lastError.value = '本机数据已绑定其他账号，请重新登录并确认切换账号';
      return;
    } else if (_box.read(_bindingPendingKey(uid)) == true) {
      // 上次首次绑定尚未完成同步
      _bindingNewOwner = true;
    }
    lastError.value = '';
    await syncNow();
  }

  /// 已确认切换到新账号：清空本机数据，以云端数据为准重新拉取。
  /// 清空后本轮只拉取不上传，并把拉取后的本地状态（含默认种子数据）记为同步基线。
  Future<void> switchAccountAndSync() async {
    final uid = _auth.user.value?.id;
    if (uid == null) return;
    await CloudAdapters.wipeLocalUserData();
    // 清掉所有账号的本机同步状态（影子快照里含旧账号的完整笔记内容）与遗留 key
    await CloudSyncStateStore.deleteAll();
    await purgeLegacyCloudStorageKeys();
    await _box.remove(_bindingPendingKey(uid));
    await _box.remove(_adoptBaselineKey(uid));
    await _box.write(_adoptBaselineKey(uid), true);
    await _box.write(_kOwnerUid, uid);
    _activeUid = null;
    _cursor = 0;
    _shadow.clear();
    _localEdits.clear();
    lastSyncAt.value = 0;
    pendingChanges.value = 0;
    lastError.value = '';
    notice.value = '';
    _adoptBaselineAfterSync = true;
    _bindingNewOwner = false;
    await syncNow();
  }

  /// 登出后调用：停止定时重试与状态展示（本地数据与同步基线保留）
  void onLoggedOut() {
    _retryTimer?.cancel();
    _retryTimer = null;
    _debounceTimer?.cancel();
    _stampTimer?.cancel();
    _retryIndex = 0;
    lastError.value = '';
    notice.value = '';
    pendingChanges.value = 0;
  }

  /// 立即同步（手动点击或内部触发）；[silent] 为 true 时不在未登录状态下写错误提示
  Future<SyncOutcome> syncNow({bool silent = false}) async {
    if (!_auth.loggedIn.value) {
      if (!silent) lastError.value = '请先登录';
      return SyncOutcome.notLoggedIn;
    }
    if (!CloudConfig.isConfigured) {
      lastError.value = '尚未配置云同步服务地址，请修改 cloud_config.dart 中的 baseUrl';
      return SyncOutcome.notConfigured;
    }
    if (_running) return SyncOutcome.busy;
    final user = _auth.user.value;
    if (user == null) return SyncOutcome.notLoggedIn;

    _running = true;
    syncing.value = true;
    try {
      notice.value = '';
      final warnings = <String>{};
      await _loadState(user.id);

      // 把尚未落盘的修改时间补戳完成，保证本轮推送使用真实修改时间
      _stampTimer?.cancel();
      await _stampLocalChanges(fromSync: true);

      // 首次绑定账号：若云端已有数据（新设备 / 重装后登录已有账号），先以云端为准拉取，
      // 再决定本地剩余数据的上传；避免把新设备上的默认种子数据重复上传。
      if (_bindingNewOwner) {
        await _pullRemoteFirstIfAccountHasData(user.id);
      }

      // 切换账号后的首次同步：以「清空后的本地状态」作为基线，只拉取不上传
      if (_adoptBaselineAfterSync) {
        await CloudAdapters.clearDocumentCollections();
        _rebuildShadowFromLocal(await CloudAdapters.collectAll());
      }

      final diff = await _buildDiff();
      pendingChanges.value = diff.length;
      if (_skippedOversized > 0) {
        warnings.add('有 $_skippedOversized 条记录超过 256KB 上限或格式不合法，已跳过同步');
      }

      // 图片附件：先把本机已有但尚未上传的图片文件传上 R2，再推送记录
      //（避免其它设备先拉到图片记录却找不到附件）；R2 未绑定时只给出提示，文字照常同步
      warnings.addAll(await CloudAdapters.uploadPendingImages(_auth.api));

      final queue = List<CloudChange>.from(diff);
      var cursor = _cursor;
      var rounds = 0;

      // 每一轮：推送一批本地变更 + 拉取一页服务端变更，直到没有待推送且没有更多分页
      while (rounds < 100) {
        rounds++;
        final batch = _takeNextBatch(queue);

        final res = await _auth.api.sync(since: cursor, changes: batch);

        // 1) 被服务端接受的推送 → 更新影子状态（删除图片笔记时顺手清理 R2 附件）
        final rejected = <String>{};
        for (final c in res.conflicts) {
          final key = '${c.collection}|${c.id}';
          rejected.add(key);
          // 冲突时以服务端版本为准，丢弃本机原先记录的待推送修改时间
          _localEdits.remove(key);
        }
        for (final c in batch) {
          if (rejected.contains('${c.collection}|${c.id}')) continue;
          if (c.deleted) await _deleteRemoteImageOf(c);
          _setShadow(c.collection, c.id, c.deleted, c.data);
        }

        // 2) 服务端返回的变更（含自己推送的回声、冲突时的服务端版本）→ 应用与影子不一致的。
        //    同一记录在本页里可能同时出现旧版本回声和刚推送的新版本，必须先取最新一条，
        //    否则旧版本会把刚保存的数据覆盖回去。
        final toApply = planRemoteApply(
          changes: res.changes,
          conflicts: res.conflicts,
          matchesShadow: _shadowMatches,
        );
        if (toApply.isNotEmpty) {
          await CloudAdapters.applyRemoteChanges(toApply);
          for (final c in toApply) {
            _setShadow(c.collection, c.id, c.deleted, c.data);
          }
        }

        if (res.cursor > cursor) cursor = res.cursor;
        if (queue.isEmpty && !res.hasMore) break;
      }

      // 补齐本机缺失的图片附件（刚拉取的图片记录 / 之前下载失败的记录）
      warnings.addAll(await CloudAdapters.downloadMissingImages(_auth.api));

      _pruneLocalEdits();
      _cursor = cursor;
      pendingChanges.value = queue.length;
      lastSyncAt.value = DateTime.now().millisecondsSinceEpoch;
      lastError.value = '';
      if (warnings.isNotEmpty) notice.value = warnings.join('；');
      _retryIndex = 0;
      _retryTimer?.cancel();
      _retryTimer = null;

      // 切换账号的首次同步完成后：刷新视图（远端没有数据的集合会写入默认种子），并据此建立基线
      if (_adoptBaselineAfterSync) {
        _adoptBaselineAfterSync = false;
        await _box.remove(_adoptBaselineKey(user.id));
        await CloudAdapters.refreshLocalViews();
        _rebuildShadowFromLocal(await CloudAdapters.collectAll());
        _localEdits.clear();
        await _saveState(user.id);
        pendingChanges.value = (await _buildDiff()).length;
      }

      await _saveState(user.id);
      await _box.write(_kOwnerUid, user.id);
      return SyncOutcome.success;
    } on CloudApiException catch (e) {
      if (e.isUnauthorized) {
        lastError.value = '登录已过期，请重新登录';
        _auth.handleUnauthorized();
        pendingChanges.value = 0;
        return SyncOutcome.unauthorized;
      }
      lastError.value = e.message;
      if (e.isNetworkError || (e.statusCode != null && e.statusCode! >= 500)) {
        _scheduleRetry();
      }
      return e.isNotConfigured ? SyncOutcome.notConfigured : SyncOutcome.failed;
    } catch (e) {
      lastError.value = '同步失败：$e';
      _scheduleRetry();
      return SyncOutcome.failed;
    } finally {
      _running = false;
      syncing.value = false;
      if (_stampAfterSync) {
        _stampAfterSync = false;
        unawaited(_stampLocalChanges().then((_) {
          // 同步过程中本地又保存了新数据：补完修改时间后立刻再同步一轮
          if (_auth.loggedIn.value && autoSync.value) {
            unawaited(syncNow(silent: true));
          }
        }));
      }
    }
  }

  /// 清理 R2 上不再被任何图片笔记引用的孤儿附件（需手动触发，带 24 小时宽限期）。
  ///
  /// 会先同步一次，确保本机已拉全云端图片笔记记录，避免误删其它设备刚创建的图片；
  /// 返回 null 表示未执行（未登录 / 正在同步 / 前置同步失败 / 接口异常，具体看 [lastError]）。
  Future<ImageCleanupResult?> cleanupOrphanImages() async {
    if (!_auth.loggedIn.value) {
      lastError.value = '请先登录';
      return null;
    }
    if (!CloudConfig.isConfigured) {
      lastError.value = '尚未配置云同步服务地址，请修改 cloud_config.dart 中的 baseUrl';
      return null;
    }
    if (_running) {
      lastError.value = '正在同步中，请稍后再试';
      return null;
    }
    final outcome = await syncNow();
    if (outcome != SyncOutcome.success) {
      if (lastError.value.isEmpty) lastError.value = '同步失败，请稍后重试';
      return null;
    }
    if (_running) {
      lastError.value = '正在同步中，请稍后再试';
      return null;
    }
    _running = true;
    syncing.value = true;
    try {
      notice.value = '';
      lastError.value = '';
      final res = await CloudAdapters.cleanupOrphanImages(_auth.api);
      if (res.hasWarning) notice.value = res.warnings.join('；');
      return res;
    } on CloudApiException catch (e) {
      if (e.isUnauthorized) {
        lastError.value = '登录已过期，请重新登录';
        _auth.handleUnauthorized();
      } else {
        lastError.value = e.message;
      }
      return null;
    } catch (e) {
      lastError.value = '清理失败：$e';
      return null;
    } finally {
      _running = false;
      syncing.value = false;
    }
  }

  // ============================================================
  // 内部实现
  // ============================================================

  /// 首次绑定账号时的远端探测：
  ///   - 云端为空（全新账号）：什么也不做，后续按正常流程把本地数据上传；
  ///   - 云端已有数据：先清空本地「整份文档型」集合（语录 / 清单 / 课表）的默认种子，
  ///     拉取全部远端数据写回本地，再把这些集合的本地现状记为同步基线（不再上传）。
  /// 其余集合（笔记 / 赛事 / 健康记录 / 设置…）的本地数据仍会在随后正常上传合并。
  Future<void> _pullRemoteFirstIfAccountHasData(String uid) async {
    final probe =
        await _auth.api.sync(since: 0, changes: const <CloudChange>[]);
    final remoteEmpty =
        probe.cursor == 0 && probe.changes.isEmpty && !probe.hasMore;
    if (remoteEmpty) {
      _bindingNewOwner = false;
      await _box.remove(_bindingPendingKey(uid));
      return;
    }
    await CloudAdapters.clearDocumentCollections();
    final all = <CloudChange>[...probe.changes];
    var cursor = probe.cursor;
    var more = probe.hasMore;
    while (more) {
      final res =
          await _auth.api.sync(since: cursor, changes: const <CloudChange>[]);
      all.addAll(res.changes);
      if (res.cursor > cursor) cursor = res.cursor;
      more = res.hasMore;
    }
    await CloudAdapters.applyRemoteChanges(all);
    for (final c in all) {
      _setShadow(c.collection, c.id, c.deleted, c.data);
    }
    // 刷新控制器：远端没有数据的文档型集合会重新写入默认种子
    await CloudAdapters.refreshLocalViews();
    final localNow = await CloudAdapters.collectAll();
    for (final col in const <String>[
      CloudConfig.colKitPanels,
      CloudConfig.colTimetable,
    ]) {
      _shadow.remove(col);
      final records = localNow[col] ?? <String, Map<String, dynamic>>{};
      records.forEach((rid, data) {
        _setShadow(col, rid, false, data);
      });
    }
    _pruneLocalEdits();
    _cursor = cursor;
    _bindingNewOwner = false;
    await _box.remove(_bindingPendingKey(uid));
  }

  void _rebuildShadowFromLocal(Map<String, LocalRecords> local) {
    _shadow.clear();
    local.forEach((collection, records) {
      records.forEach((rid, data) {
        _setShadow(collection, rid, false, data);
      });
    });
  }

  /// 对比本地当前数据与影子状态，得到需要推送的新增 / 修改 / 删除列表
  Future<List<CloudChange>> _buildDiff() async {
    final local = await CloudAdapters.collectAll();
    final changes = <CloudChange>[];
    _skippedOversized = 0;
    for (final collection in CloudConfig.collections) {
      if (!_collectionRe.hasMatch(collection)) continue;
      final shadowCol = _shadow[collection] ?? <String, String>{};
      final localCol = local[collection] ?? <String, Map<String, dynamic>>{};
      // 新增 / 修改
      localCol.forEach((rid, data) {
        if (!_recordIdRe.hasMatch(rid)) {
          _skippedOversized++;
          return;
        }
        final state = _aliveState(data);
        if (shadowCol[rid] == state) return;
        // 超过 Worker 单条记录大小上限的记录直接跳过，避免整批推送一直失败阻塞后续同步
        if (utf8.encode(jsonEncode(data)).length > CloudConfig.maxRecordBytes) {
          _skippedOversized++;
          return;
        }
        changes.add(CloudChange(
          collection: collection,
          id: rid,
          data: data,
          updatedAt: _changeTimestamp(collection, rid, state, data, false),
        ));
      });
      // 删除（影子中不是墓碑、本地已不存在）
      shadowCol.forEach((rid, state) {
        if (state == _deletedState) return;
        if (localCol.containsKey(rid)) return;
        changes.add(CloudChange(
          collection: collection,
          id: rid,
          data: const <String, dynamic>{},
          updatedAt: _changeTimestamp(
              collection, rid, _deletedState, const <String, dynamic>{}, true),
          deleted: true,
        ));
      });
    }
    return changes;
  }

  /// 取出一批满足条数限制与请求体大小限制的变更，避免超过 Worker 的 1MB 请求体上限
  List<CloudChange> _takeNextBatch(List<CloudChange> queue) =>
      planPushBatch(queue,
          maxCount: CloudConfig.maxPushPerRound,
          maxBodyBytes: CloudConfig.maxPushBodyBytes);

  /// 从队首取出满足条数 / 请求体字节数限制的一批变更（会从 [queue] 中移除）。
  static List<CloudChange> planPushBatch(
    List<CloudChange> queue, {
    required int maxCount,
    required int maxBodyBytes,
  }) {
    final batch = <CloudChange>[];
    // 预留 since / changes 等外层 JSON 的字节数
    var bytes = 128;
    while (queue.isNotEmpty && batch.length < maxCount) {
      final c = queue.first;
      final size = utf8.encode(jsonEncode(c.toJson())).length + 1;
      if (batch.isNotEmpty && bytes + size > maxBodyBytes) {
        break;
      }
      queue.removeAt(0);
      batch.add(c);
      bytes += size;
    }
    return batch;
  }

  /// 从一轮服务端响应里挑出需要写回本机的变更。
  ///
  /// - 同一记录（collection + id）只保留 [CloudChange.seq] 最大的一条：
  ///   服务端按 seq 升序返回，一个响应里可能同时带着同一记录的旧版本回声和新版本，
  ///   若把旧版本也写回本地，会把刚保存的新数据覆盖回去（例如刚选的多个主人家变回只有第一个）。
  /// - 与本地影子状态已经一致（例如自己刚推送成功的回声）的条目跳过。
  static List<CloudChange> planRemoteApply({
    required List<CloudChange> changes,
    required List<CloudChange> conflicts,
    required bool Function(CloudChange change) matchesShadow,
  }) {
    final latest = <String, CloudChange>{};
    void consider(CloudChange c) {
      final key = '${c.collection}|${c.id}';
      final prev = latest[key];
      if (prev == null || c.seq > prev.seq) latest[key] = c;
    }

    // 冲突条目是服务端当前版本，同 seq 时优先保留它
    for (final c in conflicts) {
      consider(c);
    }
    for (final c in changes) {
      consider(c);
    }

    final out = <CloudChange>[];
    for (final c in latest.values) {
      if (matchesShadow(c)) continue;
      out.add(c);
    }
    return out;
  }

  /// 记录的真实修改时间：优先取本地改动时记录的时间，笔记回退到 lastEditedTime，
  /// 都没有时才使用当前时间（用于服务端 LWW 冲突裁决）
  int _changeTimestamp(
    String collection,
    String rid,
    String state,
    Map<String, dynamic> data,
    bool deleted,
  ) {
    final now = DateTime.now().millisecondsSinceEpoch;
    final entry = _localEdits['$collection|$rid'];
    if (entry != null && entry['s'] == state) {
      final t = (entry['t'] as num?)?.toInt() ?? 0;
      if (t > 0) return t;
    }
    if (!deleted && collection == CloudConfig.colNotes) {
      final t = (data['lastEditedTime'] as num?)?.toInt() ?? 0;
      if (t > 0) return t;
    }
    return now;
  }

  /// 按账号加载同步状态（游标 / 影子快照 / 修改时间）。
  /// 数据量较大且含全部笔记内容，存在应用文档目录的独立文件里，不放进 GetStorage。
  Future<void> _loadState(String uid) async {
    if (_activeUid == uid) return;
    _activeUid = uid;
    _cursor = 0;
    _shadow.clear();
    _localEdits.clear();

    var raw = await CloudSyncStateStore.read(uid);
    // 兼容旧版本：状态曾存在 GetStorage 的 cloud_* key 中，首次读取时迁移到文件并清理旧 key
    if (raw == null) {
      final legacyCursor = _box.read('cloud_cursor_$uid');
      final legacyShadow = _box.read('cloud_shadow_$uid');
      final legacyEdits = _box.read(_editsKey(uid));
      final legacyLast = _box.read('cloud_last_sync_$uid');
      if (legacyCursor != null ||
          legacyShadow != null ||
          legacyEdits != null ||
          legacyLast != null) {
        raw = <String, dynamic>{
          'cursor': legacyCursor,
          'shadow': legacyShadow,
          'edits': legacyEdits,
          'lastSyncAt': legacyLast,
        };
        await CloudSyncStateStore.write(uid, raw);
        for (final key in <String>[
          'cloud_cursor_$uid',
          'cloud_shadow_$uid',
          _editsKey(uid),
          'cloud_last_sync_$uid',
        ]) {
          await _box.remove(key);
        }
      }
    }

    if (raw != null) {
      final cur = raw['cursor'];
      if (cur is num) _cursor = cur.toInt();
      final rawShadow = raw['shadow'];
      if (rawShadow is Map) {
        rawShadow.forEach((collection, states) {
          if (states is! Map) return;
          final m = <String, String>{};
          states.forEach((rid, state) {
            m[rid.toString()] = state.toString();
          });
          _shadow[collection.toString()] = m;
        });
      }
      final rawEdits = raw['edits'];
      if (rawEdits is Map) {
        rawEdits.forEach((key, value) {
          if (value is! Map) return;
          final s = value['s'];
          final t = value['t'];
          if (s == null || t is! num) return;
          _localEdits[key.toString()] = <String, dynamic>{
            's': s.toString(),
            't': t.toInt(),
          };
        });
      }
      final last = raw['lastSyncAt'];
      lastSyncAt.value = last is num ? last.toInt() : 0;
    } else {
      lastSyncAt.value = 0;
    }

    if (_box.read(_bindingPendingKey(uid)) == true) {
      _bindingNewOwner = true;
    }
    if (_box.read(_adoptBaselineKey(uid)) == true) {
      _adoptBaselineAfterSync = true;
    }
  }

  Future<void> _saveState(String uid) async {
    await CloudSyncStateStore.write(uid, <String, dynamic>{
      'cursor': _cursor,
      'shadow': _shadow,
      'edits': _localEdits,
      'lastSyncAt': lastSyncAt.value,
    });
  }

  static String _aliveState(Map<String, dynamic> data) => 'd:${jsonEncode(data)}';

  void _setShadow(
    String collection,
    String id,
    bool deleted,
    Map<String, dynamic> data,
  ) {
    final col = _shadow.putIfAbsent(collection, () => <String, String>{});
    col[id] = deleted ? _deletedState : _aliveState(data);
  }

  bool _shadowMatches(CloudChange c) {
    final col = _shadow[c.collection];
    if (col == null) return false;
    final state = col[c.id];
    if (state == null) return false;
    return state == (c.deleted ? _deletedState : _aliveState(c.data));
  }

  /// 删除笔记被服务端接受后，顺手清理它在 R2 上的图片附件（失败不影响同步结果）。
  /// 被服务端拒绝（冲突）的删除不会走到这里，避免误删仍存在的云端笔记附件。
  Future<void> _deleteRemoteImageOf(CloudChange c) async {
    if (c.collection != CloudConfig.colNotes) return;
    final state = _shadow[c.collection]?[c.id];
    if (state == null || !state.startsWith('d:')) return;
    try {
      final data = jsonDecode(state.substring(2));
      if (data is! Map) return;
      final names = <String>{};
      // 旧版独立图片笔记
      if ((data['cabId'] as num?)?.toInt() == 8) {
        final name =
            CloudAdapters.imageFileKey((data['text'] ?? '').toString());
        if (name.isNotEmpty) names.add(name);
      }
      // 笔记图片附件
      final images = data['images'];
      if (images is List) {
        for (final e in images) {
          final name = CloudAdapters.imageFileKey(e.toString());
          if (name.isNotEmpty) names.add(name);
        }
      }
      for (final name in names) {
        await _auth.api.deleteFile(name);
        await CloudAdapters.forgetUploadedImage(name);
      }
    } catch (_) {
      // 附件删除失败最多留下一个孤儿文件，不影响记录同步
    }
  }

  /// 网络失败 / 服务端异常后按退避时间重试，网络恢复后自动继续同步
  void _scheduleRetry() {
    if (!_auth.loggedIn.value || !autoSync.value) return;
    if (_retryTimer?.isActive ?? false) return;
    final len = CloudConfig.retryBackoff.length;
    final idx = _retryIndex < 0 ? 0 : (_retryIndex >= len ? len - 1 : _retryIndex);
    final delay = CloudConfig.retryBackoff[idx];
    if (_retryIndex < len - 1) _retryIndex++;
    _retryTimer = Timer(delay, () {
      if (_auth.loggedIn.value && autoSync.value) {
        syncNow(silent: true);
      }
    });
  }
}

/// 本地数据发生改动时的统一入口：记录改动时间并触发防抖自动同步。
/// 同步服务尚未注册时（如启动极早期、单元测试）静默忽略。
void notifyCloudLocalChanged() {
  if (Get.isRegistered<CloudSyncService>()) {
    Get.find<CloudSyncService>().notifyLocalChanged();
  }
}

/// 清理旧版本存放在 GetStorage 里的同步状态 key（影子快照/修改时间/游标等）。
Future<void> purgeLegacyCloudStorageKeys() async {
  final box = GetStorage();
  const prefixes = <String>[
    'cloud_shadow_',
    'cloud_edits_',
    'cloud_cursor_',
    'cloud_last_sync_',
    'cloud_binding_pending_',
    'cloud_adopt_baseline_',
  ];
  for (final key in box.getKeys().toList()) {
    final k = key.toString();
    if (prefixes.any(k.startsWith)) {
      await box.remove(key);
    }
  }
}

/// 同步状态文件存储：每个账号一个 JSON 文件（应用文档目录 `cloud_sync/<uid>.json`）。
///
/// 影子快照里包含全部笔记/待办等记录的内容副本，体积随数据增长；
/// 放进独立文件而不是 GetStorage，避免每次写入都重写整个 GetStorage 容器、也避免拖慢其它配置读写。
class CloudSyncStateStore {
  CloudSyncStateStore._();

  static const String _dirName = 'cloud_sync';

  static Future<Directory> _dir() async {
    final docs = await getApplicationDocumentsDirectory();
    final dir = Directory('${docs.path}/$_dirName');
    if (!await dir.exists()) {
      await dir.create(recursive: true);
    }
    return dir;
  }

  static String _safeUid(String uid) => uid.replaceAll(RegExp(r'[^A-Za-z0-9_-]'), '_');

  static Future<File> _file(String uid) async {
    final dir = await _dir();
    return File('${dir.path}/${_safeUid(uid)}.json');
  }

  /// 读取状态；文件不存在或损坏返回 null
  static Future<Map<String, dynamic>?> read(String uid) async {
    try {
      final file = await _file(uid);
      if (!await file.exists()) return null;
      final text = await file.readAsString();
      if (text.trim().isEmpty) return null;
      final decoded = jsonDecode(text);
      if (decoded is Map) return Map<String, dynamic>.from(decoded);
    } catch (_) {
      // 文件损坏：当作没有状态处理（下一次同步会按全量差分重建）
    }
    return null;
  }

  /// 原子写入（先写临时文件再重命名）
  static Future<void> write(String uid, Map<String, dynamic> data) async {
    final file = await _file(uid);
    final tmp = File('${file.path}.tmp');
    await tmp.writeAsString(jsonEncode(data), flush: true);
    try {
      await tmp.rename(file.path);
    } catch (_) {
      // 某些平台重命名覆盖可能失败：退回直接写入
      if (await tmp.exists()) await tmp.delete();
      await file.writeAsString(jsonEncode(data), flush: true);
    }
  }

  static Future<void> delete(String uid) async {
    try {
      final file = await _file(uid);
      if (await file.exists()) await file.delete();
    } catch (_) {}
  }

  static Future<void> deleteAll() async {
    try {
      final docs = await getApplicationDocumentsDirectory();
      final dir = Directory('${docs.path}/$_dirName');
      if (await dir.exists()) {
        await dir.delete(recursive: true);
      }
    } catch (_) {}
  }
}
