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
  });

  factory ExerciseRecord.fromJson(Map<String, dynamic> json) {
    final rawTime = (json['recordedAt'] ?? '').toString();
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
    );
  }

  ExerciseRecord copyWith({int? steps, DateTime? recordedAt}) => ExerciseRecord(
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
  final String note;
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
    this.note = '',
    this.breakfastFood = '',
    this.lunchFood = '',
    this.dinnerFood = '',
    this.breakfastKcal = 0,
    this.lunchKcal = 0,
    this.dinnerKcal = 0,
    this.recordedAt,
  });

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
      note: (json['note'] ?? '').toString(),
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
        'note': note,
        'breakfastFood': breakfastFood,
        'lunchFood': lunchFood,
        'dinnerFood': dinnerFood,
        'breakfastKcal': breakfastKcal,
        'lunchKcal': lunchKcal,
        'dinnerKcal': dinnerKcal,
        if (recordedAt != null) 'recordedAt': recordedAt!.toIso8601String(),
      };
}
