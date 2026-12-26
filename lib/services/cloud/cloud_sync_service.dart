import 'dart:async';
import 'dart:convert';

import 'package:cabbbage/services/cloud/cloud_adapters.dart';
import 'package:cabbbage/services/cloud/cloud_api.dart';
import 'package:cabbbage/services/cloud/cloud_auth_service.dart';
import 'package:cabbbage/services/cloud/cloud_config.dart';
import 'package:cabbbage/services/cloud/cloud_models.dart';
import 'package:flutter/widgets.dart';
import 'package:get/get.dart';
import 'package:get_storage/get_storage.dart';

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
  static const String _deletedState = 'x:';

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
  int _retryIndex = 0;
  bool _running = false;
  bool _adoptBaselineAfterSync = false;
  bool _bindingNewOwner = false;

  // 内存中的当前账号同步状态
  String? _activeUid;
  int _cursor = 0;
  final Map<String, Map<String, String>> _shadow = <String, Map<String, String>>{};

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
  /// 现有的本地读写逻辑不调用也不影响正确性，周期同步会兜底。
  void notifyLocalChanged() {
    if (!_auth.loggedIn.value) return;
    _debounceTimer?.cancel();
    _debounceTimer = Timer(const Duration(seconds: 2), () {
      if (_auth.loggedIn.value && autoSync.value) syncNow(silent: true);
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
    _loadState(uid);
    try {
      final diff = await _buildDiff();
      pendingChanges.value = diff.length;
    } catch (_) {
      // 统计失败不影响正常同步
    }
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
      _bindingNewOwner = true;
    } else if (owner != uid) {
      // 未确认切换账号：不推送，避免把上一个账号的本地数据上传到新账号
      lastError.value = '本机数据已绑定其他账号，请重新登录并确认切换账号';
      return;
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
    await _box.remove('cloud_cursor_$uid');
    await _box.remove('cloud_shadow_$uid');
    await _box.remove('cloud_last_sync_$uid');
    await _box.write(_kOwnerUid, uid);
    _activeUid = null;
    _cursor = 0;
    _shadow.clear();
    lastSyncAt.value = 0;
    pendingChanges.value = 0;
    lastError.value = '';
    notice.value = '';
    _adoptBaselineAfterSync = true;
    await syncNow();
  }

  /// 登出后调用：停止定时重试与状态展示（本地数据与同步基线保留）
  void onLoggedOut() {
    _retryTimer?.cancel();
    _retryTimer = null;
    _debounceTimer?.cancel();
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
      _loadState(user.id);

      // 首次绑定账号：若云端已有数据（新设备 / 重装后登录已有账号），先以云端为准拉取，
      // 再决定本地剩余数据的上传；避免把新设备上的默认种子数据重复上传。
      if (_bindingNewOwner) {
        await _pullRemoteFirstIfAccountHasData();
      }

      // 切换账号后的首次同步：以「清空后的本地状态」作为基线，只拉取不上传
      if (_adoptBaselineAfterSync) {
        _rebuildShadowFromLocal(await CloudAdapters.collectAll());
      }

      final diff = await _buildDiff();
      pendingChanges.value = diff.length;

      // 图片附件：先把本机已有但尚未上传的图片文件传上 R2，再推送记录
      //（避免其它设备先拉到图片记录却找不到附件）；R2 未绑定时只给出提示，文字照常同步
      warnings.addAll(await CloudAdapters.uploadPendingImages(_auth.api));

      final queue = List<CloudChange>.from(diff);
      var cursor = _cursor;
      var rounds = 0;

      // 每一轮：推送一批本地变更 + 拉取一页服务端变更，直到没有待推送且没有更多分页
      while (rounds < 100) {
        rounds++;
        final batch = queue.take(CloudConfig.maxPushPerRound).toList();
        if (batch.isNotEmpty) queue.removeRange(0, batch.length);

        final res = await _auth.api.sync(since: cursor, changes: batch);

        // 1) 被服务端接受的推送 → 更新影子状态（删除图片笔记时顺手清理 R2 附件）
        final rejected = <String>{};
        for (final c in res.conflicts) {
          rejected.add('${c.collection}|${c.id}');
        }
        for (final c in batch) {
          if (rejected.contains('${c.collection}|${c.id}')) continue;
          if (c.deleted) await _deleteRemoteImageOf(c);
          _setShadow(c.collection, c.id, c.deleted, c.data);
        }

        // 2) 服务端返回的变更（含自己推送的回声、冲突时的服务端版本）→ 应用与影子不一致的
        final toApply = <CloudChange>[];
        final seen = <String>{};
        for (final c in <CloudChange>[...res.changes, ...res.conflicts]) {
          final key = '${c.collection}|${c.id}|${c.seq}|${c.deleted}';
          if (!seen.add(key)) continue;
          if (_shadowMatches(c)) continue; // 本地已一致（例如自己刚推送的回声）
          toApply.add(c);
        }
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
        await CloudAdapters.refreshLocalViews();
        _rebuildShadowFromLocal(await CloudAdapters.collectAll());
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
    if (_running) return null;
    final outcome = await syncNow();
    if (outcome != SyncOutcome.success || _running) return null;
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
  Future<void> _pullRemoteFirstIfAccountHasData() async {
    final probe =
        await _auth.api.sync(since: 0, changes: const <CloudChange>[]);
    final remoteEmpty =
        probe.cursor == 0 && probe.changes.isEmpty && !probe.hasMore;
    if (remoteEmpty) {
      _bindingNewOwner = false;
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
      CloudConfig.colQuotes,
      CloudConfig.colKitPanels,
      CloudConfig.colTimetable,
    ]) {
      _shadow.remove(col);
      final records = localNow[col] ?? <String, Map<String, dynamic>>{};
      records.forEach((rid, data) {
        _setShadow(col, rid, false, data);
      });
    }
    _cursor = cursor;
    _bindingNewOwner = false;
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
    final now = DateTime.now().millisecondsSinceEpoch;
    final changes = <CloudChange>[];
    for (final collection in CloudConfig.collections) {
      final shadowCol = _shadow[collection] ?? <String, String>{};
      final localCol = local[collection] ?? <String, Map<String, dynamic>>{};
      // 新增 / 修改
      localCol.forEach((rid, data) {
        if (shadowCol[rid] == _aliveState(data)) return;
        changes.add(CloudChange(
          collection: collection,
          id: rid,
          data: data,
          updatedAt: now,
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
          updatedAt: now,
          deleted: true,
        ));
      });
    }
    return changes;
  }

  void _loadState(String uid) {
    if (_activeUid == uid) return;
    _activeUid = uid;
    _cursor = 0;
    _shadow.clear();
    final cur = _box.read('cloud_cursor_$uid');
    if (cur is num) _cursor = cur.toInt();
    final rawShadow = _box.read('cloud_shadow_$uid');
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
    final last = _box.read('cloud_last_sync_$uid');
    lastSyncAt.value = last is num ? last.toInt() : 0;
  }

  Future<void> _saveState(String uid) async {
    await _box.write('cloud_cursor_$uid', _cursor);
    await _box.write('cloud_shadow_$uid', _shadow);
    await _box.write('cloud_last_sync_$uid', lastSyncAt.value);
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
      if ((data['cabId'] as num?)?.toInt() != 8) return;
      final name = CloudAdapters.imageFileKey((data['text'] ?? '').toString());
      if (name.isEmpty) return;
      await _auth.api.deleteFile(name);
      await CloudAdapters.forgetUploadedImage(name);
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
