import 'package:cabbbage/models/timetable_models.dart';
import 'package:cabbbage/services/cloud/cloud_sync_service.dart';
import 'package:get/get.dart';
import 'package:get_storage/get_storage.dart';

/// 可编辑周课表：
/// - 支持 1~14 节/天，周一到周日任意勾选显示（隐藏的星期与超出节次的课程仍保留）
/// - 第 1~4 节为上午，第 5 节起为下午；第 4、5 节之间展示午休行
/// - 单元格 key 为「节次下标_星期下标」（周一=0 ... 周日=6）
/// - 修改课节时间：上课时间调整后下课时间默认 +45 分钟；
///   同一上午/下午内，后续课节按 10 分钟课间自动顺延且不与前一节重叠
class TimetableController extends GetxController {
  final GetStorage _box = GetStorage();
  static const String _key = 'timetable_v1';

  static const int minPeriodCount = 1;
  static const int maxPeriodCount = 14;
  static const int morningPeriodCount = 4;
  static const int defaultClassMinutes = 45;
  static const int breakMinutes = 10;
  static const int dayEndMinutes = 23 * 60 + 59;

  static const List<String> allDayNames = [
    '周一',
    '周二',
    '周三',
    '周四',
    '周五',
    '周六',
    '周日',
  ];
  static const List<String> _defaultDays = ['周一', '周二', '周三', '周四', '周五'];
  static const List<int> _defaultVisibleDays = [0, 1, 2, 3, 4];
  static const List<String> _defaultTimes = [
    '08:00-08:45',
    '08:55-09:40',
    '09:50-10:35',
    '10:45-11:30',
    '14:00-14:45',
    '14:55-15:40',
    '15:50-16:35',
    '16:45-17:30',
  ];

  /// 当前显示的星期名称（与 [visibleDays] 同步，保留供导出/旧代码使用）。
  final RxList<String> days = <String>[].obs;

  /// 当前显示哪些星期：0=周一 ... 6=周日，升序排列。
  final RxList<int> visibleDays = <int>[0, 1, 2, 3, 4].obs;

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

  String cellKey(int periodIndex, int weekdayIndex) =>
      '${periodIndex}_$weekdayIndex';

  String dayName(int weekdayIndex) =>
      weekdayIndex >= 0 && weekdayIndex < allDayNames.length
          ? allDayNames[weekdayIndex]
          : '';

  bool get hasLunchRow => periods.length > morningPeriodCount;

  /// 设置页/顶部概览用的星期摘要，如「周一至周五」「全周」「周一、周三、周五」。
  String get visibleDaysLabel {
    final list = visibleDays.toList()..sort();
    if (list.isEmpty) return '未选择';
    if (list.length == allDayNames.length) return '全周';
    if (list.length == 5 && list.every((e) => e < 5)) return '周一至周五';
    if (list.length == 2 && list[0] == 5 && list[1] == 6) return '周末';
    if (list.length >= 3) {
      var contiguous = true;
      for (var i = 0; i < list.length; i++) {
        if (list[i] != list.first + i) {
          contiguous = false;
          break;
        }
      }
      if (contiguous) {
        return '${allDayNames[list.first]}至${allDayNames[list.last]}';
      }
    }
    return list.map((i) => allDayNames[i]).join('、');
  }

  static int? weekdayIndexFromName(String name) {
    final s = name.trim();
    final idx = allDayNames.indexOf(s);
    if (idx >= 0) return idx;
    const alt = [
      '星期一',
      '星期二',
      '星期三',
      '星期四',
      '星期五',
      '星期六',
      '星期日',
      '星期天',
    ];
    final altIdx = alt.indexOf(s);
    if (altIdx < 0) return null;
    return altIdx >= 7 ? 6 : altIdx;
  }

  void _load() {
    final raw = _box.read(_key);
    if (raw is Map) {
      final hasNewFormat = raw['visibleDays'] is List;
      final oldDayNames = <String>[];
      final rawDays = raw['days'];
      if (rawDays is List) {
        for (final x in rawDays) {
          final s = x.toString().trim();
          if (s.isNotEmpty) oldDayNames.add(s);
        }
      }

      final selected = <int>[];
      if (hasNewFormat) {
        for (final x in raw['visibleDays'] as List) {
          final v = x is int ? x : int.tryParse(x.toString());
          if (v != null && v >= 0 && v < allDayNames.length) {
            selected.add(v);
          }
        }
      } else {
        final source = oldDayNames.isNotEmpty ? oldDayNames : _defaultDays;
        for (final name in source) {
          final v = weekdayIndexFromName(name);
          if (v != null) selected.add(v);
        }
      }
      final uniqueSorted = selected.toSet().toList()..sort();
      visibleDays.assignAll(
        uniqueSorted.isNotEmpty ? uniqueSorted : _defaultVisibleDays,
      );
      _syncDayNames();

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
          if (value is! Map) return;
          final rawKey = key.toString();
          final migratedKey =
              hasNewFormat ? rawKey : _migrateCellKey(rawKey, oldDayNames);
          if (migratedKey == null) return;
          c[migratedKey] =
              TimetableCell.fromJson(Map<String, dynamic>.from(value));
        });
      }
      cells.assignAll(c);

      // 旧数据（没有 visibleDays）写回新结构，单元格已迁移为按星期下标存储。
      if (!hasNewFormat) _persist();
      return;
    }
    _resetDefaults();
  }

  /// 旧版单元格 key 使用「当前显示列表里的下标」；迁移为真实星期下标（周一=0...周日=6）。
  String? _migrateCellKey(String key, List<String> oldDayNames) {
    final parts = key.split('_');
    if (parts.length != 2) return null;
    final periodIndex = int.tryParse(parts[0]);
    final oldDayIndex = int.tryParse(parts[1]);
    if (periodIndex == null || oldDayIndex == null) return null;
    int? weekday;
    if (oldDayIndex >= 0 && oldDayIndex < oldDayNames.length) {
      weekday = weekdayIndexFromName(oldDayNames[oldDayIndex]);
    }
    weekday ??= (oldDayIndex >= 0 && oldDayIndex < allDayNames.length)
        ? oldDayIndex
        : null;
    if (weekday == null) return null;
    return '${periodIndex}_$weekday';
  }

  void _resetDefaults() {
    visibleDays.assignAll(_defaultVisibleDays);
    _syncDayNames();
    _fillDefaultPeriods();
    cells.assignAll(<String, TimetableCell>{});
    _persist();
  }

  void _syncDayNames() {
    days.assignAll(visibleDays.map(dayName));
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
      'visibleDays': visibleDays.toList(),
      'days': days.toList(),
      'periods': periods.map((e) => e.toJson()).toList(),
      'cells': cells.map((k, v) => MapEntry(k, v.toJson())),
    });
    notifyCloudLocalChanged();
  }

  TimetableCell? cellAt(int periodIndex, int weekdayIndex) {
    return cells[cellKey(periodIndex, weekdayIndex)];
  }

  void setCell(int periodIndex, int weekdayIndex, TimetableCell cell) {
    final next = Map<String, TimetableCell>.from(cells);
    final key = cellKey(periodIndex, weekdayIndex);
    if (cell.isEmpty) {
      next.remove(key);
    } else {
      next[key] = cell;
    }
    cells.assignAll(next);
    _persist();
  }

  void clearCell(int periodIndex, int weekdayIndex) {
    final next = Map<String, TimetableCell>.from(cells);
    next.remove(cellKey(periodIndex, weekdayIndex));
    cells.assignAll(next);
    _persist();
  }

  // ---------------- 课节数与显示星期 ----------------

  /// 设置每天课节数（1~14 节）。减少课节不删除已填课程，再次增加时恢复显示。
  void setPeriodCount(int count) {
    final target = count.clamp(minPeriodCount, maxPeriodCount).toInt();
    if (target == periods.length) return;
    final next = periods.toList();
    if (target < next.length) {
      next.removeRange(target, next.length);
    } else {
      while (next.length < target) {
        final index = next.length;
        next.add(_makePeriod(index, next.isEmpty ? null : next.last));
      }
    }
    periods.assignAll(next);
    _persist();
  }

  /// 切换某个星期是否显示；至少保留一天，尝试取消最后一天时返回 false。
  bool toggleVisibleDay(int weekdayIndex) {
    if (weekdayIndex < 0 || weekdayIndex >= allDayNames.length) return false;
    final next = visibleDays.toList();
    if (next.contains(weekdayIndex)) {
      if (next.length <= 1) return false;
      next.remove(weekdayIndex);
    } else {
      next.add(weekdayIndex);
    }
    next.sort();
    visibleDays.assignAll(next);
    _syncDayNames();
    _persist();
    return true;
  }

  /// 批量设置显示星期（至少一天，自动去重升序）。
  void setVisibleDays(Iterable<int> weekdays) {
    final next = weekdays
        .where((e) => e >= 0 && e < allDayNames.length)
        .toSet()
        .toList()
      ..sort();
    if (next.isEmpty) return;
    visibleDays.assignAll(next);
    _syncDayNames();
    _persist();
  }

  /// 新增课节时的时间：优先接在上一节之后（10 分钟课间、45 分钟课时）；
  /// 第 5 节（下午第一节）优先 14:00 开始；没有空间时留空由用户手动设置。
  TimetablePeriod _makePeriod(int index, TimetablePeriod? previous) {
    final label = '${index + 1}';
    int? start;
    if (previous != null) {
      final prev = parseRangeMinutes(previous.time);
      if (prev != null && prev[1] > prev[0]) {
        final minStart = prev[1] + breakMinutes;
        if (index == morningPeriodCount) {
          const afternoonStart = 14 * 60;
          start = afternoonStart >= minStart ? afternoonStart : minStart;
        } else {
          start = minStart;
        }
      }
    }
    if (start == null && index < _defaultTimes.length) {
      return TimetablePeriod(label: label, time: _defaultTimes[index]);
    }
    start ??= index >= morningPeriodCount
        ? 14 * 60 +
            (index - morningPeriodCount) * (defaultClassMinutes + breakMinutes)
        : 8 * 60 + index * (defaultClassMinutes + breakMinutes);
    if (start < 0 || start + defaultClassMinutes > dayEndMinutes) {
      return TimetablePeriod(label: label);
    }
    return TimetablePeriod(
      label: label,
      time: formatRange(start, start + defaultClassMinutes),
    );
  }

  // ---------------- 节次时间与自动顺延 ----------------

  /// 上课时间调整后的默认下课时间（+45 分钟）；超出当天范围返回 null。
  static int? suggestedEndForStart(int startMinutes) {
    if (startMinutes < 0 || startMinutes > dayEndMinutes) return null;
    final end = startMinutes + defaultClassMinutes;
    return end <= dayEndMinutes ? end : null;
  }

  /// 打开时间编辑面板时的初始时间范围（旧数据缺失/非法时给出合理默认值）。
  List<int> initialRangeForPeriod(int periodIndex) {
    if (periodIndex < 0 || periodIndex >= periods.length) {
      return [8 * 60, 8 * 60 + defaultClassMinutes];
    }
    final existing = parseRangeMinutes(periods[periodIndex].time);
    if (existing != null && existing[1] > existing[0]) return existing;
    if (periodIndex > 0) {
      final prev = parseRangeMinutes(periods[periodIndex - 1].time);
      if (prev != null && prev[1] > prev[0]) {
        final minStart = prev[1] + breakMinutes;
        final start = periodIndex == morningPeriodCount
            ? (14 * 60 >= minStart ? 14 * 60 : minStart)
            : minStart;
        if (start + defaultClassMinutes <= dayEndMinutes) {
          return [start, start + defaultClassMinutes];
        }
      }
    }
    if (periodIndex < _defaultTimes.length) {
      final r = parseRangeMinutes(_defaultTimes[periodIndex]);
      if (r != null) return r;
    }
    final base = periodIndex >= morningPeriodCount
        ? 14 * 60 +
            (periodIndex - morningPeriodCount) *
                (defaultClassMinutes + breakMinutes)
        : 8 * 60 + periodIndex * (defaultClassMinutes + breakMinutes);
    final start = base.clamp(0, dayEndMinutes - defaultClassMinutes).toInt();
    return [start, start + defaultClassMinutes];
  }

  /// 同一上午/下午内排在当前课节之后的课节下标。
  List<int> followingIndexesInSameHalfDay(int periodIndex) {
    final out = <int>[];
    if (periodIndex < 0 || periodIndex >= periods.length) return out;
    for (var j = periodIndex + 1;
        j < periods.length && sameHalfDay(periodIndex, j);
        j++) {
      out.add(j);
    }
    return out;
  }

  static bool isMorning(int periodIndex) => periodIndex < morningPeriodCount;

  static bool sameHalfDay(int a, int b) => isMorning(a) == isMorning(b);

  /// 仅校验不落盘，返回 null 表示可保存，否则为错误提示。
  String? validatePeriodTime(
      int periodIndex, int startMinutes, int endMinutes) {
    if (periodIndex < 0 || periodIndex >= periods.length) return '课节不存在';
    final copy = periods.toList();
    return _applyPeriodUpdate(copy, periodIndex, startMinutes, endMinutes);
  }

  /// 保存第 [periodIndex] 节的上/下课时间，并按规则顺延同一上午/下午内的后续课节。
  /// 返回 null 表示成功；返回错误文案表示校验失败、未修改数据。
  String? updatePeriodTime(int periodIndex, int startMinutes, int endMinutes) {
    if (periodIndex < 0 || periodIndex >= periods.length) return '课节不存在';
    final next = periods.toList();
    final error =
        _applyPeriodUpdate(next, periodIndex, startMinutes, endMinutes);
    if (error != null) return error;
    periods.assignAll(next);
    _persist();
    return null;
  }

  String? _applyPeriodUpdate(
    List<TimetablePeriod> target,
    int index,
    int start,
    int end,
  ) {
    if (start < 0 ||
        start > dayEndMinutes ||
        end < 0 ||
        end > dayEndMinutes ||
        start >= end) {
      return '下课时间需晚于上课时间';
    }

    // 不能与上一节重叠，且需留出 10 分钟课间。
    if (index > 0) {
      final prevRange = parseRangeMinutes(target[index - 1].time);
      if (prevRange != null && prevRange[1] > prevRange[0]) {
        final earliest = prevRange[1] + breakMinutes;
        if (start < earliest) {
          return '上课时间不能早于 ${formatHm(earliest)}（第 ${target[index - 1].label} 节 ${formatHm(prevRange[1])} 下课，课间 $breakMinutes 分钟）';
        }
      }
    }

    final oldRange = parseRangeMinutes(target[index].time);
    final unchanged =
        oldRange != null && oldRange[0] == start && oldRange[1] == end;
    if (unchanged) return null;

    target[index] = TimetablePeriod(
      label: target[index].label,
      time: formatRange(start, end),
    );

    // 同一上午/下午内，后续课节按 10 分钟课间顺延，保留各自原本的课时长度。
    var cursor = end + breakMinutes;
    for (var j = index + 1; j < target.length && sameHalfDay(index, j); j++) {
      final old = parseRangeMinutes(target[j].time);
      final duration = (old != null && old[1] > old[0])
          ? old[1] - old[0]
          : defaultClassMinutes;
      final nextStart = cursor;
      final nextEnd = nextStart + duration;
      if (nextEnd > dayEndMinutes) {
        return '顺延后第 ${target[j].label} 节超出当天时间范围，请提前调整';
      }
      target[j] = TimetablePeriod(
        label: target[j].label,
        time: formatRange(nextStart, nextEnd),
      );
      cursor = nextEnd + breakMinutes;
    }

    // 上午顺延后不能顶到下午第一节（下午不顺延，需保持 10 分钟间隔）。
    if (isMorning(index)) {
      final lastMorning = (morningPeriodCount < target.length
              ? morningPeriodCount
              : target.length) -
          1;
      if (lastMorning >= 0 && lastMorning + 1 < target.length) {
        final morningEnd = parseRangeMinutes(target[lastMorning].time);
        final afternoonStart = parseRangeMinutes(target[lastMorning + 1].time);
        if (morningEnd != null &&
            afternoonStart != null &&
            morningEnd[1] + breakMinutes > afternoonStart[0]) {
          return '顺延后会与下午第 ${target[lastMorning + 1].label} 节冲突，请提前调整';
        }
      }
    }
    return null;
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

  static String formatHm(int minutes) {
    final m = minutes.clamp(0, dayEndMinutes).toInt();
    final h = m ~/ 60;
    final mm = m % 60;
    final hh = h < 10 ? '0$h' : '$h';
    final ms = mm < 10 ? '0$mm' : '$mm';
    return '$hh:$ms';
  }

  static String formatRange(int startMinutes, int endMinutes) =>
      '${formatHm(startMinutes)}-${formatHm(endMinutes)}';
}
