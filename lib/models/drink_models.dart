/// 喝酒时段选项：早上 8 点、中午 12 点、晚上 7 点（19:00）。
enum DrinkSlot {
  morning('早上', 8),
  noon('中午', 12),
  evening('晚上', 19);

  const DrinkSlot(this.label, this.hour);

  final String label;
  final int hour;

  /// 存到 DrinkRecord.time 的 24 小时制时间（HH:mm）。
  String get time => '${hour.toString().padLeft(2, '0')}:00';

  /// 界面展示用：早上 8:00 / 中午 12:00 / 晚上 19:00。
  String get display => '$label $hour:00';

  static DrinkSlot? fromTime(String raw) {
    final t = raw.trim();
    if (t.isEmpty) return null;
    for (final s in DrinkSlot.values) {
      if (s.time == t) return s;
    }
    return null;
  }

  /// 按当前时刻取默认时段（新建记录时用）。
  static DrinkSlot forNow(DateTime now) {
    if (now.hour >= 4 && now.hour < 11) return DrinkSlot.morning;
    if (now.hour >= 11 && now.hour < 17) return DrinkSlot.noon;
    return DrinkSlot.evening;
  }
}

/// 喝酒记录数据模型（本地 JSON 存于 GetStorage，可随云同步）。
class DrinkRecord {
  final String id;
  final String date; // yyyy-MM-dd
  final String time; // HH:mm（早上 08:00 / 中午 12:00 / 晚上 19:00；旧记录为空）
  final List<String> hosts; // 主人家（可多选）
  final List<String> companions; // 跟谁喝（可多选）
  final String place; // 地点
  final double baijiuLiang; // 白酒（两）
  final String baijiuBrand; // 白酒牌子
  final int beerBottles; // 几瓶啤酒
  final String beerBrand; // 啤酒品牌
  final int drunkenness; // 醉酒程度 1-5 星
  final double cost; // 花费（元）
  final String note; // 备注

  const DrinkRecord({
    required this.id,
    required this.date,
    this.time = '',
    this.hosts = const [],
    this.companions = const [],
    this.place = '',
    this.baijiuLiang = 0,
    this.baijiuBrand = '',
    this.beerBottles = 0,
    this.beerBrand = '',
    this.drunkenness = 3,
    this.cost = 0,
    this.note = '',
  });

  factory DrinkRecord.fromJson(Map<String, dynamic> json) {
    List<String> parseNames(dynamic raw) {
      final list = <String>[];
      if (raw is List) {
        for (final e in raw) {
          final s = e.toString().trim();
          if (s.isNotEmpty && !list.contains(s)) list.add(s);
        }
      }
      return list;
    }

    return DrinkRecord(
      id: (json['id'] ?? '').toString(),
      date: (json['date'] ?? '').toString(),
      time: _normalizeTime(json['time']),
      hosts: parseNames(json['hosts']),
      companions: parseNames(json['companions']),
      place: (json['place'] ?? '').toString(),
      baijiuLiang: ((json['baijiuLiang'] as num?)?.toDouble() ?? 0)
          .clamp(0, 999999)
          .toDouble(),
      baijiuBrand: (json['baijiuBrand'] ?? '').toString(),
      beerBottles:
          ((json['beerBottles'] as num?)?.toInt() ?? 0).clamp(0, 99999).toInt(),
      beerBrand: (json['beerBrand'] ?? '').toString(),
      drunkenness:
          ((json['drunkenness'] as num?)?.toInt() ?? 3).clamp(1, 5).toInt(),
      cost: ((json['cost'] as num?)?.toDouble() ?? 0)
          .clamp(0, 9999999)
          .toDouble(),
      note: (json['note'] ?? '').toString(),
    );
  }

  DrinkRecord copyWith({
    String? id,
    String? date,
    String? time,
    List<String>? hosts,
    List<String>? companions,
    String? place,
    double? baijiuLiang,
    String? baijiuBrand,
    int? beerBottles,
    String? beerBrand,
    int? drunkenness,
    double? cost,
    String? note,
  }) {
    return DrinkRecord(
      id: id ?? this.id,
      date: date ?? this.date,
      time: time ?? this.time,
      hosts: hosts ?? this.hosts,
      companions: companions ?? this.companions,
      place: place ?? this.place,
      baijiuLiang: baijiuLiang ?? this.baijiuLiang,
      baijiuBrand: baijiuBrand ?? this.baijiuBrand,
      beerBottles: beerBottles ?? this.beerBottles,
      beerBrand: beerBrand ?? this.beerBrand,
      drunkenness: drunkenness ?? this.drunkenness,
      cost: cost ?? this.cost,
      note: note ?? this.note,
    );
  }

  /// 把 "HH:mm" / "H:mm" 规范成两位小时；非法或空值返回空字符串。
  static String _normalizeTime(dynamic raw) {
    final s = (raw ?? '').toString().trim();
    if (s.isEmpty) return '';
    final m = RegExp(r'^(\d{1,2}):(\d{2})$').firstMatch(s);
    if (m == null) return '';
    final h = int.tryParse(m.group(1)!);
    final min = int.tryParse(m.group(2)!);
    if (h == null || min == null || h > 23 || min > 59) return '';
    return '${h.toString().padLeft(2, '0')}:${min.toString().padLeft(2, '0')}';
  }

  /// 对应的时段（不是 8:00 / 12:00 / 19:00 时为空）。
  DrinkSlot? get slot => DrinkSlot.fromTime(time);

  /// 日期 + 时段的完整时间；旧记录没有时间则为 null。
  DateTime? get dateTime {
    final d = DateTime.tryParse(date);
    if (d == null || time.isEmpty) return null;
    final parts = time.split(':');
    final h = int.tryParse(parts[0]);
    final m = int.tryParse(parts[1]);
    if (h == null || m == null) return null;
    return DateTime(d.year, d.month, d.day, h, m);
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'date': date,
        'time': time,
        'hosts': hosts,
        'companions': companions,
        'place': place,
        'baijiuLiang': baijiuLiang,
        'baijiuBrand': baijiuBrand,
        'beerBottles': beerBottles,
        'beerBrand': beerBrand,
        'drunkenness': drunkenness,
        'cost': cost,
        'note': note,
      };
}