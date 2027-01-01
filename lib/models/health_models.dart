// 健康记录数据模型（体重 / 锻炼 / 饮食）
// 以本地 JSON 形式存于 GetStorage，每天最多一条，用 date（yyyy-MM-dd）作为主键。

class WeightRecord {
  final String date;
  final double value; // 单位：斤
  final DateTime? recordedAt; // 添加记录的时间（旧数据可能为空）

  WeightRecord({required this.date, required this.value, this.recordedAt});

  factory WeightRecord.fromJson(Map<String, dynamic> json) {
    final rawTime = (json['recordedAt'] ?? '').toString();
    return WeightRecord(
      date: (json['date'] ?? '').toString(),
      value: (json['value'] as num?)?.toDouble() ?? 0,
      recordedAt: rawTime.isEmpty ? null : DateTime.tryParse(rawTime),
    );
  }

  Map<String, dynamic> toJson() => {
        'date': date,
        'value': value,
        if (recordedAt != null) 'recordedAt': recordedAt!.toIso8601String(),
      };
}

/// 单次锻炼记录：每做一项就按当时时间单独记一条（日记时间线逐条显示）。
class ExerciseLog {
  static const String typePushups = 'pushups';
  static const String typeSitups = 'situps';
  static const String typeSquats = 'squats';
  static const String typeCurl = 'curl';
  static const String typeRun = 'run';
  static const String typeRide = 'ride';

  static const List<String> allTypes = [
    typePushups,
    typeSitups,
    typeSquats,
    typeCurl,
    typeRun,
    typeRide,
  ];

  final String type;
  final double value;
  final DateTime? time; // 记录时间（旧数据可能为空，显示为「全天」）

  const ExerciseLog({required this.type, required this.value, this.time});

  factory ExerciseLog.fromJson(Map<String, dynamic> json) {
    final rawTime = (json['time'] ?? '').toString();
    return ExerciseLog(
      type: (json['type'] ?? '').toString(),
      value: (json['value'] as num?)?.toDouble() ?? 0,
      time: rawTime.isEmpty ? null : DateTime.tryParse(rawTime),
    );
  }

  ExerciseLog copyWith({double? value, DateTime? time}) => ExerciseLog(
        type: type,
        value: value ?? this.value,
        time: time ?? this.time,
      );

  Map<String, dynamic> toJson() => {
        'type': type,
        'value': value,
        if (time != null) 'time': time!.toIso8601String(),
      };
}

class ExerciseRecord {
  final String date;
  final int pushups;
  final int situps;
  final int squats;
  final int curl;
  final double run; // 跑步 km
  final double ride; // 骑行 km
  final String note;
  final int steps; // 每日步数（从手机计步传感器读取）
  final DateTime? recordedAt; // 添加记录的时间（旧数据可能为空）
  final List<ExerciseLog> logs; // 按时间记录的单项锻炼，日记里逐条显示

  ExerciseRecord({
    required this.date,
    this.pushups = 0,
    this.situps = 0,
    this.squats = 0,
    this.curl = 0,
    this.run = 0,
    this.ride = 0,
    this.note = '',
    this.steps = 0,
    this.recordedAt,
    this.logs = const [],
  });

  factory ExerciseRecord.fromJson(Map<String, dynamic> json) {
    final rawTime = (json['recordedAt'] ?? '').toString();
    final rawLogs = json['logs'];
    final logs = <ExerciseLog>[];
    if (rawLogs is List) {
      for (final e in rawLogs) {
        if (e is Map) {
          final log = ExerciseLog.fromJson(Map<String, dynamic>.from(e));
          if (ExerciseLog.allTypes.contains(log.type) && log.value > 0) {
            logs.add(log);
          }
        }
      }
    }
    return ExerciseRecord(
      date: (json['date'] ?? '').toString(),
      pushups: (json['pushups'] as num?)?.toInt() ?? 0,
      situps: (json['situps'] as num?)?.toInt() ?? 0,
      squats: (json['squats'] as num?)?.toInt() ?? 0,
      curl: (json['curl'] as num?)?.toInt() ?? 0,
      run: (json['run'] as num?)?.toDouble() ?? 0,
      ride: (json['ride'] as num?)?.toDouble() ?? 0,
      note: (json['note'] ?? '').toString(),
      steps: (json['steps'] as num?)?.toInt() ?? 0,
      recordedAt: rawTime.isEmpty ? null : DateTime.tryParse(rawTime),
      logs: logs,
    );
  }

  double valueOfType(String type) {
    switch (type) {
      case ExerciseLog.typePushups:
        return pushups.toDouble();
      case ExerciseLog.typeSitups:
        return situps.toDouble();
      case ExerciseLog.typeSquats:
        return squats.toDouble();
      case ExerciseLog.typeCurl:
        return curl.toDouble();
      case ExerciseLog.typeRun:
        return run;
      case ExerciseLog.typeRide:
        return ride;
    }
    return 0;
  }

  /// 逐项记录列表；旧数据没有 logs 时按当天各项总数补出（时间沿用 recordedAt）。
  List<ExerciseLog> get effectiveLogs {
    if (logs.isNotEmpty) return logs;
    final list = <ExerciseLog>[];
    void add(String type, double value) {
      if (value > 0) {
        list.add(ExerciseLog(type: type, value: value, time: recordedAt));
      }
    }

    add(ExerciseLog.typePushups, pushups.toDouble());
    add(ExerciseLog.typeSitups, situps.toDouble());
    add(ExerciseLog.typeSquats, squats.toDouble());
    add(ExerciseLog.typeCurl, curl.toDouble());
    add(ExerciseLog.typeRun, run);
    add(ExerciseLog.typeRide, ride);
    return list;
  }

  ExerciseRecord copyWith({
    int? steps,
    DateTime? recordedAt,
    List<ExerciseLog>? logs,
  }) =>
      ExerciseRecord(
        date: date,
        pushups: pushups,
        situps: situps,
        squats: squats,
        curl: curl,
        run: run,
        ride: ride,
        note: note,
        steps: steps ?? this.steps,
        recordedAt: recordedAt ?? this.recordedAt,
        logs: logs ?? this.logs,
      );

  Map<String, dynamic> toJson() => {
        'date': date,
        'pushups': pushups,
        'situps': situps,
        'squats': squats,
        'curl': curl,
        'run': run,
        'ride': ride,
        'note': note,
        'steps': steps,
        if (recordedAt != null) 'recordedAt': recordedAt!.toIso8601String(),
        if (logs.isNotEmpty) 'logs': logs.map((e) => e.toJson()).toList(),
      };

  bool get isEmpty =>
      pushups == 0 &&
      situps == 0 &&
      squats == 0 &&
      curl == 0 &&
      run == 0 &&
      ride == 0 &&
      steps == 0;
}

class DietRecord {
  final String date;
  final int breakfast; // 饱腹度 0-10
  final int lunch;
  final int dinner;
  final String breakfastFood; // 早餐食物内容
  final String lunchFood;
  final String dinnerFood;
  final int breakfastKcal; // AI 估算的早餐热量（千卡，0 = 未分析）
  final int lunchKcal;
  final int dinnerKcal;
  final DateTime? recordedAt; // 添加记录的时间（旧数据可能为空）

  DietRecord({
    required this.date,
    this.breakfast = 0,
    this.lunch = 7,
    this.dinner = 7,
    this.breakfastFood = '',
    this.lunchFood = '',
    this.dinnerFood = '',
    this.breakfastKcal = 0,
    this.lunchKcal = 0,
    this.dinnerKcal = 0,
    this.recordedAt,
  });

  // 某一餐是否记录过：填了食物 / 有热量 / 饱腹度不是默认值（默认早 0、午 7、晚 7）
  bool get hasBreakfastMeal =>
      breakfastFood.trim().isNotEmpty || breakfastKcal > 0 || breakfast != 0;

  bool get hasLunchMeal =>
      lunchFood.trim().isNotEmpty || lunchKcal > 0 || lunch != 7;

  bool get hasDinnerMeal =>
      dinnerFood.trim().isNotEmpty || dinnerKcal > 0 || dinner != 7;

  /// 当天全部餐次的热量合计（千卡）
  int get totalKcal => breakfastKcal + lunchKcal + dinnerKcal;

  /// 是否填写了任意一餐的食物内容
  bool get hasFood =>
      breakfastFood.trim().isNotEmpty ||
      lunchFood.trim().isNotEmpty ||
      dinnerFood.trim().isNotEmpty;

  /// 历史记录里展示的食物摘要（早 / 午 / 晚 拼接）
  String get foodSummary {
    final parts = <String>[];
    if (breakfastFood.trim().isNotEmpty) parts.add('早 ${breakfastFood.trim()}');
    if (lunchFood.trim().isNotEmpty) parts.add('午 ${lunchFood.trim()}');
    if (dinnerFood.trim().isNotEmpty) parts.add('晚 ${dinnerFood.trim()}');
    return parts.join(' · ');
  }

  factory DietRecord.fromJson(Map<String, dynamic> json) {
    final rawTime = (json['recordedAt'] ?? '').toString();
    int readInt(String key) => (json[key] as num?)?.toInt() ?? 0;
    return DietRecord(
      date: (json['date'] ?? '').toString(),
      breakfast: (json['breakfast'] as num?)?.toInt() ?? 0,
      lunch: (json['lunch'] as num?)?.toInt() ?? 7,
      dinner: (json['dinner'] as num?)?.toInt() ?? 7,
      breakfastFood: (json['breakfastFood'] ?? '').toString(),
      lunchFood: (json['lunchFood'] ?? '').toString(),
      dinnerFood: (json['dinnerFood'] ?? '').toString(),
      breakfastKcal: readInt('breakfastKcal'),
      lunchKcal: readInt('lunchKcal'),
      dinnerKcal: readInt('dinnerKcal'),
      recordedAt: rawTime.isEmpty ? null : DateTime.tryParse(rawTime),
    );
  }

  Map<String, dynamic> toJson() => {
        'date': date,
        'breakfast': breakfast,
        'lunch': lunch,
        'dinner': dinner,
        'breakfastFood': breakfastFood,
        'lunchFood': lunchFood,
        'dinnerFood': dinnerFood,
        'breakfastKcal': breakfastKcal,
        'lunchKcal': lunchKcal,
        'dinnerKcal': dinnerKcal,
        if (recordedAt != null) 'recordedAt': recordedAt!.toIso8601String(),
      };
}
