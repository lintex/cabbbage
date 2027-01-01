import 'package:cabbbage/models/health_models.dart';
import 'package:cabbbage/services/cloud/cloud_sync_service.dart';
import 'package:cabbbage/services/step_counter_service.dart';
import 'package:cabbbage/tools/tools.dart';
import 'package:flutter/widgets.dart';
import 'package:get/get.dart';
import 'package:get_storage/get_storage.dart';

/// 每日体重 / 锻炼 / 饮食的本地存储（GetStorage 存 JSON 列表）。
class HealthController extends GetxController with WidgetsBindingObserver {
  final GetStorage _box = GetStorage();

  static const String _kWeights = 'health_weights';
  static const String _kExercises = 'health_exercises';
  static const String _kDiets = 'health_diets';
  static const String _kStepPermissionAsked = 'step_permission_asked';

  final RxList<WeightRecord> weights = <WeightRecord>[].obs;
  final RxList<ExerciseRecord> exercises = <ExerciseRecord>[].obs;
  final RxList<DietRecord> diets = <DietRecord>[].obs;

  // 手机步数读取状态（用于「每日步数」卡片展示）
  final RxBool stepSyncing = false.obs;
  final RxBool stepPermissionDenied = false.obs;
  final RxString stepHint = ''.obs;

  @override
  void onInit() {
    super.onInit();
    _loadWeights();
    _loadExercises();
    _loadDiets();
    try {
      WidgetsBinding.instance.addObserver(this);
    } catch (_) {}
    // 启动后自动读取一次今天步数（已授权时静默保存，未授权时等进入健康页再申请权限）
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!isClosed) syncTodaySteps();
    });
  }

  @override
  void onClose() {
    try {
      WidgetsBinding.instance.removeObserver(this);
    } catch (_) {}
    super.onClose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // 回到前台时补一次步数读取，让当天步数持续更新
    if (state == AppLifecycleState.resumed) {
      syncTodaySteps();
    }
  }

  /// 重新从 GetStorage 读取全部数据（云端同步写回本地后调用）
  void reload() {
    _loadWeights();
    _loadExercises();
    _loadDiets();
  }

  // ---------------- 每日步数 ----------------

  /// 从手机计步传感器读取今天步数，并写入当天锻炼记录（steps）。
  /// [requestPermission] 为 true 时允许在未授权时申请运动与健身权限；
  /// 默认只会自动申请一次，之后由用户点击「刷新步数」主动申请。
  Future<void> syncTodaySteps({
    bool requestPermission = false,
    bool forceRequest = false,
  }) async {
    if (!StepCounterService.supported) {
      stepHint.value = '当前设备不支持读取手机步数';
      return;
    }
    if (stepSyncing.value) return;
    stepSyncing.value = true;
    try {
      if (!await StepCounterService.hasPermission()) {
        final shouldAsk = forceRequest ||
            (requestPermission &&
                _box.read(_kStepPermissionAsked) != true);
        if (!shouldAsk) {
          stepHint.value = '点击「刷新步数」从手机读取步数';
          return;
        }
        await _box.write(_kStepPermissionAsked, true);
        final granted = await StepCounterService.requestPermission();
        if (!granted) {
          stepPermissionDenied.value = true;
          stepHint.value = '未授予运动与健身权限，无法读取步数';
          return;
        }
      }
      stepPermissionDenied.value = false;
      if (!await StepCounterService.hasSensor()) {
        stepHint.value = '这台手机不支持计步传感器';
        return;
      }
      final res = await StepCounterService.readTodaySteps();
      if (res.steps == null) {
        if (res.code == 'PERMISSION_REQUIRED') {
          stepPermissionDenied.value = true;
          stepHint.value = '需要运动与健身权限才能读取步数';
        } else {
          stepHint.value = res.message?.isNotEmpty == true
              ? res.message!
              : '读取步数失败';
        }
        return;
      }
      final today = Tools.dateStr(0);
      final existing = exerciseOf(today);
      final steps = res.steps!.clamp(0, 999999).toInt();
      if (existing == null) {
        if (steps > 0) {
          upsertExercise(ExerciseRecord(date: today, steps: steps));
        }
      } else if (steps > existing.steps) {
        upsertExercise(existing.copyWith(steps: steps));
      }
      final total = (exerciseOf(today)?.steps ?? 0).clamp(0, 999999);
      stepHint.value = total > 0
          ? '已同步手机步数'
          : '已连接计步传感器，今日已有步数可点「校准」';
    } catch (_) {
      stepHint.value = '读取步数失败，请稍后重试';
    } finally {
      stepSyncing.value = false;
    }
  }

  /// 手动校准今日步数（例如填写手机健康 App 里显示的今日步数），
  /// 之后继续自动累加手机计步传感器的增量。
  Future<void> calibrateTodaySteps(int steps) async {
    if (!StepCounterService.supported) {
      stepHint.value = '当前设备不支持读取手机步数';
      return;
    }
    if (stepSyncing.value) return;
    stepSyncing.value = true;
    try {
      final target = steps.clamp(0, 999999).toInt();
      final res = await StepCounterService.calibrateTodaySteps(target);
      if (res.steps == null) {
        stepHint.value = res.message?.isNotEmpty == true
            ? res.message!
            : '校准步数失败';
        return;
      }
      final today = Tools.dateStr(0);
      final existing = exerciseOf(today);
      if (existing == null) {
        if (target > 0) {
          upsertExercise(ExerciseRecord(date: today, steps: target));
        }
      } else if (existing.steps != target) {
        upsertExercise(existing.copyWith(steps: target));
      }
      stepHint.value = '已校准今日步数，之后自动累加';
    } catch (_) {
      stepHint.value = '校准步数失败，请稍后重试';
    } finally {
      stepSyncing.value = false;
    }
  }

  // ---------------- 体重 ----------------
  /// 旧版本把按公斤填写的数值（如 69）直接当成「斤」保存，
  /// 读取时把小于该阈值的记录换算为斤（×2）。换算后的正常体重（>100 斤）
  /// 不会再次触发，天然幂等，也能兜住云同步拉回的旧数据。
  static const double _kLegacyKgThreshold = 100;

  void _loadWeights() {
    final raw = _box.read(_kWeights);
    final list = <WeightRecord>[];
    var migrated = false;
    if (raw is List) {
      for (final e in raw) {
        if (e is Map) {
          final r = WeightRecord.fromJson(Map<String, dynamic>.from(e));
          if (r.date.isEmpty) continue;
          if (r.value > 0 && r.value < _kLegacyKgThreshold) {
            list.add(WeightRecord(
              date: r.date,
              value: ((r.value * 2) * 100).round() / 100,
              recordedAt: r.recordedAt,
            ));
            migrated = true;
          } else {
            list.add(r);
          }
        }
      }
    }
    list.sort((a, b) => a.date.compareTo(b.date));
    weights.assignAll(list);
    if (migrated) {
      _box.write(_kWeights, weights.map((e) => e.toJson()).toList());
    }
  }

  void _saveWeights() {
    _box.write(_kWeights, weights.map((e) => e.toJson()).toList());
    notifyCloudLocalChanged();
  }

  /// 新记录的添加时间：当天用当前时刻，补记历史日期时落在该日期下的当前时分，
  /// 方便日记时间线按时间混排。旧记录编辑时会在调用处保留原有 recordedAt。
  DateTime _recordedTimeForDate(String date) {
    final now = DateTime.now();
    if (date == Tools.dateStr(0)) return now;
    final day = DateTime.tryParse(date);
    if (day == null) return now;
    return DateTime(day.year, day.month, day.day, now.hour, now.minute);
  }

  /// 记录/更新某天体重（同一天覆盖）。
  void upsertWeight(String date, double value) {
    final rounded = (value * 100).round() / 100;
    final list = weights.toList();
    final idx = list.indexWhere((e) => e.date == date);
    final old = idx >= 0 ? list[idx] : null;
    final rec = WeightRecord(
      date: date,
      value: rounded,
      recordedAt: old?.recordedAt ?? _recordedTimeForDate(date),
    );
    if (idx >= 0) {
      list[idx] = rec;
    } else {
      list.add(rec);
    }
    list.sort((a, b) => a.date.compareTo(b.date));
    weights.assignAll(list);
    _saveWeights();
  }

  void deleteWeight(String date) {
    final list = weights.where((e) => e.date != date).toList();
    weights.assignAll(list);
    _saveWeights();
  }

  WeightRecord? weightOf(String date) {
    for (final w in weights) {
      if (w.date == date) return w;
    }
    return null;
  }

  WeightRecord? get latestWeight => weights.isEmpty ? null : weights.last;

  // ---------------- 锻炼 ----------------
  void _loadExercises() {
    final raw = _box.read(_kExercises);
    final list = <ExerciseRecord>[];
    var migrated = false;
    if (raw is List) {
      for (final e in raw) {
        if (e is Map) {
          final r = ExerciseRecord.fromJson(Map<String, dynamic>.from(e));
          if (r.date.isEmpty) continue;
          // 旧数据没有逐项 logs：按当天各项总数补出，时间沿用 recordedAt
          if (r.logs.isEmpty) {
            final synthesized = r.effectiveLogs;
            if (synthesized.isNotEmpty) {
              list.add(r.copyWith(logs: synthesized));
              migrated = true;
              continue;
            }
          }
          list.add(r);
        }
      }
    }
    list.sort((a, b) => a.date.compareTo(b.date));
    exercises.assignAll(list);
    if (migrated) {
      _box.write(_kExercises, exercises.map((e) => e.toJson()).toList());
    }
  }

  void _saveExercises() {
    _box.write(_kExercises, exercises.map((e) => e.toJson()).toList());
    notifyCloudLocalChanged();
  }

  void upsertExercise(ExerciseRecord record) {
    final list = exercises.toList();
    final idx = list.indexWhere((e) => e.date == record.date);
    final old = idx >= 0 ? list[idx] : null;
    // 未带添加时间（新增或编辑旧记录）时补上；已有记录保留最初的添加时间
    final base = record.copyWith(
      recordedAt: record.recordedAt ??
          old?.recordedAt ??
          _recordedTimeForDate(record.date),
    );
    // 按当天各项数字的变化量拆出逐项记录，供日记时间线分别展示
    final saved = base.copyWith(logs: _reconcileExerciseLogs(old, base));
    if (idx >= 0) {
      list[idx] = saved;
    } else {
      list.add(saved);
    }
    list.sort((a, b) => a.date.compareTo(b.date));
    exercises.assignAll(list);
    _saveExercises();
  }

  /// 对比当天旧值和新值，把新增的部分写成带当前时间的单项记录；
  /// 调小数值时从最新的同类记录里扣减（修正录入不会多出假记录）。
  List<ExerciseLog> _reconcileExerciseLogs(
      ExerciseRecord? old, ExerciseRecord record) {
    var logs = List<ExerciseLog>.from(
        record.logs.isNotEmpty ? record.logs : (old?.effectiveLogs ?? const []));
    final changeTime = _recordedTimeForDate(record.date);
    for (final type in ExerciseLog.allTypes) {
      final oldValue = old?.valueOfType(type) ?? 0;
      final newValue = record.valueOfType(type);
      final delta = newValue - oldValue;
      if (delta > 0) {
        logs = _appendExerciseLog(logs, type, delta, changeTime);
      } else if (delta < 0) {
        logs = _trimExerciseLogs(logs, type, -delta);
      }
    }
    return logs;
  }

  static double _roundExerciseValue(double v) => (v * 100).round() / 100;

  static bool _sameDay(DateTime a, DateTime b) =>
      a.year == b.year && a.month == b.month && a.day == b.day;

  /// 追加一条单项记录；同一类型在 2 分钟内的连续变化（例如输入数字时
  /// 自动保存了中间值 1 → 10）合并成同一条，避免拆成多条假记录。
  List<ExerciseLog> _appendExerciseLog(
    List<ExerciseLog> source,
    String type,
    double delta,
    DateTime time,
  ) {
    final logs = List<ExerciseLog>.from(source);
    for (var i = logs.length - 1; i >= 0; i--) {
      final last = logs[i];
      if (last.type != type) continue;
      final lastTime = last.time;
      if (lastTime != null &&
          _sameDay(lastTime, time) &&
          time.difference(lastTime).abs() <= const Duration(minutes: 2)) {
        logs[i] = last.copyWith(
            value: _roundExerciseValue(last.value + delta));
        return logs;
      }
      break;
    }
    logs.add(ExerciseLog(
        type: type, value: _roundExerciseValue(delta), time: time));
    return logs;
  }

  /// 数值被调小时，从最新的同类记录开始扣减；扣完的整条移除。
  List<ExerciseLog> _trimExerciseLogs(
    List<ExerciseLog> source,
    String type,
    double amount,
  ) {
    final logs = List<ExerciseLog>.from(source);
    var remaining = amount;
    for (var i = logs.length - 1; i >= 0 && remaining > 0; i--) {
      final log = logs[i];
      if (log.type != type) continue;
      final left = _roundExerciseValue(log.value - remaining);
      if (left <= 0) {
        remaining = -left;
        logs.removeAt(i);
      } else {
        logs[i] = log.copyWith(value: left);
        remaining = 0;
      }
    }
    return logs;
  }

  void deleteExercise(String date) {
    final list = exercises.where((e) => e.date != date).toList();
    exercises.assignAll(list);
    _saveExercises();
  }

  ExerciseRecord? exerciseOf(String date) {
    for (final e in exercises) {
      if (e.date == date) return e;
    }
    return null;
  }

  ExerciseRecord? get latestExercise =>
      exercises.isEmpty ? null : exercises.last;

  // ---------------- 饮食 ----------------
  void _loadDiets() {
    final raw = _box.read(_kDiets);
    final list = <DietRecord>[];
    if (raw is List) {
      for (final e in raw) {
        if (e is Map) {
          final r = DietRecord.fromJson(Map<String, dynamic>.from(e));
          if (r.date.isNotEmpty) list.add(r);
        }
      }
    }
    list.sort((a, b) => a.date.compareTo(b.date));
    diets.assignAll(list);
  }

  void _saveDiets() {
    _box.write(_kDiets, diets.map((e) => e.toJson()).toList());
    notifyCloudLocalChanged();
  }

  void upsertDiet(DietRecord record) {
    final list = diets.toList();
    final idx = list.indexWhere((e) => e.date == record.date);
    final old = idx >= 0 ? list[idx] : null;
    final saved = DietRecord(
      date: record.date,
      breakfast: record.breakfast,
      lunch: record.lunch,
      dinner: record.dinner,
      breakfastFood: record.breakfastFood,
      lunchFood: record.lunchFood,
      dinnerFood: record.dinnerFood,
      breakfastKcal: record.breakfastKcal,
      lunchKcal: record.lunchKcal,
      dinnerKcal: record.dinnerKcal,
      recordedAt: record.recordedAt ??
          old?.recordedAt ??
          _recordedTimeForDate(record.date),
    );
    if (idx >= 0) {
      list[idx] = saved;
    } else {
      list.add(saved);
    }
    list.sort((a, b) => a.date.compareTo(b.date));
    diets.assignAll(list);
    _saveDiets();
  }

  void deleteDiet(String date) {
    final list = diets.where((e) => e.date != date).toList();
    diets.assignAll(list);
    _saveDiets();
  }

  DietRecord? dietOf(String date) {
    for (final d in diets) {
      if (d.date == date) return d;
    }
    return null;
  }

  DietRecord? get latestDiet => diets.isEmpty ? null : diets.last;
}
