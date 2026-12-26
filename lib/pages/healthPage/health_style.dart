import 'package:cabbbage/tools/tools.dart';
import 'package:flutter/material.dart';
import 'package:cabbbage/theme/glass.dart';

/// 健康记录页统一视觉：强调色与仪表盘「健康」模块保持一致。
const Color kHealthAccent = Color(0xFF3CB371);
const Color kHealthUp = Color(0xFFE8736A);
const Color kHealthDown = Color(0xFF08C160);

/// 体重 / 锻炼 / 饮食三个 Tab 的分类色。
const Color kWeightColor = Color(0xFF08C160);
const Color kExercisePush = Color(0xFFE8736A);
const Color kExerciseSit = Color(0xFFF0A44A);
const Color kExerciseSquat = Color(0xFF4A90D9);
const Color kExerciseCurl = Color(0xFF9B59B6);
const Color kExerciseRun = Color(0xFFE74C3C);
const Color kExerciseRide = Color(0xFF08C160);
const Color kDietBreakfast = Color(0xFF5B8FF9);
const Color kDietLunch = Color(0xFFF6BD16);
const Color kDietDinner = Color(0xFFE8684A);

bool healthDark(BuildContext context) =>
    Theme.of(context).brightness == Brightness.dark;

Color healthInk(BuildContext context) =>
    Theme.of(context).colorScheme.inversePrimary;

Color healthSub(BuildContext context) => Theme.of(context).colorScheme.tertiary;

Color healthSurface(BuildContext context) => glassFill(context);

/// 强调色的浅色底（日间 10% / 暗黑 18%）。
Color healthTint(BuildContext context, Color color) =>
    color.withOpacity(healthDark(context) ? 0.18 : 0.10);

/// 胶囊小标签，用于「已记录 / 条数 / 变化值」等状态展示。
class HealthPill extends StatelessWidget {
  const HealthPill({
    super.key,
    required this.text,
    this.color = kHealthAccent,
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
        color: healthTint(context, color),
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

/// 卡片标题行：圆角色块图标 + 标题 + 右侧动作 / 状态。
class HealthCardHeader extends StatelessWidget {
  const HealthCardHeader({
    super.key,
    required this.icon,
    required this.title,
    this.color = kHealthAccent,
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
            color: healthTint(context, color),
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
            color: healthInk(context),
          ),
        ),
        const Spacer(),
        if (trailing != null) trailing!,
      ],
    );
  }
}

/// 页面主操作按钮（强调色实心 + 白字）。
class HealthPrimaryButton extends StatelessWidget {
  const HealthPrimaryButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.icon = Icons.check_rounded,
  });

  final String label;
  final VoidCallback onPressed;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: double.infinity,
      height: 46,
      child: ElevatedButton.icon(
        onPressed: onPressed,
        icon: Icon(icon, size: 18),
        label: Text(
          label,
          style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
        ),
        style: ElevatedButton.styleFrom(
          backgroundColor: kHealthAccent,
          foregroundColor: Colors.white,
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(13),
          ),
        ),
      ),
    );
  }
}

/// 最近 4 天的快捷日期选择（今天 / 昨天 / 前天 / 大前天）。
class HealthDateBar extends StatelessWidget {
  const HealthDateBar({
    super.key,
    required this.value,
    required this.onChanged,
  });

  final String value;
  final ValueChanged<String> onChanged;

  static const List<String> _labels = ['今天', '昨天', '前天', '大前天'];

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: glassFill(context),
        borderRadius: BorderRadius.circular(13),
      ),
      child: Row(
        children: List<Widget>.generate(4, (i) {
          final date = Tools.dateStr(-i);
          final selected = date == value;
          return Expanded(
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () => onChanged(date),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 180),
                padding: const EdgeInsets.symmetric(vertical: 7),
                decoration: BoxDecoration(
                  color: selected ? kHealthAccent : Colors.transparent,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Column(
                  children: [
                    Text(
                      _labels[i],
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight:
                            selected ? FontWeight.w700 : FontWeight.w500,
                        color: selected ? Colors.white : healthInk(context),
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      Tools.fmtMD(date),
                      style: TextStyle(
                        fontSize: 10,
                        color: selected ? Colors.white70 : healthSub(context),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        }),
      ),
    );
  }
}

/// 历史记录左侧的日期徽标：大号「日」+ 小号「月」。
class HealthDateBadge extends StatelessWidget {
  const HealthDateBadge({
    super.key,
    required this.date,
    this.color = kHealthAccent,
  });

  final String date;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final d = Tools.parseYMD(date);
    return Container(
      width: 42,
      height: 42,
      decoration: BoxDecoration(
        color: healthTint(context, color),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text(
            '${d.day}',
            style: TextStyle(
              fontSize: 17,
              fontWeight: FontWeight.w800,
              height: 1.0,
              color: healthInk(context),
            ),
          ),
          const SizedBox(height: 2),
          Text(
            '${d.month}月',
            style: TextStyle(
              fontSize: 9,
              height: 1.0,
              color: healthSub(context),
            ),
          ),
        ],
      ),
    );
  }
}

/// 数字去掉多余的 0：5.0 -> 5，5.2 -> 5.2。
String healthTrimNum(double v) =>
    v == v.roundToDouble() ? v.toStringAsFixed(0) : v.toStringAsFixed(1);

String healthWeekday(String date) {
  const names = ['', '周一', '周二', '周三', '周四', '周五', '周六', '周日'];
  return names[Tools.parseYMD(date).weekday];
}

String healthRelativeDay(String date) {
  if (date == Tools.dateStr(0)) return '今天';
  if (date == Tools.dateStr(-1)) return '昨天';
  if (date == Tools.dateStr(-2)) return '前天';
  return '';
}

/// 空状态提示。
class HealthEmpty extends StatelessWidget {
  const HealthEmpty({super.key, required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 18),
      child: Column(
        children: [
          Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(
              color: healthTint(context, kHealthAccent),
              shape: BoxShape.circle,
            ),
            child: Icon(icon, size: 20, color: kHealthAccent),
          ),
          const SizedBox(height: 8),
          Text(
            text,
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 12, color: healthSub(context)),
          ),
        ],
      ),
    );
  }
}

/// 图表容器：在卡片里嵌一层浅色圆角面板。
class HealthChartPanel extends StatelessWidget {
  const HealthChartPanel({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.fromLTRB(2, 10, 8, 4),
  });

  final Widget child;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: padding,
      decoration: BoxDecoration(
        color: healthSurface(context),
        borderRadius: BorderRadius.circular(12),
      ),
      child: child,
    );
  }
}

/// 图例小胶囊：色点 + 名称 + 均值。
class HealthLegendChip extends StatelessWidget {
  const HealthLegendChip({
    super.key,
    required this.label,
    required this.color,
    this.value,
  });

  final String label;
  final Color color;
  final String? value;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: healthTint(context, color),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 7,
            height: 7,
            decoration: BoxDecoration(color: color, shape: BoxShape.circle),
          ),
          const SizedBox(width: 5),
          Text(
            value == null ? label : '$label $value',
            style: TextStyle(
              fontSize: 10.5,
              fontWeight: FontWeight.w600,
              color: healthSub(context),
              height: 1.2,
            ),
          ),
        ],
      ),
    );
  }
}

/// 小型分段切换（图表内「力量 / 有氧」）。
class HealthMiniToggle extends StatelessWidget {
  const HealthMiniToggle({
    super.key,
    required this.labels,
    required this.index,
    required this.onChanged,
  });

  final List<String> labels;
  final int index;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.all(2),
      decoration: BoxDecoration(
        color: glassFill(context),
        borderRadius: BorderRadius.circular(9),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: List<Widget>.generate(labels.length, (i) {
          final selected = i == index;
          return GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () => onChanged(i),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 160),
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(
                color: selected ? kHealthAccent : Colors.transparent,
                borderRadius: BorderRadius.circular(7),
              ),
              child: Text(
                labels[i],
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                  color: selected ? Colors.white : healthSub(context),
                ),
              ),
            ),
          );
        }),
      ),
    );
  }
}

/// 数字统计小项（用于趋势卡片顶部的「最新 / 均值 / 变化」）。
class HealthStat extends StatelessWidget {
  const HealthStat({
    super.key,
    required this.label,
    required this.value,
    this.valueColor,
  });

  final String label;
  final String value;
  final Color? valueColor;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: TextStyle(fontSize: 10.5, color: healthSub(context))),
        const SizedBox(height: 2),
        Text(
          value,
          style: TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w700,
            color: valueColor ?? healthInk(context),
          ),
        ),
      ],
    );
  }
}

/// 删除按钮（历史记录行尾）。
class HealthDeleteButton extends StatelessWidget {
  const HealthDeleteButton({super.key, required this.onPressed});

  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return IconButton(
      visualDensity: VisualDensity.compact,
      padding: EdgeInsets.zero,
      constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
      icon: Icon(
        Icons.delete_outline_rounded,
        size: 19,
        color: healthSub(context).withOpacity(0.85),
      ),
      onPressed: onPressed,
    );
  }
}

/// 统一删除确认弹窗。
Future<bool> confirmHealthDelete(
    BuildContext context, String date, String kind) async {
  final ok = await showDialog<bool>(
    context: context,
    builder: (ctx) => GlassAlertDialog(
      title: const Text('删除记录'),
      content: Text('确定删除 ${Tools.fmtMD(date)} 的$kind记录吗？'),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(ctx, false),
          child: const Text('取消'),
        ),
        TextButton(
          onPressed: () => Navigator.pop(ctx, true),
          child: const Text('删除'),
        ),
      ],
    ),
  );
  return ok == true;
}

/// 历史列表行之间的细分隔线。
class HealthRowDivider extends StatelessWidget {
  const HealthRowDivider({super.key});

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 1,
      margin: const EdgeInsets.only(left: 52),
      color: healthSub(context).withOpacity(0.10),
    );
  }
}

/// 锻炼记录用的数值输入块：色点 + 名称 + 单位 + 大号数字输入。
class HealthMetricField extends StatelessWidget {
  const HealthMetricField({
    super.key,
    required this.controller,
    required this.label,
    required this.color,
    this.unit = '次',
    this.decimal = false,
  });

  final TextEditingController controller;
  final String label;
  final Color color;
  final String unit;
  final bool decimal;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 9, 10, 7),
      decoration: BoxDecoration(
        color: glassFill(context),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 7,
                height: 7,
                decoration: BoxDecoration(color: color, shape: BoxShape.circle),
              ),
              const SizedBox(width: 5),
              Expanded(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w600,
                    color: healthSub(context),
                    height: 1.2,
                  ),
                ),
              ),
              Text(
                unit,
                style: TextStyle(fontSize: 10, color: healthSub(context)),
              ),
            ],
          ),
          TextField(
            controller: controller,
            keyboardType: TextInputType.numberWithOptions(decimal: decimal),
            cursorColor: kHealthAccent,
            style: TextStyle(
              fontSize: 19,
              fontWeight: FontWeight.w700,
              height: 1.3,
              color: healthInk(context),
            ),
            decoration: InputDecoration(
              isDense: true,
              hintText: '0',
              hintStyle: TextStyle(
                fontSize: 19,
                fontWeight: FontWeight.w700,
                color: healthSub(context).withOpacity(0.55),
              ),
              border: InputBorder.none,
              enabledBorder: InputBorder.none,
              focusedBorder: InputBorder.none,
              contentPadding: EdgeInsets.zero,
            ),
          ),
        ],
      ),
    );
  }
}