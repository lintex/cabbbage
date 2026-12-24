import 'package:cabbbage/controllers/font_scale_controller.dart';
import 'package:cabbbage/controllers/health_controller.dart';
import 'package:cabbbage/controllers/kit_controller.dart';
import 'package:cabbbage/controllers/race_extra_controller.dart';
import 'package:cabbbage/controllers/timetable_controller.dart';
import 'package:cabbbage/models/database.dart';
import 'package:cabbbage/models/marathon.dart';
import 'package:cabbbage/models/note.dart';
import 'package:cabbbage/models/seed_data.dart';
import 'package:cabbbage/services/cloud/cloud_config.dart';
import 'package:cabbbage/services/cloud/cloud_models.dart';
import 'package:cabbbage/tools/tools.dart';
import 'package:get/get.dart';
import 'package:get_storage/get_storage.dart';
import 'package:isar/isar.dart';

/// 某个集合的本地数据：云端 record_id -> 记录 data
typedef LocalRecords = Map<String, Map<String, dynamic>>;

/// 本地数据 <-> 云端记录 的适配层。
///
/// 映射规则（不变更任何 Isar 模型与 .g.dart）：
///   - notes：Isar 自增 id 不能跨设备当主键，因此在 GetStorage 里维护
///            「本地 id -> 云端 uuid」映射（cloud_map_notes），新记录首次同步时生成 uuid 作为 record_id；
///   - marathons：同上（cloud_map_marathons）；
///   - race_extras：本地按赛事本地 id 存储，同步时换成对应赛事的云端 record_id；
///   - health_weights / health_exercises / health_diets：record_id = 日期（yyyy-MM-dd）；
///   - kit_panels：record_id = 分类 id；
///   - timetable：整份课表作为一条记录，record_id = "default"；
///   - settings：record_id = 设置 key（白名单内的基础配置）。
///
/// 注意：图片记录（Note.cabId = 8）只同步文本 / 路径，不同步图片文件本身。
class CloudAdapters {
  CloudAdapters._();

  static final GetStorage _box = GetStorage();

  // 本地存储 key（与各 Controller 中保持一致）
  static const String _kNoteMap = 'cloud_map_notes'; // 本地 Note.id -> 云端 record_id
  static const String _kMarathonMap = 'cloud_map_marathons';
  static const String _kHealthWeights = 'health_weights';
  static const String _kHealthExercises = 'health_exercises';
  static const String _kHealthDiets = 'health_diets';
  static const String _kKitPanels = 'kit_panels';
  static const String _kTimetable = 'timetable_v1';
  static const String _kRaceExtras = 'race_extras';

  /// 允许同步的设置项白名单：绝不把云端数据写回 cloud_token / uuid / isFirstRun 等关键 key
  static const List<String> _settingKeys = [
    'userName',
    'font_level',
    'rulerScaleFactor',
    'autoDarkMode',
    'isDarkMode',
  ];

  // ============================================================
  // 读取本地状态（生成同步差分的输入）
  // ============================================================

  /// 读取本地全部可同步数据：collection -> (云端 record_id -> data)
  static Future<Map<String, LocalRecords>> collectAll() async {
    final result = <String, LocalRecords>{};
    result[CloudConfig.colNotes] = await _collectNotes();
    result[CloudConfig.colMarathons] = await _collectMarathons();
    // 依赖上一步写入的赛事映射，必须放在 _collectMarathons 之后
    result[CloudConfig.colRaceExtras] = _collectRaceExtras();
    result[CloudConfig.colHealthWeights] =
        _collectList(_kHealthWeights, (e) => (e['date'] ?? '').toString());
    result[CloudConfig.colHealthExercises] =
        _collectList(_kHealthExercises, (e) => (e['date'] ?? '').toString());
    result[CloudConfig.colHealthDiets] =
        _collectList(_kHealthDiets, (e) => (e['date'] ?? '').toString());
    result[CloudConfig.colKitPanels] =
        _collectList(_kKitPanels, (e) => (e['id'] ?? '').toString());
    result[CloudConfig.colTimetable] = _collectTimetable();
    result[CloudConfig.colSettings] = _collectSettings();
    return result;
  }

  static Future<LocalRecords> _collectNotes() async {
    final map = _readMap(_kNoteMap);
    final out = <String, Map<String, dynamic>>{};
    final notes = await Database.isar.notes.where().anyId().findAll();
    for (final n in notes) {
      final rid = _remoteIdFor('${n.id}', map);
      out[rid] = <String, dynamic>{
        'text': n.text,
        'createdTime': n.createdTime?.millisecondsSinceEpoch,
        'lastEditedTime': n.lastEditedTime?.millisecondsSinceEpoch,
        'cabId': n.cabId,
        'isLiked': n.isLiked,
      };
    }
    await _box.write(_kNoteMap, map);
    return out;
  }

  static Future<LocalRecords> _collectMarathons() async {
    final map = _readMap(_kMarathonMap);
    final out = <String, Map<String, dynamic>>{};
    final marathons = await Database.isar.marathons.where().anyId().findAll();
    for (final m in marathons) {
      final rid = _remoteIdFor('${m.id}', map);
      out[rid] = <String, dynamic>{
        'name': m.name,
        'time': m.time?.millisecondsSinceEpoch,
        'start': m.start ?? '',
        'finish': m.finish ?? '',
        'hotel': m.hotel ?? '',
        'packet': m.packet ?? '',
        'bibNumber': m.bibNumber ?? '',
        'isChosen': m.isChosen,
      };
    }
    await _box.write(_kMarathonMap, map);
    return out;
  }

  static LocalRecords _collectRaceExtras() {
    final marathonMap = _readMap(_kMarathonMap);
    final out = <String, Map<String, dynamic>>{};
    final raw = _box.read(_kRaceExtras);
    if (raw is Map) {
      raw.forEach((key, value) {
        if (value is! Map) return;
        final localMarathonId = key.toString();
        final rid = _remoteIdFor(localMarathonId, marathonMap);
        out[rid] = Map<String, dynamic>.from(value);
      });
    }
    _box.write(_kMarathonMap, marathonMap);
    return out;
  }

  static LocalRecords _collectList(
    String storageKey,
    String Function(Map<String, dynamic> item) idOf,
  ) {
    final out = <String, Map<String, dynamic>>{};
    final raw = _box.read(storageKey);
    if (raw is List) {
      for (final e in raw) {
        if (e is Map) {
          final item = Map<String, dynamic>.from(e);
          final id = idOf(item);
          if (id.isEmpty) continue;
          out[id] = item;
        }
      }
    }
    return out;
  }

  static LocalRecords _collectTimetable() {
    final raw = _box.read(_kTimetable);
    if (raw is Map) {
      return {'default': Map<String, dynamic>.from(raw)};
    }
    return <String, Map<String, dynamic>>{};
  }

  static LocalRecords _collectSettings() {
    final out = <String, Map<String, dynamic>>{};
    for (final key in _settingKeys) {
      final value = _box.read(key);
      if (value == null || value is Map || value is List) continue;
      out[key] = <String, dynamic>{'value': value};
    }
    return out;
  }

  // ============================================================
  // 把服务端变更写回本地
  // ============================================================

  /// 应用服务端返回的变更（含其他设备的更新、冲突时的服务端版本）。
  /// 顺序：先 notes / marathons（race_extras 依赖赛事映射），再其余集合，最后刷新 UI。
  static Future<void> applyRemoteChanges(List<CloudChange> changes) async {
    final grouped = <String, List<CloudChange>>{};
    for (final c in changes) {
      grouped.putIfAbsent(c.collection, () => <CloudChange>[]).add(c);
    }

    var notesChanged = false;
    var marathonsChanged = false;
    var extrasChanged = false;
    var healthChanged = false;
    var kitChanged = false;
    var timetableChanged = false;
    var fontChanged = false;

    for (final c in grouped[CloudConfig.colNotes] ?? const <CloudChange>[]) {
      if (await _applyNote(c)) notesChanged = true;
    }
    for (final c
        in grouped[CloudConfig.colMarathons] ?? const <CloudChange>[]) {
      if (await _applyMarathon(c)) marathonsChanged = true;
    }
    for (final c
        in grouped[CloudConfig.colRaceExtras] ?? const <CloudChange>[]) {
      if (await _applyRaceExtra(c)) extrasChanged = true;
    }
    for (final entry in <String, String>{
      CloudConfig.colHealthWeights: _kHealthWeights,
      CloudConfig.colHealthExercises: _kHealthExercises,
      CloudConfig.colHealthDiets: _kHealthDiets,
    }.entries) {
      for (final c in grouped[entry.key] ?? const <CloudChange>[]) {
        if (await _applyListItem(c, storageKey: entry.value, idField: 'date')) {
          healthChanged = true;
        }
      }
    }
    for (final c
        in grouped[CloudConfig.colKitPanels] ?? const <CloudChange>[]) {
      if (await _applyListItem(c, storageKey: _kKitPanels, idField: 'id')) {
        kitChanged = true;
      }
    }
    for (final c
        in grouped[CloudConfig.colTimetable] ?? const <CloudChange>[]) {
      if (_applyTimetable(c)) timetableChanged = true;
    }
    for (final c in grouped[CloudConfig.colSettings] ?? const <CloudChange>[]) {
      if (_applySetting(c) && c.id == 'font_level') fontChanged = true;
    }

    // 刷新 Isar 查询与内存中的 Controller，让界面立即看到新数据
    if (Get.isRegistered<Database>()) {
      final db = Get.find<Database>();
      if (marathonsChanged) await db.fetchMarathons();
      if (notesChanged) await db.fetchNotes();
    }
    if (healthChanged && Get.isRegistered<HealthController>()) {
      Get.find<HealthController>().reload();
    }
    if (kitChanged && Get.isRegistered<KitController>()) {
      Get.find<KitController>().reload();
    }
    if (timetableChanged && Get.isRegistered<TimetableController>()) {
      Get.find<TimetableController>().reload();
    }
    if ((extrasChanged || marathonsChanged) &&
        Get.isRegistered<RaceExtraController>()) {
      Get.find<RaceExtraController>().reload();
    }
    if (fontChanged && Get.isRegistered<FontScaleController>()) {
      Get.find<FontScaleController>().reload();
    }
  }

  /// 强制刷新所有本地视图（清空数据后使用）
  static Future<void> refreshLocalViews() async {
    if (Get.isRegistered<Database>()) {
      final db = Get.find<Database>();
      await db.fetchMarathons();
      await db.fetchNotes();
    }
    if (Get.isRegistered<HealthController>()) {
      Get.find<HealthController>().reload();
    }
    if (Get.isRegistered<KitController>()) {
      Get.find<KitController>().reload();
    }
    if (Get.isRegistered<TimetableController>()) {
      Get.find<TimetableController>().reload();
    }
    if (Get.isRegistered<RaceExtraController>()) {
      Get.find<RaceExtraController>().reload();
    }
    if (Get.isRegistered<FontScaleController>()) {
      Get.find<FontScaleController>().reload();
    }
  }

  /// 清空「整份文档型」集合（清单 / 课表）的本地存储。
  /// 仅用于新设备登录已有账号时：先清掉本地默认种子，以云端数据为准。
  static Future<void> clearDocumentCollections() async {
    for (final key in <String>[_kKitPanels, _kTimetable]) {
      await _box.remove(key);
    }
  }

  /// 删除本机的「内置默认种子」（首次进入 App 时写入的示例笔记 / 示例赛事）。
  /// 仅用于新设备首次登录已有账号且云端已有数据时：这些种子不是用户数据，
  /// 留着会在云端数据拉回后形成重复（并可能被当成新记录再上传一份），直接清掉。
  static Future<void> removeLocalSeeds() async {
    await Database.isar.writeTxn(() async {
      final notes = await Database.isar.notes.where().anyId().findAll();
      for (final n in notes) {
        if (SeedData.isSeedNote(n.text)) {
          await Database.isar.notes.delete(n.id);
        }
      }
      final marathons = await Database.isar.marathons.where().anyId().findAll();
      for (final m in marathons) {
        if (SeedData.isSeedMarathon(name: m.name, time: m.time)) {
          await Database.isar.marathons.delete(m.id);
        }
      }
    });
  }

  /// 清空本机上的用户数据（切换账号时使用）。
  /// 只清存储，不刷新内存中的 Controller，由调用方在合适时机调用 [refreshLocalViews]。
  static Future<void> wipeLocalUserData() async {
    await Database.isar.writeTxn(() async {
      await Database.isar.notes.clear();
      await Database.isar.marathons.clear();
    });
    for (final key in <String>[
      _kHealthWeights,
      _kHealthExercises,
      _kHealthDiets,
      _kKitPanels,
      _kTimetable,
      _kRaceExtras,
      _kNoteMap,
      _kMarathonMap,
      ..._settingKeys,
    ]) {
      await _box.remove(key);
    }
  }

  // ---------------- notes / marathons ----------------

  static Future<bool> _applyNote(CloudChange c) async {
    final map = _readMap(_kNoteMap);
    final localIdStr = _localIdOf(map, c.id);
    final localId = localIdStr == null ? null : int.tryParse(localIdStr);
    final existing =
        localId == null ? null : await Database.isar.notes.get(localId);
    if (c.deleted) {
      if (localId != null && existing != null) {
        final id = localId;
        await Database.isar.writeTxn(() => Database.isar.notes.delete(id));
      }
      map.removeWhere((key, value) => value == c.id);
      await _box.write(_kNoteMap, map);
      return true;
    }
    final text = (c.data['text'] ?? '').toString();
    final created = _msToDate(c.data['createdTime']);
    final edited = _msToDate(c.data['lastEditedTime']);
    final cabId = (c.data['cabId'] as num?)?.toInt() ?? 250;
    // 旧版本客户端推送的数据没有 isLiked 字段：保留本机已有状态，新记录默认未喜欢
    final isLiked =
        (c.data['isLiked'] as bool?) ?? existing?.isLiked ?? false;
    if (existing != null) {
      existing
        ..text = text
        ..createdTime = created
        ..lastEditedTime = edited
        ..cabId = cabId
        ..isLiked = isLiked;
      await Database.isar.writeTxn(() => Database.isar.notes.put(existing));
    } else {
      final note = Note()
        ..text = text
        ..createdTime = created
        ..lastEditedTime = edited
        ..cabId = cabId
        ..isLiked = isLiked;
      final newId =
          await Database.isar.writeTxn(() => Database.isar.notes.put(note));
      map['$newId'] = c.id;
      await _box.write(_kNoteMap, map);
    }
    return true;
  }

  static Future<bool> _applyMarathon(CloudChange c) async {
    final map = _readMap(_kMarathonMap);
    final localIdStr = _localIdOf(map, c.id);
    final localId = localIdStr == null ? null : int.tryParse(localIdStr);
    final existing =
        localId == null ? null : await Database.isar.marathons.get(localId);
    if (c.deleted) {
      if (localId != null && existing != null) {
        final id = localId;
        await Database.isar.writeTxn(() => Database.isar.marathons.delete(id));
      }
      if (localId != null) _removeRaceExtraOf(localIdStr!);
      map.removeWhere((key, value) => value == c.id);
      await _box.write(_kMarathonMap, map);
      return true;
    }
    final name = (c.data['name'] ?? '').toString();
    final time = _msToDate(c.data['time']);
    final start = (c.data['start'] ?? '').toString();
    final finish = (c.data['finish'] ?? '').toString();
    final hotel = (c.data['hotel'] ?? '').toString();
    final packet = (c.data['packet'] ?? '').toString();
    final bibNumber = (c.data['bibNumber'] ?? '').toString();
    final isChosen = (c.data['isChosen'] as num?)?.toInt() ?? 0;
    if (existing != null) {
      existing
        ..name = name
        ..time = time
        ..start = start
        ..finish = finish
        ..hotel = hotel
        ..packet = packet
        ..bibNumber = bibNumber
        ..isChosen = isChosen;
      await Database.isar.writeTxn(() => Database.isar.marathons.put(existing));
    } else {
      final marathon = Marathon()
        ..name = name
        ..time = time
        ..start = start
        ..finish = finish
        ..hotel = hotel
        ..packet = packet
        ..bibNumber = bibNumber
        ..isChosen = isChosen;
      final newId = await Database.isar
          .writeTxn(() => Database.isar.marathons.put(marathon));
      map['$newId'] = c.id;
      await _box.write(_kMarathonMap, map);
    }
    return true;
  }

  static Future<bool> _applyRaceExtra(CloudChange c) async {
    final marathonMap = _readMap(_kMarathonMap);
    final localMarathonId = _localIdOf(marathonMap, c.id);
    // 对应赛事不在本地（可能已删除）：忽略这条扩展信息
    if (localMarathonId == null) return false;
    final raw = _box.read(_kRaceExtras);
    final map = <String, dynamic>{};
    if (raw is Map) {
      raw.forEach((key, value) {
        if (value is Map) map[key.toString()] = Map<String, dynamic>.from(value);
      });
    }
    if (c.deleted) {
      map.remove(localMarathonId);
    } else if (c.data.isNotEmpty) {
      map[localMarathonId] = Map<String, dynamic>.from(c.data);
    } else {
      return false;
    }
    await _box.write(_kRaceExtras, map);
    return true;
  }

  static void _removeRaceExtraOf(String localMarathonId) {
    final raw = _box.read(_kRaceExtras);
    if (raw is! Map) return;
    final map = <String, dynamic>{};
    raw.forEach((key, value) {
      if (key.toString() != localMarathonId && value is Map) {
        map[key.toString()] = Map<String, dynamic>.from(value);
      }
    });
    _box.write(_kRaceExtras, map);
  }

  // ---------------- 通用列表集合（健康 / 清单） ----------------

  static Future<bool> _applyListItem(
    CloudChange c, {
    required String storageKey,
    required String idField,
  }) async {
    final raw = _box.read(storageKey);
    final list = <Map<String, dynamic>>[];
    if (raw is List) {
      for (final e in raw) {
        if (e is Map) list.add(Map<String, dynamic>.from(e));
      }
    }
    final idx = list.indexWhere(
      (e) => (e[idField] ?? '').toString() == c.id,
    );
    if (c.deleted) {
      if (idx < 0) return false;
      list.removeAt(idx);
    } else if (c.data.isEmpty) {
      return false;
    } else if (idx >= 0) {
      list[idx] = Map<String, dynamic>.from(c.data);
    } else {
      list.add(Map<String, dynamic>.from(c.data));
    }
    await _box.write(storageKey, list);
    return true;
  }

  // ---------------- 课表 / 设置 ----------------

  static bool _applyTimetable(CloudChange c) {
    if (c.deleted) {
      _box.remove(_kTimetable);
      return true;
    }
    if (c.data.isEmpty) return false;
    _box.write(_kTimetable, Map<String, dynamic>.from(c.data));
    return true;
  }

  static bool _applySetting(CloudChange c) {
    if (!_settingKeys.contains(c.id)) return false; // 白名单校验
    if (c.deleted) {
      _box.remove(c.id);
      return true;
    }
    if (!c.data.containsKey('value')) return false;
    final value = c.data['value'];
    if (value is Map || value is List) return false;
    _box.write(c.id, value);
    return true;
  }

  // ---------------- 映射与类型辅助 ----------------

  static Map<String, String> _readMap(String key) {
    final raw = _box.read(key);
    final map = <String, String>{};
    if (raw is Map) {
      raw.forEach((k, v) {
        map[k.toString()] = v.toString();
      });
    }
    return map;
  }

  /// 取得（或生成）某个本地 id 对应的云端 record_id
  static String _remoteIdFor(String localId, Map<String, String> map) {
    final existing = map[localId];
    if (existing != null && existing.isNotEmpty) return existing;
    final id = Tools.getUUID();
    map[localId] = id;
    return id;
  }

  static String? _localIdOf(Map<String, String> map, String remoteId) {
    for (final entry in map.entries) {
      if (entry.value == remoteId) return entry.key;
    }
    return null;
  }

  static DateTime? _msToDate(dynamic value) {
    if (value is num) {
      return DateTime.fromMillisecondsSinceEpoch(value.toInt());
    }
    return null;
  }
}
