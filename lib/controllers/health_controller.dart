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
      stepHint.value = '已同步手机步数';
    } catch (_) {
      stepHint.value = '读取步数失败，请稍后重试';
    } finally {
      stepSyncing.value = false;
    }
  }

  // ---------------- 体重 ----------------
  void _loadWeights() {
    final raw = _box.read(_kWeights);
    final list = <WeightRecord>[];
    if (raw is List) {
      for (final e in raw) {
        if (e is Map) {
          final r = WeightRecord.fromJson(Map<String, dynamic>.from(e));
          if (r.date.isNotEmpty) list.add(r);
        }
      }
    }
    list.sort((a, b) => a.date.compareTo(b.date));
    weights.assignAll(list);
  }

  void _saveWeights() {
    _box.write(_kWeights, weights.map((e) => e.toJson()).toList());
    notifyCloudLocalChanged();
  }

  /// 记录/更新某天体重（同一天覆盖）。
  void upsertWeight(String date, double value) {
    final rounded = (value * 100).round() / 100;
    final list = weights.toList();
    final idx = list.indexWhere((e) => e.date == date);
    final rec = WeightRecord(date: date, value: rounded);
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
    if (raw is List) {
      for (final e in raw) {
        if (e is Map) {
          final r = ExerciseRecord.fromJson(Map<String, dynamic>.from(e));
          if (r.date.isNotEmpty) list.add(r);
        }
      }
    }
    list.sort((a, b) => a.date.compareTo(b.date));
    exercises.assignAll(list);
  }

  void _saveExercises() {
    _box.write(_kExercises, exercises.map((e) => e.toJson()).toList());
    notifyCloudLocalChanged();
  }

  void upsertExercise(ExerciseRecord record) {
    final list = exercises.toList();
    final idx = list.indexWhere((e) => e.date == record.date);
    if (idx >= 0) {
      list[idx] = record;
    } else {
      list.add(record);
    }
    list.sort((a, b) => a.date.compareTo(b.date));
    exercises.assignAll(list);
    _saveExercises();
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
    if (idx >= 0) {
      list[idx] = record;
    } else {
      list.add(record);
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
