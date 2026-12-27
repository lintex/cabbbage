// 健康记录数据模型（体重 / 锻炼 / 饮食）
// 以本地 JSON 形式存于 GetStorage，每天最多一条，用 date（yyyy-MM-dd）作为主键。

class WeightRecord {
  final String date;
  final double value; // 单位：斤

  WeightRecord({required this.date, required this.value});

  factory WeightRecord.fromJson(Map<String, dynamic> json) {
    return WeightRecord(
      date: (json['date'] ?? '').toString(),
      value: (json['value'] as num?)?.toDouble() ?? 0,
    );
  }

  Map<String, dynamic> toJson() => {'date': date, 'value': value};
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
  });

  factory ExerciseRecord.fromJson(Map<String, dynamic> json) {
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
    );
  }

  ExerciseRecord copyWith({int? steps}) => ExerciseRecord(
        date: date,
        pushups: pushups,
        situps: situps,
        squats: squats,
        curl: curl,
        run: run,
        ride: ride,
        note: note,
        steps: steps ?? this.steps,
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

  DietRecord({
    required this.date,
    this.breakfast = 0,
    this.lunch = 7,
    this.dinner = 7,
    this.note = '',
  });

  factory DietRecord.fromJson(Map<String, dynamic> json) {
    return DietRecord(
      date: (json['date'] ?? '').toString(),
      breakfast: (json['breakfast'] as num?)?.toInt() ?? 0,
      lunch: (json['lunch'] as num?)?.toInt() ?? 7,
      dinner: (json['dinner'] as num?)?.toInt() ?? 7,
      note: (json['note'] ?? '').toString(),
    );
  }

  Map<String, dynamic> toJson() => {
        'date': date,
        'breakfast': breakfast,
        'lunch': lunch,
        'dinner': dinner,
        'note': note,
      };
}
