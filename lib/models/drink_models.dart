/// 喝酒记录数据模型（本地 JSON 存于 GetStorage，可随云同步）。
class DrinkRecord {
  final String id;
  final String date; // yyyy-MM-dd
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

  Map<String, dynamic> toJson() => {
        'id': id,
        'date': date,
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