import 'package:cabbbage/models/sex_life_models.dart';
import 'package:cabbbage/services/cloud/cloud_sync_service.dart';
import 'package:cabbbage/tools/tools.dart';
import 'package:get/get.dart';
import 'package:get_storage/get_storage.dart';

/// 性生活记录与月经周期控制器（GetStorage 本地 JSON 列表）。
class SexLifeController extends GetxController {
  final GetStorage _box = GetStorage();

  static const String _kRecords = 'sex_records';
  static const String _kPeriods = 'sex_periods';

  final RxList<SexRecord> records = <SexRecord>[].obs;
  final RxList<PeriodRecord> periods = <PeriodRecord>[].obs;

  @override
  void onInit() {
    super.onInit();
    _loadRecords();
    _loadPeriods();
  }

  /// 云端同步写回本地后刷新内存数据。
  void reload() {
    _loadRecords();
    _loadPeriods();
  }

  // ---------------- 性生活记录 ----------------

  void _loadRecords() {
    final raw = _box.read(_kRecords);
    final list = <SexRecord>[];
    if (raw is List) {
      for (final e in raw) {
        if (e is Map) {
          final r = SexRecord.fromJson(Map<String, dynamic>.from(e));
          if (r.id.isNotEmpty && r.dateKey.isNotEmpty) list.add(r);
        }
      }
    }
    list.sort((a, b) => a.time.compareTo(b.time));
    records.assignAll(list);
  }

  void _saveRecords() {
    records.sort((a, b) => a.time.compareTo(b.time));
    _box.write(_kRecords, records.map((e) => e.toJson()).toList());
    notifyCloudLocalChanged();
  }

  List<SexRecord> recordsOn(String date) {
    final list = records.where((r) => r.dateKey == date).toList();
    list.sort((a, b) => b.time.compareTo(a.time));
    return list;
  }

  void upsertRecord(SexRecord record) {
    final index = records.indexWhere((r) => r.id == record.id);
    if (index >= 0) {
      records[index] = record;
    } else {
      records.add(record);
    }
    _saveRecords();
    records.refresh();
  }

  void deleteRecord(String id) {
    records.removeWhere((r) => r.id == id);
    _saveRecords();
  }

  // ---------------- 月经周期 ----------------

  void _loadPeriods() {
    final raw = _box.read(_kPeriods);
    final list = <PeriodRecord>[];
    if (raw is List) {
      for (final e in raw) {
        if (e is Map) {
          final p = PeriodRecord.fromJson(Map<String, dynamic>.from(e));
          if (p.id.isNotEmpty && p.startDate.isNotEmpty) list.add(p);
        }
      }
    }
    list.sort((a, b) => a.startDate.compareTo(b.startDate));
    periods.assignAll(list);
  }

  void _savePeriods() {
    periods.sort((a, b) => a.startDate.compareTo(b.startDate));
    _box.write(_kPeriods, periods.map((e) => e.toJson()).toList());
    notifyCloudLocalChanged();
  }

  /// 按开始日期倒序，用于月经记录列表展示。
  List<PeriodRecord> get periodsNewestFirst {
    final list = periods.toList();
    list.sort((a, b) => b.startDate.compareTo(a.startDate));
    return list;
  }

  void upsertPeriod(PeriodRecord period) {
    final index = periods.indexWhere((p) => p.id == period.id);
    if (index >= 0) {
      periods[index] = period;
    } else {
      periods.add(period);
    }
    _savePeriods();
    periods.refresh();
  }

  void deletePeriod(String id) {
    periods.removeWhere((p) => p.id == id);
    _savePeriods();
  }

  bool isPeriodDay(String date) {
    for (final p in periods) {
      final start = p.startDate;
      var end = p.endDate.isEmpty ? p.startDate : p.endDate;
      if (end.compareTo(start) < 0) end = start;
      if (date.compareTo(start) >= 0 && date.compareTo(end) <= 0) {
        return true;
      }
    }
    return false;
  }

  DateTime? _dateOnly(String value) {
    if (value.length < 10) return null;
    final d = DateTime.tryParse(value.substring(0, 10));
    if (d == null) return null;
    return DateTime(d.year, d.month, d.day);
  }

  /// 根据已有月经记录估算平均周期天数，默认 28 天（只采纳 21-35 天内的间隔）。
  int get averageCycleDays {
    final starts = <DateTime>[];
    for (final p in periods) {
      final d = _dateOnly(p.startDate);
      if (d != null) starts.add(d);
    }
    starts.sort();
    final diffs = <int>[];
    for (var i = 1; i < starts.length; i++) {
      final diff = starts[i].difference(starts[i - 1]).inDays;
      if (diff >= 21 && diff <= 35) diffs.add(diff);
    }
    if (diffs.isEmpty) return 28;
    final avg = diffs.reduce((a, b) => a + b) / diffs.length;
    return avg.round().clamp(21, 35).toInt();
  }

  /// 根据最近一次月经开始日期 + 平均周期，推算下一次排卵日与易孕窗口。
  ///
  /// 排卵日按「下次月经前 14 天」估算，易孕期为排卵日前 5 天到后 1 天。
  CyclePrediction? get prediction {
    if (periods.isEmpty) return null;
    final starts = <DateTime>[];
    for (final p in periods) {
      final d = _dateOnly(p.startDate);
      if (d != null) starts.add(d);
    }
    if (starts.isEmpty) return null;
    starts.sort();
    final cycle = averageCycleDays;
    var next = starts.last.add(Duration(days: cycle));
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    // 如果最近一次记录已经过去很久，向后顺延到下一次尚未到来的周期
    var guard = 0;
    while (next.isBefore(today) && guard < 500) {
      next = next.add(Duration(days: cycle));
      guard++;
    }
    final ovulation = next.subtract(const Duration(days: 14));
    return CyclePrediction(
      cycleDays: cycle,
      nextPeriodStart: next,
      ovulationDate: ovulation,
      fertileStart: ovulation.subtract(const Duration(days: 5)),
      fertileEnd: ovulation.add(const Duration(days: 1)),
    );
  }

  bool isOvulationDay(String date) {
    final p = prediction;
    if (p == null) return false;
    return Tools.fmtYMD(p.ovulationDate) == date;
  }

  bool isFertileDay(String date) {
    final p = prediction;
    if (p == null) return false;
    final start = Tools.fmtYMD(p.fertileStart);
    final end = Tools.fmtYMD(p.fertileEnd);
    return date.compareTo(start) >= 0 && date.compareTo(end) <= 0;
  }
}