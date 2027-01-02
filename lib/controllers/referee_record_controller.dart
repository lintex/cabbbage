import 'package:cabbbage/controllers/race_record_controller.dart';
import 'package:cabbbage/models/marathon.dart';
import 'package:cabbbage/models/race_extra.dart';
import 'package:cabbbage/models/referee_record.dart';
import 'package:cabbbage/services/cloud/cloud_sync_service.dart';
import 'package:cabbbage/tools/tools.dart';
import 'package:get/get.dart';
import 'package:get_storage/get_storage.dart';

/// 执裁记录控制器：本地 JSON 列表（GetStorage），可随云端同步。
///
/// 列表始终按比赛日期倒序排列（最新赛事排在最上面），同一天按序号倒序。
class RefereeRecordController extends GetxController {
  final GetStorage _box = GetStorage();
  static const String storageKey = 'referee_records';

  final RxList<RefereeRecord> records = <RefereeRecord>[].obs;

  @override
  void onInit() {
    super.onInit();
    _load();
  }

  /// 重新从 GetStorage 读取（云端同步写回本地后调用）。
  void reload() {
    _load();
  }

  static int _compare(RefereeRecord a, RefereeRecord b) {
    final d = b.date.compareTo(a.date);
    if (d != 0) return d;
    final n = b.no.compareTo(a.no);
    if (n != 0) return n;
    return b.id.compareTo(a.id);
  }

  void _load() {
    final raw = _box.read(storageKey);
    if (raw == null) {
      records.assignAll(const <RefereeRecord>[]);
      return;
    }
    final list = <RefereeRecord>[];
    if (raw is List) {
      for (final e in raw) {
        if (e is Map) {
          final r = RefereeRecord.fromJson(Map<String, dynamic>.from(e));
          if (r.id.isNotEmpty) list.add(r);
        }
      }
    }
    list.sort(_compare);
    records.assignAll(list);
  }

  void _persist() {
    records.sort(_compare);
    _box.write(storageKey, records.map((e) => e.toJson()).toList());
    notifyCloudLocalChanged();
  }

  /// 下一场执裁的序号（当前最大序号 + 1）。
  int get nextNo {
    var maxNo = 0;
    for (final r in records) {
      if (r.no > maxNo) maxNo = r.no;
    }
    return maxNo + 1;
  }

  RefereeRecord? byId(String id) {
    for (final r in records) {
      if (r.id == id) return r;
    }
    return null;
  }

  void upsertRecord(RefereeRecord record) {
    final index = records.indexWhere((r) => r.id == record.id);
    if (index >= 0) {
      records[index] = record;
    } else {
      records.add(record);
    }
    _persist();
    records.refresh();
  }

  void deleteRecord(String id) {
    records.removeWhere((r) => r.id == id);
    _persist();
    records.refresh();
  }

  // ------------------------------------------------------------ 比赛助手添加执裁记录

  /// 用比赛助手里的赛事数据生成执裁记录（只取赛事基本信息）：
  /// 赛事名称、比赛日期、起跑时间、比赛项目、赛事类型（越野跑 / 铁人三项）。
  /// 同一场赛事（赛事名称相同，且日期同一天 / 未设置时间）已存在时返回 null。
  RefereeRecord? addFromMarathon(Marathon m, RaceExtra ex, {DateTime? now}) {
    final name = m.name.trim();
    if (name.isEmpty) return null;
    final time = m.time;
    final d = time ?? now ?? DateTime.now();
    final dateKey = Tools.fmtYMD(d);
    final duplicated = records.any((r) =>
        r.name.trim() == name && (time == null || r.date == dateKey));
    if (duplicated) return null;

    final record = RefereeRecord(
      id: Tools.newId(),
      no: nextNo,
      name: name,
      date: dateKey,
      startTime: time == null
          ? ''
          : '${Tools.pad2(time.hour)}:${Tools.pad2(time.minute)}',
      event: RaceRecordController.projectForMarathon(m, ex),
      raceTypes: RaceRecordController.typesForMarathon(m, ex),
    );
    records.add(record);
    _persist();
    records.refresh();
    return record;
  }
}
