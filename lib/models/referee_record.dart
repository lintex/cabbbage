import 'package:cabbbage/models/race_record.dart';

/// 执裁记录（本地 JSON 存于 GetStorage，可随云同步）。
///
/// 只保留赛事基本信息：赛事名称、日期、起跑时间、比赛项目、省份 / 城市、
/// 赛事类型、备注；不记录成绩与参赛相关字段（参赛号、完赛成绩、排名、
/// 人数、跑鞋、起终点、酒店、领物点等）。
/// 项目 / 省份 / 城市 / 赛事类型的可选项直接复用参赛记录里的常量。
class RefereeRecord {
  RefereeRecord({
    required this.id,
    required this.no,
    required this.name,
    this.date = '',
    this.startTime = '',
    this.event = '',
    this.province = '',
    this.city = '',
    this.note = '',
    List<String> raceTypes = const [],
  }) : raceTypes = List<String>.from(raceTypes);

  /// 记录唯一 id（云端同步主键）
  final String id;

  /// 参加的第几次执裁，列表按比赛日期倒序排列
  final int no;

  /// 赛事名称
  final String name;

  /// 比赛日期 yyyy-MM-dd
  final String date;

  /// 起跑时间 HH:mm（可为空）
  final String startTime;

  /// 比赛项目（单选，如 全马 / 半马 / 50公里）
  final String event;

  /// 省份（单选）
  final String province;

  /// 城市（单选）
  final String city;

  /// 备注
  final String note;

  /// 赛事类型（多选，如 金标 / 省会 / 越野跑）
  final List<String> raceTypes;

  static List<String> _stringList(dynamic raw) {
    final out = <String>[];
    if (raw is List) {
      for (final e in raw) {
        final s = e.toString().trim();
        if (s.isNotEmpty && !out.contains(s)) out.add(s);
      }
    } else if (raw is String) {
      for (final part in raw.split(RegExp(r'[,，]'))) {
        final s = part.trim();
        if (s.isNotEmpty && !out.contains(s)) out.add(s);
      }
    }
    return out;
  }

  factory RefereeRecord.fromJson(Map<String, dynamic> json) {
    final rawNo = json['no'];
    final no = rawNo is int
        ? rawNo
        : int.tryParse((rawNo ?? '').toString().trim()) ?? 0;
    return RefereeRecord(
      id: (json['id'] ?? '').toString(),
      no: no,
      name: (json['name'] ?? '').toString(),
      date: (json['date'] ?? '').toString(),
      startTime: (json['startTime'] ?? '').toString(),
      event: (json['event'] ?? '').toString(),
      province: (json['province'] ?? '').toString(),
      city: (json['city'] ?? '').toString(),
      note: (json['note'] ?? '').toString(),
      raceTypes: _stringList(json['raceTypes']),
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'no': no,
        'name': name,
        'date': date,
        'startTime': startTime,
        'event': event,
        'province': province,
        'city': city,
        'note': note,
        'raceTypes': raceTypes,
      };

  /// 比赛日期展示：2026年10月25日（解析失败时原样返回）。
  String get dateLabel {
    final d = DateTime.tryParse(date);
    if (d == null) return date;
    return '${d.year}年${d.month}月${d.day}日';
  }

  /// 列表用短日期：2026.10.25。
  String get dateShortLabel {
    final d = DateTime.tryParse(date);
    if (d == null) return date;
    return '${d.year}.${_two(d.month)}.${_two(d.day)}';
  }

  /// 日期 + 起跑时间（未设置时间时只显示日期）。
  String get dateTimeLabel =>
      startTime.trim().isEmpty ? dateLabel : '$dateLabel ${startTime.trim()}';

  static String _two(int n) => n < 10 ? '0$n' : '$n';

  /// 项目 / 省份 / 城市 / 赛事类型的候选项统一复用参赛记录里的常量。
  static const List<String> projectOptions = raceProjectOptions;
  static const List<String> typeOptions = raceTypeOptions;
  static const List<String> provinceOptions = raceProvinceOptions;
  static const Map<String, List<String>> provinceCities = raceProvinceCities;
}
