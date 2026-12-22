// 中国田径协会大众选手等级评定标准（内置数据，源自小西工具 rankData.js）
// 仅包含纯 Dart 数据与计算，便于单元测试。

class RankStandard {
  final String label;
  final int ageMin;
  final int ageMax;
  final int elite; // 精英级阈值（秒）
  final int first; // 一级阈值（秒）
  final int second; // 二级阈值（秒）

  const RankStandard({
    required this.label,
    required this.ageMin,
    required this.ageMax,
    required this.elite,
    required this.first,
    required this.second,
  });
}

class RankResult {
  final String grade; // 精英级 / 一级 / 二级 / 未达标
  final int elite;
  final int first;
  final int second;
  final String ageLabel;

  const RankResult({
    required this.grade,
    required this.elite,
    required this.first,
    required this.second,
    required this.ageLabel,
  });
}

const List<String> kRankEvents = ['马拉松', '半程马拉松', '10公里', '5公里'];

const Map<String, Map<String, List<RankStandard>>> kRankStandards = {
  '马拉松': {
    '男': [
      RankStandard(label: '34岁以下', ageMin: 0, ageMax: 34, elite: 10800, first: 12600, second: 14400),
      RankStandard(label: '35-39', ageMin: 35, ageMax: 39, elite: 11400, first: 13200, second: 15000),
      RankStandard(label: '40-44', ageMin: 40, ageMax: 44, elite: 11700, first: 13500, second: 15300),
      RankStandard(label: '45-49', ageMin: 45, ageMax: 49, elite: 12000, first: 13800, second: 15600),
      RankStandard(label: '50-54', ageMin: 50, ageMax: 54, elite: 12600, first: 14400, second: 16200),
      RankStandard(label: '55-59', ageMin: 55, ageMax: 59, elite: 13200, first: 15000, second: 16800),
      RankStandard(label: '60-64', ageMin: 60, ageMax: 64, elite: 13800, first: 15600, second: 17400),
      RankStandard(label: '65岁以上', ageMin: 65, ageMax: 999, elite: 14400, first: 16200, second: 18000),
    ],
    '女': [
      RankStandard(label: '34岁以下', ageMin: 0, ageMax: 34, elite: 12000, first: 13800, second: 15600),
      RankStandard(label: '35-39', ageMin: 35, ageMax: 39, elite: 12600, first: 14400, second: 16200),
      RankStandard(label: '40-44', ageMin: 40, ageMax: 44, elite: 12900, first: 14700, second: 16500),
      RankStandard(label: '45-49', ageMin: 45, ageMax: 49, elite: 13200, first: 15000, second: 16800),
      RankStandard(label: '50-54', ageMin: 50, ageMax: 54, elite: 13800, first: 15600, second: 17400),
      RankStandard(label: '55-59', ageMin: 55, ageMax: 59, elite: 14400, first: 16200, second: 18000),
      RankStandard(label: '60-64', ageMin: 60, ageMax: 64, elite: 15600, first: 17400, second: 19200),
      RankStandard(label: '65岁以上', ageMin: 65, ageMax: 999, elite: 16200, first: 18000, second: 19800),
    ],
  },
  '半程马拉松': {
    '男': [
      RankStandard(label: '34岁以下', ageMin: 0, ageMax: 34, elite: 5100, first: 5700, second: 6900),
      RankStandard(label: '35-39', ageMin: 35, ageMax: 39, elite: 5400, first: 6000, second: 7200),
      RankStandard(label: '40-44', ageMin: 40, ageMax: 44, elite: 5520, first: 6120, second: 7320),
      RankStandard(label: '45-49', ageMin: 45, ageMax: 49, elite: 5700, first: 6300, second: 7500),
      RankStandard(label: '50-54', ageMin: 50, ageMax: 54, elite: 6000, first: 6600, second: 7800),
      RankStandard(label: '55-59', ageMin: 55, ageMax: 59, elite: 6300, first: 6900, second: 8100),
      RankStandard(label: '60-64', ageMin: 60, ageMax: 64, elite: 6600, first: 7200, second: 8400),
      RankStandard(label: '65岁以上', ageMin: 65, ageMax: 999, elite: 6900, first: 7500, second: 8700),
    ],
    '女': [
      RankStandard(label: '34岁以下', ageMin: 0, ageMax: 34, elite: 5700, first: 6300, second: 7500),
      RankStandard(label: '35-39', ageMin: 35, ageMax: 39, elite: 6000, first: 6600, second: 7800),
      RankStandard(label: '40-44', ageMin: 40, ageMax: 44, elite: 6120, first: 6720, second: 7920),
      RankStandard(label: '45-49', ageMin: 45, ageMax: 49, elite: 6300, first: 6900, second: 8100),
      RankStandard(label: '50-54', ageMin: 50, ageMax: 54, elite: 6600, first: 7200, second: 8400),
      RankStandard(label: '55-59', ageMin: 55, ageMax: 59, elite: 6900, first: 7500, second: 8700),
      RankStandard(label: '60-64', ageMin: 60, ageMax: 64, elite: 7500, first: 8100, second: 9300),
      RankStandard(label: '65岁以上', ageMin: 65, ageMax: 999, elite: 7800, first: 8400, second: 9600),
    ],
  },
  '10公里': {
    '男': [
      RankStandard(label: '34岁以下', ageMin: 0, ageMax: 34, elite: 2220, first: 2520, second: 3120),
      RankStandard(label: '35-39', ageMin: 35, ageMax: 39, elite: 2280, first: 2580, second: 3180),
      RankStandard(label: '40-44', ageMin: 40, ageMax: 44, elite: 2340, first: 2640, second: 3240),
      RankStandard(label: '45-49', ageMin: 45, ageMax: 49, elite: 2400, first: 2700, second: 3300),
      RankStandard(label: '50-54', ageMin: 50, ageMax: 54, elite: 2460, first: 2760, second: 3360),
      RankStandard(label: '55-59', ageMin: 55, ageMax: 59, elite: 2520, first: 2820, second: 3420),
      RankStandard(label: '60-64', ageMin: 60, ageMax: 64, elite: 2580, first: 2880, second: 3480),
      RankStandard(label: '65岁以上', ageMin: 65, ageMax: 999, elite: 2640, first: 2940, second: 3540),
    ],
    '女': [
      RankStandard(label: '34岁以下', ageMin: 0, ageMax: 34, elite: 2820, first: 3120, second: 3720),
      RankStandard(label: '35-39', ageMin: 35, ageMax: 39, elite: 2880, first: 3180, second: 3780),
      RankStandard(label: '40-44', ageMin: 40, ageMax: 44, elite: 2940, first: 3240, second: 3840),
      RankStandard(label: '45-49', ageMin: 45, ageMax: 49, elite: 3000, first: 3300, second: 3900),
      RankStandard(label: '50-54', ageMin: 50, ageMax: 54, elite: 3060, first: 3360, second: 3960),
      RankStandard(label: '55-59', ageMin: 55, ageMax: 59, elite: 3120, first: 3420, second: 4020),
      RankStandard(label: '60-64', ageMin: 60, ageMax: 64, elite: 3180, first: 3480, second: 4080),
      RankStandard(label: '65岁以上', ageMin: 65, ageMax: 999, elite: 3240, first: 3540, second: 4140),
    ],
  },
  '5公里': {
    '男': [
      RankStandard(label: '34岁以下', ageMin: 0, ageMax: 34, elite: 1080, first: 1260, second: 1560),
      RankStandard(label: '35-39', ageMin: 35, ageMax: 39, elite: 1140, first: 1320, second: 1620),
      RankStandard(label: '40-44', ageMin: 40, ageMax: 44, elite: 1200, first: 1380, second: 1680),
      RankStandard(label: '45-49', ageMin: 45, ageMax: 49, elite: 1260, first: 1440, second: 1740),
      RankStandard(label: '50-54', ageMin: 50, ageMax: 54, elite: 1320, first: 1500, second: 1800),
      RankStandard(label: '55-59', ageMin: 55, ageMax: 59, elite: 1380, first: 1560, second: 1860),
      RankStandard(label: '60-64', ageMin: 60, ageMax: 64, elite: 1440, first: 1620, second: 1920),
      RankStandard(label: '65岁以上', ageMin: 65, ageMax: 999, elite: 1500, first: 1680, second: 1980),
    ],
    '女': [
      RankStandard(label: '34岁以下', ageMin: 0, ageMax: 34, elite: 1260, first: 1440, second: 1740),
      RankStandard(label: '35-39', ageMin: 35, ageMax: 39, elite: 1320, first: 1500, second: 1800),
      RankStandard(label: '40-44', ageMin: 40, ageMax: 44, elite: 1380, first: 1560, second: 1860),
      RankStandard(label: '45-49', ageMin: 45, ageMax: 49, elite: 1440, first: 1620, second: 1920),
      RankStandard(label: '50-54', ageMin: 50, ageMax: 54, elite: 1500, first: 1680, second: 1980),
      RankStandard(label: '55-59', ageMin: 55, ageMax: 59, elite: 1560, first: 1740, second: 2040),
      RankStandard(label: '60-64', ageMin: 60, ageMax: 64, elite: 1620, first: 1800, second: 2100),
      RankStandard(label: '65岁以上', ageMin: 65, ageMax: 999, elite: 1680, first: 1860, second: 2160),
    ],
  },
};

/// 秒 -> "H:MM:SS" 或 "MM:SS"
String formatRankTime(int sec) {
  final s = sec < 0 ? 0 : sec;
  final h = s ~/ 3600;
  final m = (s % 3600) ~/ 60;
  final ss = s % 60;
  final mm = m.toString().padLeft(2, '0');
  final sss = ss.toString().padLeft(2, '0');
  if (h > 0) return '$h:$mm:$sss';
  return '$mm:$sss';
}

/// 评定等级。参数或年龄非法返回 null。
RankResult? evaluateRank({
  required String event,
  required String gender,
  required int age,
  required int timeSeconds,
}) {
  if (event.isEmpty || gender.isEmpty) return null;
  if (age < 1) return null;
  final list = kRankStandards[event]?[gender];
  if (list == null) return null;

  RankStandard? group;
  for (final g in list) {
    if (age >= g.ageMin && age <= g.ageMax) {
      group = g;
      break;
    }
  }
  if (group == null) return null;

  String grade;
  if (timeSeconds <= group.elite) {
    grade = '精英级';
  } else if (timeSeconds <= group.first) {
    grade = '一级';
  } else if (timeSeconds <= group.second) {
    grade = '二级';
  } else {
    grade = '未达标';
  }
  return RankResult(
    grade: grade,
    elite: group.elite,
    first: group.first,
    second: group.second,
    ageLabel: group.label,
  );
}
