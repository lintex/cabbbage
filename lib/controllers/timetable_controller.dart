import 'package:cabbbage/models/timetable_models.dart';
import 'package:get/get.dart';
import 'package:get_storage/get_storage.dart';

/// 可编辑周课表（周一~周五，默认 8 节，可编辑节次时间与单元格内容）。
class TimetableController extends GetxController {
  final GetStorage _box = GetStorage();
  static const String _key = 'timetable_v1';

  static const List<String> _defaultDays = ['周一', '周二', '周三', '周四', '周五'];
  static const List<String> _defaultTimes = [
    '08:00-08:45',
    '08:55-09:40',
    '10:00-10:45',
    '10:55-11:40',
    '14:00-14:45',
    '14:55-15:40',
    '15:50-16:35',
    '16:45-17:30',
  ];

  final RxList<String> days = <String>[].obs;
  final RxList<TimetablePeriod> periods = <TimetablePeriod>[].obs;
  final RxMap<String, TimetableCell> cells = <String, TimetableCell>{}.obs;

  @override
  void onInit() {
    super.onInit();
    _load();
  }

  /// 重新从 GetStorage 读取（云端同步写回本地后调用；存储为空时会恢复默认课表）
  void reload() {
    _load();
  }

  String cellKey(int periodIndex, int dayIndex) => '${periodIndex}_$dayIndex';

  void _load() {
    final raw = _box.read(_key);
    if (raw is Map) {
      final d = <String>[];
      final rawDays = raw['days'];
      if (rawDays is List && rawDays.isNotEmpty) {
        for (final x in rawDays) {
          d.add(x.toString());
        }
      }
      if (d.isNotEmpty) {
        days.assignAll(d);
      } else {
        days.assignAll(_defaultDays);
      }

      final p = <TimetablePeriod>[];
      final rawPeriods = raw['periods'];
      if (rawPeriods is List) {
        for (final x in rawPeriods) {
          if (x is Map) {
            p.add(TimetablePeriod.fromJson(Map<String, dynamic>.from(x)));
          }
        }
      }
      if (p.isNotEmpty) {
        periods.assignAll(p);
      } else {
        _fillDefaultPeriods();
      }

      final c = <String, TimetableCell>{};
      final rawCells = raw['cells'];
      if (rawCells is Map) {
        rawCells.forEach((key, value) {
          if (value is Map) {
            c[key.toString()] =
                TimetableCell.fromJson(Map<String, dynamic>.from(value));
          }
        });
      }
      cells.assignAll(c);
      return;
    }
    days.assignAll(_defaultDays);
    _fillDefaultPeriods();
    cells.assignAll(<String, TimetableCell>{});
    _persist();
  }

  void _fillDefaultPeriods() {
    final list = <TimetablePeriod>[];
    for (var i = 0; i < _defaultTimes.length; i++) {
      list.add(TimetablePeriod(label: '${i + 1}', time: _defaultTimes[i]));
    }
    periods.assignAll(list);
  }

  void _persist() {
    _box.write(_key, {
      'days': days.toList(),
      'periods': periods.map((e) => e.toJson()).toList(),
      'cells': cells.map((k, v) => MapEntry(k, v.toJson())),
    });
  }

  TimetableCell? cellAt(int periodIndex, int dayIndex) {
    return cells[cellKey(periodIndex, dayIndex)];
  }

  void setCell(int periodIndex, int dayIndex, TimetableCell cell) {
    final next = Map<String, TimetableCell>.from(cells);
    final key = cellKey(periodIndex, dayIndex);
    if (cell.isEmpty) {
      next.remove(key);
    } else {
      next[key] = cell;
    }
    cells.assignAll(next);
    _persist();
  }

  void clearCell(int periodIndex, int dayIndex) {
    final next = Map<String, TimetableCell>.from(cells);
    next.remove(cellKey(periodIndex, dayIndex));
    cells.assignAll(next);
    _persist();
  }

  void updatePeriodTime(int periodIndex, String time) {
    if (periodIndex < 0 || periodIndex >= periods.length) return;
    final next = periods.toList();
    next[periodIndex] = TimetablePeriod(
      label: next[periodIndex].label,
      time: time,
    );
    periods.assignAll(next);
    _persist();
  }

  /// 解析 "HH:mm-HH:mm" 为当天的分钟范围；格式非法返回 null。
  static List<int>? parseRangeMinutes(String time) {
    final parts = time.split('-');
    if (parts.length != 2) return null;
    final start = parseHm(parts[0]);
    final end = parseHm(parts[1]);
    if (start == null || end == null) return null;
    return [start, end];
  }

  static int? parseHm(String hm) {
    final p = hm.trim().split(':');
    if (p.length != 2) return null;
    final h = int.tryParse(p[0]);
    final m = int.tryParse(p[1]);
    if (h == null || m == null) return null;
    if (h < 0 || h > 23 || m < 0 || m > 59) return null;
    return h * 60 + m;
  }
}
