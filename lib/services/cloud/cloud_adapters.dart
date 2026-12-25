import 'dart:io';

import 'package:cabbbage/controllers/font_scale_controller.dart';
import 'package:cabbbage/controllers/health_controller.dart';
import 'package:cabbbage/controllers/kit_controller.dart';
import 'package:cabbbage/controllers/quote_controller.dart';
import 'package:cabbbage/controllers/race_extra_controller.dart';
import 'package:cabbbage/controllers/timetable_controller.dart';
import 'package:cabbbage/models/database.dart';
import 'package:cabbbage/models/marathon.dart';
import 'package:cabbbage/models/note.dart';
import 'package:cabbbage/services/cloud/cloud_api.dart';
import 'package:cabbbage/services/cloud/cloud_auth_service.dart';
import 'package:cabbbage/services/cloud/cloud_config.dart';
import 'package:cabbbage/services/cloud/cloud_models.dart';
import 'package:cabbbage/tools/tools.dart';
import 'package:get/get.dart';
import 'package:get_storage/get_storage.dart';
import 'package:isar/isar.dart';
import 'package:path_provider/path_provider.dart';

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
///   - quotes：record_id = 语录 id；kit_panels：record_id = 分类 id；
///   - timetable：整份课表作为一条记录，record_id = "default"；
///   - settings：record_id = 设置 key（白名单内的基础配置）。
///
/// 图片记录（Note.cabId = 8）：
///   - 云端记录里的 `text` 保存的是 R2 文件名（如 `1723456789_1.jpg`），不是本机绝对路径，
///     这样不同设备对同一条记录的差分结果一致，不会因路径不同反复触发「修改」；
///   - 本地 `Note.text` 仍然是本机绝对路径（界面用 `Image.file` 直接显示）；
///   - 图片文件通过 `/api/files/:name` 上传 / 下载到 Cloudflare R2，
///     服务端未绑定 R2（501 `R2_NOT_CONFIGURED`）时降级为只同步文件名，不影响文字同步。
class CloudAdapters {
  CloudAdapters._();

  static final GetStorage _box = GetStorage();

  // 本地存储 key（与各 Controller 中保持一致）
  static const String _kNoteMap = 'cloud_map_notes'; // 本地 Note.id -> 云端 record_id
  static const String _kMarathonMap = 'cloud_map_marathons';
  static const String _kHealthWeights = 'health_weights';
  static const String _kHealthExercises = 'health_exercises';
  static const String _kHealthDiets = 'health_diets';
  static const String _kQuotes = 'quotes_list';
  static const String _kKitPanels = 'kit_panels';
  static const String _kTimetable = 'timetable_v1';
  static const String _kRaceExtras = 'race_extras';

  // 图片附件相关
  static const String _kImagePaths = 'cloud_image_paths'; // R2 文件名 -> 本机图片路径
  static const String _kUploadedImages = 'cloud_uploaded_images'; // 已确认在云端的 R2 文件名
  static const String _imageDirName = 'note_images';

  /// 与 Worker 端 FILE_NAME_RE 保持一致：字母数字开头，只含字母数字 . _ -，总长 ≤ 128
  static final RegExp _fileNameRe = RegExp(r'^[A-Za-z0-9][A-Za-z0-9._-]{0,127}$');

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
    result[CloudConfig.colQuotes] =
        _collectList(_kQuotes, (e) => (e['id'] ?? '').toString());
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
    final imagePaths = <String, dynamic>{};
    for (final n in notes) {
      final rid = _remoteIdFor('${n.id}', map);
      final isImage = n.cabId == 8;
      // 图片记录：云端只保存 R2 文件名（跨设备一致），本地仍保留绝对路径
      final cloudText = isImage ? imageFileKey(n.text) : n.text;
      if (isImage && cloudText.isNotEmpty && n.text.isNotEmpty) {
        imagePaths[cloudText] = n.text;
      }
      out[rid] = <String, dynamic>{
        'text': cloudText,
        'createdTime': n.createdTime?.millisecondsSinceEpoch,
        'lastEditedTime': n.lastEditedTime?.millisecondsSinceEpoch,
        'cabId': n.cabId,
      };
    }
    await _box.write(_kNoteMap, map);
    await _writeMapIfChanged(_kImagePaths, imagePaths);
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
    var quotesChanged = false;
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
    for (final c in grouped[CloudConfig.colQuotes] ?? const <CloudChange>[]) {
      if (await _applyListItem(c, storageKey: _kQuotes, idField: 'id')) {
        quotesChanged = true;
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
    if (quotesChanged && Get.isRegistered<QuoteController>()) {
      Get.find<QuoteController>().reload();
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
    if (Get.isRegistered<QuoteController>()) {
      Get.find<QuoteController>().reload();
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

  /// 清空「整份文档型」集合（语录 / 清单 / 课表）的本地存储。
  /// 仅用于新设备登录已有账号时：先清掉本地默认种子，以云端数据为准。
  static Future<void> clearDocumentCollections() async {
    for (final key in <String>[_kQuotes, _kKitPanels, _kTimetable]) {
      await _box.remove(key);
    }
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
      _kQuotes,
      _kKitPanels,
      _kTimetable,
      _kRaceExtras,
      _kNoteMap,
      _kMarathonMap,
      _kImagePaths,
      _kUploadedImages,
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
    final rawText = (c.data['text'] ?? '').toString();
    final created = _msToDate(c.data['createdTime']);
    final edited = _msToDate(c.data['lastEditedTime']);
    final cabId = (c.data['cabId'] as num?)?.toInt() ?? 250;
    // 图片记录：云端 text 是 R2 文件名，写回本地时还原成本机绝对路径（必要时自动下载附件）
    final text = cabId == 8 && rawText.isNotEmpty
        ? await _ensureImageLocal(imageFileKey(rawText))
        : rawText;
    if (existing != null) {
      existing
        ..text = text
        ..createdTime = created
        ..lastEditedTime = edited
        ..cabId = cabId;
      await Database.isar.writeTxn(() => Database.isar.notes.put(existing));
    } else {
      final note = Note()
        ..text = text
        ..createdTime = created
        ..lastEditedTime = edited
        ..cabId = cabId;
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

  // ---------------- 通用列表集合（健康 / 语录 / 清单） ----------------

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

  // ---------------- 图片附件（Cloudflare R2） ----------------

  /// 本机图片路径 / 云端文件名 → R2 文件名（确定性、满足 Worker 校验规则、跨设备一致）。
  ///
  /// 正常情况下本机文件名形如 `1723456789_1.jpg`，直接返回去目录后的文件名；
  /// 遇到非常规字符（旧数据、content:// 路径等）时确定性地清洗成合法文件名，
  /// 保证同一份数据每次计算出的名字相同（否则影子状态比较会反复触发「修改」）。
  static String imageFileKey(String pathOrName) {
    if (pathOrName.isEmpty) return '';
    var name = pathOrName;
    final slash = name.lastIndexOf(RegExp(r'[/\\]'));
    if (slash >= 0) name = name.substring(slash + 1);
    final q = name.indexOf('?');
    if (q >= 0) name = name.substring(0, q);
    if (_fileNameRe.hasMatch(name) && !name.contains('..')) return name;
    var cleaned = name.replaceAll(RegExp(r'[^A-Za-z0-9._-]'), '_');
    cleaned = cleaned.replaceAll(RegExp(r'\.{2,}'), '_');
    if (cleaned.length > 128) cleaned = cleaned.substring(0, 128);
    if (cleaned.isEmpty || !RegExp(r'^[A-Za-z0-9]').hasMatch(cleaned)) {
      cleaned = 'img_$cleaned';
    }
    if (cleaned.length > 128) cleaned = cleaned.substring(0, 128);
    return cleaned;
  }

  /// 上传本地已有的图片附件（本地存在但尚未确认上传成功的文件）。
  ///
  /// 返回需要提示给用户的警告（如服务端未绑定 R2、单张超过 10MB）；
  /// 网络错误 / 401 等异常直接抛出，由同步引擎统一处理（失败重试 / 重新登录）。
  static Future<List<String>> uploadPendingImages(CloudApi api) async {
    final warnings = <String>[];
    final uploaded = _readRawMap(_kUploadedImages);
    final notes = await _imageNotes();
    var dirty = false;
    try {
      for (final n in notes) {
        final name = imageFileKey(n.text);
        if (name.isEmpty || uploaded.containsKey(name)) continue;
        final localPath = await _localPathForImage(name);
        final file = File(localPath);
        if (!await file.exists()) continue; // 本机没有文件（等待下载）
        final size = await file.length();
        if (size <= 0) continue;
        if (size > CloudConfig.maxImageBytes) {
          final mb = (CloudConfig.maxImageBytes / 1024 / 1024).round();
          warnings.add('图片 $name 超过 ${mb}MB，未上传');
          continue;
        }
        try {
          await api.uploadFile(
            name,
            await file.readAsBytes(),
            contentType: CloudConfig.imageContentType(name),
          );
          uploaded[name] = '${DateTime.now().millisecondsSinceEpoch}';
          dirty = true;
        } on CloudApiException catch (e) {
          if (e.code == 'R2_NOT_CONFIGURED') {
            warnings.add('服务端尚未绑定 R2 存储，图片文件暂未同步（文字记录已同步）');
            break;
          }
          if (e.statusCode == 413) {
            warnings.add('图片 $name 超过服务端大小限制，未上传');
            continue;
          }
          if (e.statusCode == 415) {
            warnings.add('图片 $name 格式不被服务端支持，未上传');
            continue;
          }
          rethrow;
        }
      }
    } finally {
      if (dirty) await _writeMapIfChanged(_kUploadedImages, uploaded);
    }
    return warnings;
  }

  /// 下载本机缺失的图片附件（含刚拉取的图片记录、之前下载失败的记录）。
  ///
  /// 下载成功后写入 `note_images/<name>` 并把 `Note.text` 更新为本机路径、刷新笔记列表；
  /// 云端也不存在（404）时跳过；R2 未绑定降级提示；网络错误抛出由同步引擎重试。
  static Future<List<String>> downloadMissingImages(CloudApi api) async {
    final warnings = <String>[];
    final notes = await _imageNotes();
    final paths = _readRawMap(_kImagePaths);
    final uploaded = _readRawMap(_kUploadedImages);
    var pathsDirty = false;
    var uploadedDirty = false;
    var notesDirty = false;
    try {
      for (final n in notes) {
        final name = imageFileKey(n.text);
        if (name.isEmpty) continue;
        final target = await _localPathForImage(name);
        final file = File(target);
        if (await file.exists() && await file.length() > 0) continue;
        final bytes = await api.downloadFile(name);
        if (bytes == null || bytes.isEmpty) continue; // 云端也没有该附件
        await file.parent.create(recursive: true);
        await file.writeAsBytes(bytes, flush: true);
        paths[name] = target;
        pathsDirty = true;
        uploaded[name] = '${DateTime.now().millisecondsSinceEpoch}';
        uploadedDirty = true;
        if (n.text != target) {
          n.text = target;
          await Database.isar.writeTxn(() => Database.isar.notes.put(n));
          notesDirty = true;
        }
      }
    } on CloudApiException catch (e) {
      if (e.code == 'R2_NOT_CONFIGURED') {
        warnings.add('服务端尚未绑定 R2 存储，图片文件暂未同步（文字记录已同步）');
      } else {
        rethrow;
      }
    } finally {
      if (pathsDirty) await _writeMapIfChanged(_kImagePaths, paths);
      if (uploadedDirty) await _writeMapIfChanged(_kUploadedImages, uploaded);
      if (notesDirty && Get.isRegistered<Database>()) {
        await Get.find<Database>().fetchNotes();
      }
    }
    return warnings;
  }

  /// 删除云端附件后清掉本地的「已上传」标记（如果之后还有同文件名的记录可重新上传）
  static Future<void> forgetUploadedImage(String name) async {
    if (name.isEmpty) return;
    final uploaded = _readRawMap(_kUploadedImages);
    if (uploaded.remove(name) != null) {
      await _writeMapIfChanged(_kUploadedImages, uploaded);
    }
  }

  /// 清理 R2 上不再被任何图片笔记引用的孤儿附件。
  ///
  /// 判定规则（保守）：
  ///   - 引用集合 = 本机当前所有图片笔记（`cabId = 8`）的 R2 文件名；调用方应先完成一次成功同步，
  ///     保证本机已拉全云端图片笔记，避免误删其它设备刚建好的图片；
  ///   - 只删除上传时间早于 `now - minAge` 的文件（宽限期，防止删除正在创建中的图片）；
  ///   - 上传时间未知（为 0）的文件不删；删除失败不影响其余文件，只记录失败数量。
  static Future<ImageCleanupResult> cleanupOrphanImages(
    CloudApi api, {
    Duration minAge = const Duration(hours: 24),
  }) async {
    final warnings = <String>[];
    final referenced = <String>{};
    for (final n in await _imageNotes()) {
      final name = imageFileKey(n.text);
      if (name.isNotEmpty) referenced.add(name);
    }
    final cutoff =
        DateTime.now().subtract(minAge).millisecondsSinceEpoch;
    var deleted = 0;
    var failed = 0;
    String? cursor;
    var pages = 0;
    try {
      do {
        pages++;
        final page = await api.listFiles(limit: 500, cursor: cursor);
        for (final f in page.files) {
          final name = f.name;
          if (name.isEmpty) continue;
          if (referenced.contains(name)) continue; // 仍被图片笔记引用
          if (f.uploadedAt <= 0 || f.uploadedAt > cutoff) continue; // 宽限期内 / 时间未知
          try {
            await api.deleteFile(name);
            await forgetUploadedImage(name);
            deleted++;
          } on CloudApiException catch (e) {
            if (e.code == 'R2_NOT_CONFIGURED') {
              warnings.add('服务端尚未绑定 R2 存储，无法清理云端附件');
              return ImageCleanupResult(
                deleted: deleted,
                failed: failed,
                warnings: warnings,
              );
            }
            if (e.isNetworkError || e.isUnauthorized) rethrow;
            failed++;
          }
        }
        cursor = page.hasMore ? page.nextCursor : null;
      } while (cursor != null && cursor.isNotEmpty && pages < 100);
    } on CloudApiException catch (e) {
      if (e.code == 'R2_NOT_CONFIGURED') {
        warnings.add('服务端尚未绑定 R2 存储，无法清理云端附件');
      } else {
        rethrow;
      }
    }
    if (failed > 0) {
      warnings.add('有 $failed 个云端附件删除失败，可稍后重试');
    }
    return ImageCleanupResult(
      deleted: deleted,
      failed: failed,
      warnings: warnings,
    );
  }

  static Future<List<Note>> _imageNotes() async {
    final notes = await Database.isar.notes.where().anyId().findAll();
    return notes.where((n) => n.cabId == 8).toList();
  }

  /// 把远端图片记录落到本机：本机已有文件直接用；否则尝试从 R2 下载并保存。
  /// 返回本机绝对路径（下载失败 / R2 未绑定时返回预期路径，界面会显示占位错误提示）。
  static Future<String> _ensureImageLocal(String name) async {
    final target = await _localPathForImage(name);
    final file = File(target);
    if (await file.exists() && await file.length() > 0) return target;
    final api = _apiOrNull();
    if (api == null) return target;
    try {
      final bytes = await api.downloadFile(name);
      if (bytes != null && bytes.isNotEmpty) {
        await file.parent.create(recursive: true);
        await file.writeAsBytes(bytes, flush: true);
        final paths = _readRawMap(_kImagePaths);
        paths[name] = target;
        await _writeMapIfChanged(_kImagePaths, paths);
        final uploaded = _readRawMap(_kUploadedImages);
        uploaded[name] = '${DateTime.now().millisecondsSinceEpoch}';
        await _writeMapIfChanged(_kUploadedImages, uploaded);
      }
    } on CloudApiException catch (e) {
      // R2 未绑定：降级为仅同步文件名；网络错误继续抛出，让同步进入退避重试
      if (e.code != 'R2_NOT_CONFIGURED') rethrow;
    }
    return target;
  }

  static CloudApi? _apiOrNull() {
    if (!Get.isRegistered<CloudAuthService>()) return null;
    return Get.find<CloudAuthService>().api;
  }

  static Future<String> _localPathForImage(String name) async {
    final paths = _readStringMap(_kImagePaths);
    final mapped = paths[name];
    if (mapped != null && mapped.isNotEmpty) return mapped;
    final root = await getApplicationDocumentsDirectory();
    return '${root.path}/$_imageDirName/$name';
  }

  // ---------------- 映射与类型辅助 ----------------

  static Map<String, String> _readStringMap(String key) {
    return _readRawMap(key).map((k, v) => MapEntry(k, v.toString()));
  }

  static Map<String, dynamic> _readRawMap(String key) {
    final raw = _box.read(key);
    final map = <String, dynamic>{};
    if (raw is Map) {
      raw.forEach((k, v) {
        map[k.toString()] = v;
      });
    }
    return map;
  }

  /// 只有内容变化时才写 GetStorage，避免每次同步都落盘
  static Future<void> _writeMapIfChanged(
    String key,
    Map<String, dynamic> next,
  ) async {
    final old = _readRawMap(key);
    if (old.length == next.length) {
      var same = true;
      for (final entry in next.entries) {
        if (old[entry.key]?.toString() != entry.value?.toString()) {
          same = false;
          break;
        }
      }
      if (same) return;
    }
    await _box.write(key, next);
  }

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
