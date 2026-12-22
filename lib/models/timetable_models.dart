// 课程表数据模型（可编辑：节次时间、课程/地点/老师，按「节次_星期」存格子）

class TimetableCell {
  String cls; // 班级/课程名
  String loc; // 地点
  String teacher; // 老师

  TimetableCell({this.cls = '', this.loc = '', this.teacher = ''});

  bool get isEmpty => cls.trim().isEmpty && loc.trim().isEmpty && teacher.trim().isEmpty;

  factory TimetableCell.fromJson(Map<String, dynamic> json) {
    return TimetableCell(
      cls: (json['cls'] ?? '').toString(),
      loc: (json['loc'] ?? '').toString(),
      teacher: (json['teacher'] ?? '').toString(),
    );
  }

  Map<String, dynamic> toJson() => {'cls': cls, 'loc': loc, 'teacher': teacher};
}

class TimetablePeriod {
  String label; // 节次，如 "1"、"午休"
  String time; // 时间段，如 "08:00-08:45"，可为空

  TimetablePeriod({required this.label, this.time = ''});

  factory TimetablePeriod.fromJson(Map<String, dynamic> json) {
    return TimetablePeriod(
      label: (json['label'] ?? '').toString(),
      time: (json['time'] ?? '').toString(),
    );
  }

  Map<String, dynamic> toJson() => {'label': label, 'time': time};
}
