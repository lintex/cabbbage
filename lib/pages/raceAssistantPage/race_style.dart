import 'package:cabbbage/models/race_extra.dart';
import 'package:cabbbage/theme/app_colors.dart';
import 'package:cabbbage/tools/tools.dart';
import 'package:flutter/material.dart';

/// 比赛助手统一视觉：全部取色自统一调色板（见 theme/app_colors.dart）。
/// 强调色与仪表盘「马拉松」模块一致（橙）。
const AppAccent kRaceAccent = kAccentOrange;
const AppAccent kRaceGreen = kAccentGreen;
const AppAccent kRaceBlue = kAccentBlue;
const AppAccent kRaceYellow = kAccentAmber;
const AppAccent kRaceRed = kAccentRed;
const AppAccent kRaceGrey = kAccentGrey;

bool raceDark(BuildContext context) => appIsDark(context);

Color raceInk(BuildContext context) => appInk(context);

Color raceSub(BuildContext context) => appSub(context);

Color raceSurface(BuildContext context) => appSurface(context);

Color raceTint(BuildContext context, AppAccent accent) =>
    accent.tint(context, lightAlpha: 0.12, darkAlpha: 0.20);

/// 11 种比赛状态对应的强调色。
AppAccent raceStatusAccent(String s) {
  const green = {'已中签', '已完赛', '候补中签', '执裁'};
  const blue = {'待抽签', '已报名'};
  const yellow = {'报名中'};
  const red = {'未报名', '未中签', '弃赛', '退赛'};
  if (green.contains(s)) return kRaceGreen;
  if (blue.contains(s)) return kRaceBlue;
  if (yellow.contains(s)) return kRaceYellow;
  if (red.contains(s)) return kRaceRed;
  return kRaceGrey;
}

const List<String> _raceWeekdays = [
  '',
  '周一',
  '周二',
  '周三',
  '周四',
  '周五',
  '周六',
  '周日'
];

String raceWeekday(DateTime d) => _raceWeekdays[d.weekday];

/// 比赛时间文案：2027年3月21日 周日 07:30。
String raceDateTimeText(
  DateTime? t, {
  bool withYear = true,
  bool withWeek = true,
  bool withTime = true,
}) {
  if (t == null) return '未设置时间';
  final parts = <String>[];
  parts.add(
      withYear ? '${t.year}年${t.month}月${t.day}日' : '${t.month}月${t.day}日');
  if (withWeek) parts.add(raceWeekday(t));
  if (withTime) parts.add('${Tools.pad2(t.hour)}:${Tools.pad2(t.minute)}');
  return parts.join(' ');
}

/// 倒计时拆分结果：还有 / 已过 + 数字 + 单位。
class RaceCountdown {
  const RaceCountdown({
    required this.label,
    required this.value,
    required this.unit,
    required this.expired,
  });

  final String label;
  final String value;
  final String unit;
  final bool expired;
}

RaceCountdown raceCountdown(DateTime? t) {
  if (t == null) {
    return const RaceCountdown(
        label: '', value: '--', unit: '', expired: false);
  }
  final diff = t.difference(DateTime.now());
  if (diff.isNegative) {
    final days = ((-diff.inMinutes) / 1440).ceil();
    return RaceCountdown(
      label: '已过',
      value: days <= 0 ? '0' : '$days',
      unit: '天',
      expired: true,
    );
  }
  final mins = diff.inMinutes;
  if (mins < 1440) {
    final hours = diff.inHours;
    if (hours <= 0) {
      return RaceCountdown(
        label: '还有',
        value: '${mins.clamp(0, 59)}',
        unit: '分钟',
        expired: false,
      );
    }
    return RaceCountdown(
        label: '还有', value: '$hours', unit: '小时', expired: false);
  }
  return RaceCountdown(
    label: '还有',
    value: '${(mins / 1440).ceil()}',
    unit: '天',
    expired: false,
  );
}

/// 抽签日期 + 时间文案（空字段自动省略）。
String raceLotteryDateTimeText(RaceExtra ex) {
  final d = ex.lotteryDate.trim();
  final t = ex.lotteryTime.trim();
  if (d.isEmpty && t.isEmpty) return '';
  if (d.isEmpty) return t;
  if (t.isEmpty) return d;
  return '$d $t';
}

/// 距抽签提示文案（未设置抽签日期时为空）。
String raceLotteryHint(RaceExtra ex) {
  if (ex.lotteryDate.isEmpty) return '';
  final t = DateTime.tryParse(
      '${ex.lotteryDate} ${ex.lotteryTime.isEmpty ? '00:00' : ex.lotteryTime}');
  if (t == null) return '';
  final diff = t.difference(DateTime.now());
  if (diff.isNegative) return '抽签已过';
  final days = (diff.inMinutes / 1440).ceil();
  if (days <= 0) return '今天抽签';
  return '距抽签 $days 天';
}

/// 报名截止日期 + 时间文案（空字段自动省略）。
String raceSignupDeadlineText(RaceExtra ex) {
  final d = ex.signupDeadlineDate.trim();
  final t = ex.signupDeadlineTime.trim();
  if (d.isEmpty) return t;
  if (t.isEmpty) return d;
  return '$d $t';
}

/// 距报名截止提示文案（未设置报名截止日期时为空）。
String raceSignupDeadlineHint(RaceExtra ex) {
  final d = ex.signupDeadlineDate.trim();
  if (d.isEmpty) return '';
  final t = ex.signupDeadlineTime.trim();
  final deadline =
      DateTime.tryParse('$d ${t.isEmpty ? '23:59' : t}');
  if (deadline == null) return '';
  final now = DateTime.now();
  if (deadline.difference(now).isNegative) return '报名已截止';
  final today = DateTime(now.year, now.month, now.day);
  final deadlineDay = DateTime(deadline.year, deadline.month, deadline.day);
  final days = deadlineDay.difference(today).inDays;
  if (days <= 0) return '今天报名截止';
  return '距报名截止 $days 天';
}

/// 报名截止是否已经过了（未填写截止日期时为 false）。
bool raceSignupClosed(RaceExtra ex) {
  final d = ex.signupDeadlineDate.trim();
  if (d.isEmpty) return false;
  final t = ex.signupDeadlineTime.trim();
  final deadline =
      DateTime.tryParse('$d ${t.isEmpty ? '23:59' : t}');
  if (deadline == null) return false;
  return deadline.difference(DateTime.now()).isNegative;
}

/// 详情页「机票式」票面顶部渐变：两种主题下都压得足够深，保证白色文字对比度 ≥ 4.5:1。
List<Color> raceBandColors(BuildContext context) {
  final base = kRaceAccent.light;
  if (raceDark(context)) {
    return [
      Color.lerp(base, Colors.black, 0.18)!,
      Color.lerp(base, Colors.black, 0.42)!,
    ];
  }
  return [
    base,
    Color.lerp(base, Colors.black, 0.22)!,
  ];
}

/// 票面卡片底色：日间纯白（贴近实体机票），夜间用主题卡片面。
Color raceTicketSurface(BuildContext context) =>
    raceDark(context) ? Theme.of(context).colorScheme.surface : Colors.white;

/// 胶囊小标签（状态 / 类型 / 场次等）。
class RacePill extends StatelessWidget {
  const RacePill({
    super.key,
    required this.text,
    required this.accent,
    this.icon,
  });

  final String text;
  final AppAccent accent;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final fg = accent.ink(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: accent.tint(context, lightAlpha: 0.12, darkAlpha: 0.20),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 11, color: fg),
            const SizedBox(width: 3),
          ],
          Text(
            text,
            style: TextStyle(
              fontSize: 10.5,
              fontWeight: FontWeight.w600,
              color: fg,
              height: 1.2,
            ),
          ),
        ],
      ),
    );
  }
}

/// 卡片标题：圆角色块图标 + 标题 + 右侧内容。
class RaceCardHeader extends StatelessWidget {
  const RaceCardHeader({
    super.key,
    required this.icon,
    required this.title,
    this.accent = kRaceAccent,
    this.trailing,
  });

  final IconData icon;
  final String title;
  final AppAccent accent;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Container(
          width: 30,
          height: 30,
          decoration: BoxDecoration(
            color: raceTint(context, accent),
            borderRadius: BorderRadius.circular(10),
          ),
          child: Icon(icon, size: 17, color: accent.ink(context)),
        ),
        const SizedBox(width: 9),
        Text(
          title,
          style: TextStyle(
            fontSize: 15,
            fontWeight: FontWeight.w700,
            letterSpacing: 0.2,
            color: raceInk(context),
          ),
        ),
        const Spacer(),
        if (trailing != null) trailing!,
      ],
    );
  }
}

/// 详情页信息行：浅色圆角底 + 图标 + 标签 / 内容。
class RaceInfoTile extends StatelessWidget {
  const RaceInfoTile({
    super.key,
    required this.icon,
    required this.label,
    required this.value,
    this.valueAccent,
  });

  final IconData icon;
  final String label;
  final String value;

  /// 非空时用该强调色的 ink 作为值的颜色（如比赛状态、类型）。
  final AppAccent? valueAccent;

  @override
  Widget build(BuildContext context) {
    final empty = value.trim().isEmpty;
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
      decoration: BoxDecoration(
        color: raceSurface(context),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          Container(
            width: 28,
            height: 28,
            decoration: BoxDecoration(
              color: raceTint(context, kRaceAccent),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Icon(icon, size: 15, color: kRaceAccent.ink(context)),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: TextStyle(fontSize: 10.5, color: raceSub(context)),
                ),
                const SizedBox(height: 2),
                Text(
                  empty ? '未填写' : value,
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: empty ? FontWeight.w400 : FontWeight.w600,
                    color: empty
                        ? raceSub(context)
                        : (valueAccent?.ink(context) ?? raceInk(context)),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
