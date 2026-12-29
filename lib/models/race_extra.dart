// 马拉松赛事扩展信息：比赛类型、11 种比赛状态、抽签日期/时间、报名截止日期/时间。
// 由于 Isar 的 Marathon 模型保持原字段不动，扩展信息按赛事 id 存在本地 JSON 里。

class RaceExtra {
  String events; // 比赛类型
  String raceStatus; // 比赛状态
  String lotteryDate; // 抽签日期 yyyy-MM-dd（可为空）
  String lotteryTime; // 抽签时间 HH:mm（可为空）
  String signupDeadlineDate; // 报名截止日期 yyyy-MM-dd（可为空）
  String signupDeadlineTime; // 报名截止时间 HH:mm（可为空，空时按 23:59 计算）

  RaceExtra({
    this.events = '',
    this.raceStatus = '未开始',
    this.lotteryDate = '',
    this.lotteryTime = '',
    this.signupDeadlineDate = '',
    this.signupDeadlineTime = '',
  });

  factory RaceExtra.fromJson(Map<String, dynamic> json) {
    return RaceExtra(
      events: (json['events'] ?? '').toString(),
      raceStatus: (json['raceStatus'] ?? '未开始').toString(),
      lotteryDate: (json['lotteryDate'] ?? '').toString(),
      lotteryTime: (json['lotteryTime'] ?? '').toString(),
      signupDeadlineDate: (json['signupDeadlineDate'] ?? '').toString(),
      signupDeadlineTime: (json['signupDeadlineTime'] ?? '').toString(),
    );
  }

  Map<String, dynamic> toJson() => {
        'events': events,
        'raceStatus': raceStatus,
        'lotteryDate': lotteryDate,
        'lotteryTime': lotteryTime,
        'signupDeadlineDate': signupDeadlineDate,
        'signupDeadlineTime': signupDeadlineTime,
      };
}

const List<String> raceEventTypes = [
  '马拉松',
  '半程马拉松',
  '越野赛',
  '健康跑',
  '其他',
];

const List<String> raceStatusOptions = [
  '未开始',
  '已中签',
  '执裁',
  '待抽签',
  '已完赛',
  '报名中',
  '候补中签',
  '未报名',
  '未中签',
  '弃赛',
  '退赛',
];

/// 「未确定」状态：归入比赛助手的未确定分组。
const List<String> _uncertainStatuses = [
  '未报名',
  '未中签',
  '弃赛',
  '退赛',
  '未开始',
  '待抽签',
  '报名中',
];

bool isUncertainRaceStatus(String status) =>
    _uncertainStatuses.contains(status);

/// 把旧版 isChosen（0 未报名/1 已中签/2 未中签/3 已报名）映射为文字状态。
String statusFromChosen(int isChosen) {
  switch (isChosen) {
    case 1:
      return '已中签';
    case 2:
      return '未中签';
    case 3:
      return '待抽签'; // 历史「已报名」统一归为待抽签
    case 0:
    default:
      return '未报名';
  }
}

/// 把文字状态映射回旧版 isChosen，兼容首页/旧查询的筛选。
int chosenFromStatus(String status) {
  switch (status) {
    case '已中签':
    case '候补中签':
    case '执裁':
    case '已完赛':
      return 1;
    case '未中签':
      return 2;
    case '待抽签':
    case '报名中':
      return 3;
    case '未报名':
    case '未开始':
    case '弃赛':
    case '退赛':
    default:
      return 0;
  }
}
