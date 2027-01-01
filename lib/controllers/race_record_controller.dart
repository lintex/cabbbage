import 'package:cabbbage/controllers/race_extra_controller.dart';
import 'package:cabbbage/models/marathon.dart';
import 'package:cabbbage/models/race_extra.dart';
import 'package:cabbbage/models/race_record.dart';
import 'package:cabbbage/models/race_record_seed.dart';
import 'package:cabbbage/services/cloud/cloud_sync_service.dart';
import 'package:cabbbage/tools/tools.dart';
import 'package:get/get.dart';
import 'package:get_storage/get_storage.dart';

/// 比赛参赛记录控制器：本地 JSON 列表（GetStorage），可随云端同步。
///
/// - 首次没有本地数据时写入用户表格里的 66 场种子记录；
/// - 列表始终按比赛日期倒序排列（最新比赛排在最上面），同一天按场次倒序；
/// - 「马拉松比赛助手」里标记为「已完赛」的赛事会自动追加到这里（按赛事名称 + 日期去重）。
class RaceRecordController extends GetxController {
  final GetStorage _box = GetStorage();
  static const String storageKey = 'race_records';

  /// 记住的跑鞋名称（添加一次，以后在编辑页直接单选）。
  static const String shoesStorageKey = 'race_shoes';

  final RxList<RaceRecord> records = <RaceRecord>[].obs;

  /// 用户添加过 / 用过的跑鞋记忆列表（最近添加的在最前面）。
  final RxList<String> shoeOptions = <String>[].obs;

  @override
  void onInit() {
    super.onInit();
    _load();
  }

  /// 重新从 GetStorage 读取（云端同步写回本地后调用）。
  void reload() {
    _load();
  }

  static int _compare(RaceRecord a, RaceRecord b) {
    // 最新比赛排最上面：先按比赛日期倒序，日期相同按场次倒序，再按 id 兜底
    final d = b.date.compareTo(a.date);
    if (d != 0) return d;
    final n = b.no.compareTo(a.no);
    if (n != 0) return n;
    return b.id.compareTo(a.id);
  }

  void _load() {
    _loadShoes();
    final raw = _box.read(storageKey);
    if (raw == null) {
      _applySeed();
      return;
    }
    final list = <RaceRecord>[];
    if (raw is List) {
      for (final e in raw) {
        if (e is Map) {
          final r = RaceRecord.fromJson(Map<String, dynamic>.from(e));
          if (r.id.isNotEmpty) list.add(r);
        }
      }
    }
    list.sort(_compare);
    records.assignAll(list);
  }

  void _loadShoes() {
    final raw = _box.read(shoesStorageKey);
    final list = <String>[];
    if (raw is List) {
      for (final e in raw) {
        final s = e.toString().trim();
        if (s.isNotEmpty && !list.contains(s)) list.add(s);
      }
    }
    shoeOptions.assignAll(list);
  }

  /// 跑鞋全部可选项：记住的跑鞋 + 历史参赛记录里用过的跑鞋（去重）。
  List<String> get allShoeOptions {
    final list = <String>[];
    void add(String s) {
      final v = s.trim();
      if (v.isNotEmpty && !list.contains(v)) list.add(v);
    }

    for (final s in shoeOptions) {
      add(s);
    }
    for (final r in records) {
      add(r.shoes);
    }
    return list;
  }

  /// 记住一个跑鞋名称：添加一次后，以后在参赛记录编辑页直接单选。
  void rememberShoe(String name) {
    final v = name.trim();
    if (v.isEmpty) return;
    // 已记住的保留原位，不重复添加
    if (shoeOptions.contains(v)) return;
    shoeOptions.insert(0, v);
    _box.write(shoesStorageKey, shoeOptions.toList());
  }

  void _applySeed() {
    final list = <RaceRecord>[];
    for (final e in raceRecordSeedJson()) {
      final r = RaceRecord.fromJson(Map<String, dynamic>.from(e));
      if (r.id.isNotEmpty) list.add(r);
    }
    list.sort(_compare);
    records.assignAll(list);
    _persist();
  }

  void _persist() {
    records.sort(_compare);
    _box.write(storageKey, records.map((e) => e.toJson()).toList());
    notifyCloudLocalChanged();
  }

  /// 下一场比赛的序号（当前最大序号 + 1）。
  int get nextNo {
    var maxNo = 0;
    for (final r in records) {
      if (r.no > maxNo) maxNo = r.no;
    }
    return maxNo + 1;
  }

  RaceRecord? byId(String id) {
    for (final r in records) {
      if (r.id == id) return r;
    }
    return null;
  }

  void upsertRecord(RaceRecord record) {
    final index = records.indexWhere((r) => r.id == record.id);
    if (index >= 0) {
      records[index] = record;
    } else {
      records.add(record);
    }
    // 记录里填过的跑鞋自动记住，下次直接单选
    rememberShoe(record.shoes);
    _persist();
    records.refresh();
  }

  void deleteRecord(String id) {
    records.removeWhere((r) => r.id == id);
    _persist();
    records.refresh();
  }

  // ------------------------------------------------------------ 比赛助手自动添加

  /// 把比赛助手里的「比赛类型」映射为参赛记录的「比赛项目」（单选）。
  static String projectForMarathon(Marathon m, RaceExtra ex) {
    switch (ex.events.trim()) {
      case '马拉松':
        return '全马';
      case '半程马拉松':
        return '半马';
      case '健康跑':
        return '健康跑';
      case '越野赛':
        return '越野跑';
      case '其他':
        return '其他';
    }
    // 旧数据没有保存比赛类型时，按赛事名称做保守推断
    final name = m.name;
    if (name.contains('半程') || name.contains('半马')) return '半马';
    if (name.contains('越野')) return '越野跑';
    if (name.contains('铁人三项')) return '铁人三项';
    if (name.contains('10公里') || name.contains('十公里')) return '10公里';
    if (name.contains('健康跑')) return '健康跑';
    if (name.contains('马拉松')) return '全马';
    return '';
  }

  /// 从比赛助手带入的赛事类型（多选）：越野跑 / 铁人三项。
  static List<String> typesForMarathon(Marathon m, RaceExtra ex) {
    final types = <String>[];
    final name = m.name;
    if (ex.events.trim() == '越野赛' || name.contains('越野')) {
      types.add('越野跑');
    }
    if (name.contains('铁人三项')) {
      types.add('铁人三项');
    }
    return types;
  }

  RaceRecord? _recordFromMarathon(
    Marathon m,
    RaceExtra ex, {
    required int no,
    required List<RaceRecord> existing,
    DateTime? now,
  }) {
    final name = m.name.trim();
    if (name.isEmpty) return null;
    final time = m.time;
    final d = time ?? now ?? DateTime.now();
    final dateKey = Tools.fmtYMD(d);
    // 同一场比赛（赛事名称相同，且日期同一天 / 未设置时间）已经存在时不重复添加
    final duplicated = existing.any((r) =>
        r.name.trim() == name && (time == null || r.date == dateKey));
    if (duplicated) return null;

    return RaceRecord(
      id: Tools.newId(),
      no: no,
      name: name,
      date: dateKey,
      startTime: time == null
          ? ''
          : '${Tools.pad2(time.hour)}:${Tools.pad2(time.minute)}',
      event: projectForMarathon(m, ex),
      bib: (m.bibNumber ?? '').trim(),
      start: (m.start ?? '').trim(),
      finish: (m.finish ?? '').trim(),
      hotel: (m.hotel ?? '').trim(),
      packet: (m.packet ?? '').trim(),
      raceTypes: typesForMarathon(m, ex),
    );
  }

  /// 把单场比赛（比赛助手中刚标记为已完赛）添加到参赛记录；
  /// 已存在同名称同日期记录时返回 null。
  RaceRecord? addFromMarathon(Marathon m, RaceExtra ex, {DateTime? now}) {
    final record = _recordFromMarathon(
      m,
      ex,
      no: nextNo,
      existing: records,
      now: now,
    );
    if (record == null) return null;
    records.add(record);
    _persist();
    records.refresh();
    return record;
  }

  /// 兜底同步：把比赛助手里所有状态为「已完赛」但还没进入参赛记录的赛事补进来。
  /// 返回本次新增的条数。
  int syncCompletedMarathons(
      Iterable<Marathon> marathons, RaceExtraController extraCtrl) {
    final existing = records.toList();
    final added = <RaceRecord>[];
    var no = nextNo;
    for (final m in marathons) {
      if (extraCtrl.statusOf(m) != '已完赛') continue;
      final record = _recordFromMarathon(
        m,
        extraCtrl.effectiveExtra(m),
        no: no,
        existing: existing,
      );
      if (record != null) {
        added.add(record);
        existing.add(record);
        no++;
      }
    }
    if (added.isEmpty) return 0;
    records.assignAll(existing..sort(_compare));
    _persist();
    return added.length;
  }
}