import 'package:cabbbage/models/health_models.dart';
import 'package:cabbbage/services/cloud/cloud_sync_service.dart';
import 'package:get/get.dart';
import 'package:get_storage/get_storage.dart';

/// 每日体重 / 锻炼 / 饮食的本地存储（GetStorage 存 JSON 列表）。
class HealthController extends GetxController {
  final GetStorage _box = GetStorage();

  static const String _kWeights = 'health_weights';
  static const String _kExercises = 'health_exercises';
  static const String _kDiets = 'health_diets';

  final RxList<WeightRecord> weights = <WeightRecord>[].obs;
  final RxList<ExerciseRecord> exercises = <ExerciseRecord>[].obs;
  final RxList<DietRecord> diets = <DietRecord>[].obs;

  @override
  void onInit() {
    super.onInit();
    _loadWeights();
    _loadExercises();
    _loadDiets();
  }

  /// 重新从 GetStorage 读取全部数据（云端同步写回本地后调用）
  void reload() {
    _loadWeights();
    _loadExercises();
    _loadDiets();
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
