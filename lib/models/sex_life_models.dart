/// 性生活记录与月经周期数据模型（本地 JSON 存于 GetStorage，可随云同步）。
library;

/// 图片中给出的方式 / 标签选项（保持原顺序，可多选）。
const List<String> kSexMethodOptions = [
  '射了',
  '午后',
  '打飞机',
  '后入',
  '早操',
  '互爽',
  '被草',
  '月经',
  '未射',
  '车震',
  '酒后',
  '打飞机x2',
  '口爆',
  '戴套',
  '体外',
  '内射',
  '药物',
];

/// 一次性生活记录。
///
/// [time] 为本机时间字符串，格式 `yyyy-MM-ddTHH:mm`，按分钟记录。
class SexRecord {
  final String id;
  final String time;
  final List<String> methods;
  final int hardness; // 硬度 1-5 星
  final int pleasure; // 愉悦度 1-5 星

  const SexRecord({
    required this.id,
    required this.time,
    this.methods = const [],
    this.hardness = 3,
    this.pleasure = 3,
  });

  String get dateKey => time.length >= 10 ? time.substring(0, 10) : '';

  String get timeLabel => time.length >= 16 ? time.substring(11, 16) : '';

  DateTime get dateTime => DateTime.tryParse(time) ?? DateTime(2000);

  factory SexRecord.fromJson(Map<String, dynamic> json) {
    final rawMethods = json['methods'];
    final methods = <String>[];
    if (rawMethods is List) {
      for (final m in rawMethods) {
        final s = m.toString();
        if (s.isNotEmpty && !methods.contains(s)) methods.add(s);
      }
    }
    return SexRecord(
      id: (json['id'] ?? '').toString(),
      time: (json['time'] ?? '').toString(),
      methods: methods,
      hardness: ((json['hardness'] as num?)?.toInt() ?? 3).clamp(1, 5).toInt(),
      pleasure: ((json['pleasure'] as num?)?.toInt() ?? 3).clamp(1, 5).toInt(),
    );
  }

  SexRecord copyWith({
    String? id,
    String? time,
    List<String>? methods,
    int? hardness,
    int? pleasure,
  }) {
    return SexRecord(
      id: id ?? this.id,
      time: time ?? this.time,
      methods: methods ?? this.methods,
      hardness: hardness ?? this.hardness,
      pleasure: pleasure ?? this.pleasure,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'time': time,
        'methods': methods,
        'hardness': hardness,
        'pleasure': pleasure,
      };
}

/// 一次月经记录：开始日期与结束日期（yyyy-MM-dd，含首尾两天）。
class PeriodRecord {
  final String id;
  final String startDate;
  final String endDate;

  const PeriodRecord({
    required this.id,
    required this.startDate,
    required this.endDate,
  });

  factory PeriodRecord.fromJson(Map<String, dynamic> json) {
    final start = (json['startDate'] ?? '').toString();
    var end = (json['endDate'] ?? '').toString();
    if (end.isEmpty || (start.length >= 10 && end.compareTo(start) < 0)) {
      end = start;
    }
    return PeriodRecord(
      id: (json['id'] ?? '').toString(),
      startDate: start,
      endDate: end,
    );
  }

  PeriodRecord copyWith({
    String? id,
    String? startDate,
    String? endDate,
  }) {
    return PeriodRecord(
      id: id ?? this.id,
      startDate: startDate ?? this.startDate,
      endDate: endDate ?? this.endDate,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'startDate': startDate,
        'endDate': endDate,
      };
}

/// 根据已有月经记录推算的下一次月经与排卵信息。
class CyclePrediction {
  final int cycleDays;
  final int periodDays;
  final DateTime nextPeriodStart;
  final DateTime nextPeriodEnd;
  final DateTime ovulationDate;
  final DateTime fertileStart;
  final DateTime fertileEnd;

  const CyclePrediction({
    required this.cycleDays,
    required this.periodDays,
    required this.nextPeriodStart,
    required this.nextPeriodEnd,
    required this.ovulationDate,
    required this.fertileStart,
    required this.fertileEnd,
  });
}
