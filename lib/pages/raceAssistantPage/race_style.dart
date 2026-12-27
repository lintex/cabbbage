import 'package:cabbbage/models/race_extra.dart';
import 'package:cabbbage/tools/tools.dart';
import 'package:cabbbage/theme/glass.dart';
import 'package:flutter/material.dart';

/// 比赛助手统一视觉：强调色与仪表盘「马拉松」模块一致（暖橙）。
const Color kRaceAccent = Color(0xFFE07A3F);
const Color kRaceGreen = Color(0xFF08C160);
const Color kRaceBlue = Color(0xFF3370FF);
const Color kRaceYellow = Color(0xFFF0A44A);
const Color kRaceRed = Color(0xFFE8736A);
const Color kRaceGrey = Color(0xFF9AA0A6);

bool raceDark(BuildContext context) =>
    Theme.of(context).brightness == Brightness.dark;

Color raceInk(BuildContext context) =>
    Theme.of(context).colorScheme.inversePrimary;

Color raceSub(BuildContext context) => Theme.of(context).colorScheme.tertiary;

Color raceSurface(BuildContext context) => glassFill(context);

Color raceTint(BuildContext context, Color color) =>
    color.withValues(alpha: raceDark(context) ? 0.20 : 0.12);

/// 11 种比赛状态对应的颜色。
Color raceStatusColor(String s) {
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
  parts.add(withYear ? '${t.year}年${t.month}月${t.day}日' : '${t.month}月${t.day}日');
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

/// 胶囊小标签（状态 / 类型 / 场次等）。
class RacePill extends StatelessWidget {
  const RacePill({
    super.key,
    required this.text,
    required this.color,
    this.icon,
  });

  final String text;
  final Color color;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: raceTint(context, color),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 11, color: color),
            const SizedBox(width: 3),
          ],
          Text(
            text,
            style: TextStyle(
              fontSize: 10.5,
              fontWeight: FontWeight.w600,
              color: color,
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
    this.color = kRaceAccent,
    this.trailing,
  });

  final IconData icon;
  final String title;
  final Color color;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Container(
          width: 30,
          height: 30,
          decoration: BoxDecoration(
            color: raceTint(context, color),
            borderRadius: BorderRadius.circular(10),
          ),
          child: Icon(icon, size: 17, color: color),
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
    this.valueColor,
  });

  final IconData icon;
  final String label;
  final String value;
  final Color? valueColor;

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
            child: Icon(icon, size: 15, color: kRaceAccent),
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
                        : (valueColor ?? raceInk(context)),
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