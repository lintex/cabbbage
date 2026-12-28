import 'dart:math' as math;

import 'package:cabbbage/components/my_quote_footer.dart';
import 'package:cabbbage/components/my_section_card.dart';
import 'package:cabbbage/controllers/health_controller.dart';
import 'package:cabbbage/models/health_models.dart';
import 'package:cabbbage/pages/healthPage/health_style.dart';
import 'package:cabbbage/theme/app_colors.dart';
import 'package:cabbbage/theme/glass.dart';
import 'package:cabbbage/tools/tools.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';

/// 健康记录 · 日历视图
///
/// 以月历格子展示每天的健康记录情况，每格用类似苹果健身三环的圆环表示：
/// 外环 = 体重，中环 = 步数/锻炼，内环 = 饮食。
/// 格子里只显示日期数字，不直接显示任何健康数值。
class HealthCalendarTab extends StatefulWidget {
  const HealthCalendarTab({super.key});

  @override
  State<HealthCalendarTab> createState() => _HealthCalendarTabState();
}

class _HealthCalendarTabState extends State<HealthCalendarTab> {
  final HealthController c = Get.find<HealthController>();
  late DateTime _month;

  static const List<String> _weekdays = ['一', '二', '三', '四', '五', '六', '日'];

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    _month = DateTime(now.year, now.month, 1);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) c.syncTodaySteps();
    });
  }

  void _shiftMonth(int delta) {
    setState(() {
      _month = DateTime(_month.year, _month.month + delta, 1);
    });
  }

  bool _isCurrentMonth() {
    final now = DateTime.now();
    return now.year == _month.year && now.month == _month.month;
  }

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.only(bottom: 40),
      children: [
        MySectionCard(
          child: Obx(() {
            final now = DateTime.now();
            final todayKey = Tools.dateStr(0);
            final todayDate = DateTime(now.year, now.month, now.day);
            final month = _month;
            final firstWeekday = DateTime(month.year, month.month, 1).weekday;
            final leading = firstWeekday - 1; // 周一为第一列
            final daysInMonth = DateTime(month.year, month.month + 1, 0).day;
            final totalCells = ((leading + daysInMonth + 6) ~/ 7) * 7;

            // GridView.builder 的 itemBuilder 会延迟到布局阶段才执行，
            // 那时已脱离 Obx 的依赖追踪，在里面读 Rx 数据会被判定为
            // improper use，因此在这里把每天的三环进度一次性同步算好。
            final cells = List<_DayRingData?>.generate(totalCells, (index) {
              final day = index - leading + 1;
              if (day < 1 || day > daysInMonth) return null;
              final key = Tools.fmtYMD(DateTime(month.year, month.month, day));
              return _DayRingData(
                weightProgress: c.weightOf(key) != null ? 1.0 : 0.0,
                exerciseProgress: _exerciseProgress(c.exerciseOf(key)),
                dietProgress: _dietProgress(c.dietOf(key)),
              );
            });

            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const HealthCardHeader(
                  icon: Icons.calendar_month_rounded,
                  title: '健康日历',
                  trailing: HealthPill(
                    text: '三环视图',
                    icon: Icons.donut_large_rounded,
                  ),
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    IconButton(
                      onPressed: () => _shiftMonth(-1),
                      tooltip: '上个月',
                      visualDensity: VisualDensity.compact,
                      icon: Icon(
                        Icons.chevron_left_rounded,
                        color: healthInk(context),
                      ),
                    ),
                    Expanded(
                      child: Center(
                        child: GestureDetector(
                          behavior: HitTestBehavior.opaque,
                          onTap: _isCurrentMonth()
                              ? null
                              : () => setState(() {
                                    _month =
                                        DateTime(now.year, now.month, 1);
                                  }),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                '${month.year}年${month.month}月',
                                style: TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.w700,
                                  color: healthInk(context),
                                  fontFeatures: const [
                                    FontFeature.tabularFigures()
                                  ],
                                ),
                              ),
                              if (!_isCurrentMonth())
                                Text(
                                  '轻点回到本月',
                                  style: TextStyle(
                                    fontSize: 9.5,
                                    color: healthSub(context),
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ),
                    ),
                    IconButton(
                      onPressed: () => _shiftMonth(1),
                      tooltip: '下个月',
                      visualDensity: VisualDensity.compact,
                      icon: Icon(
                        Icons.chevron_right_rounded,
                        color: healthInk(context),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Row(
                  children: [
                    for (final w in _weekdays)
                      Expanded(
                        child: Center(
                          child: Text(
                            w,
                            style: TextStyle(
                              fontSize: 10.5,
                              fontWeight: FontWeight.w600,
                              color: healthSub(context),
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 6),
                GridView.builder(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  padding: EdgeInsets.zero,
                  itemCount: totalCells,
                  gridDelegate:
                      const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 7,
                    childAspectRatio: 0.78,
                    mainAxisSpacing: 4,
                    crossAxisSpacing: 4,
                  ),
                  itemBuilder: (context, index) {
                    final data = cells[index];
                    if (data == null) return const SizedBox.shrink();
                    final day = index - leading + 1;
                    final date = DateTime(month.year, month.month, day);
                    return _buildDayCell(
                        context, day, date, data, todayKey, todayDate);
                  },
                ),
                const SizedBox(height: 12),
                const Wrap(
                  spacing: 12,
                  runSpacing: 6,
                  children: [
                    _RingLegend(accent: kWeightColor, label: '体重'),
                    _RingLegend(accent: kStepColor, label: '步数 / 锻炼'),
                    _RingLegend(accent: kDietLunch, label: '饮食'),
                  ],
                ),
                const SizedBox(height: 6),
                Text(
                  '圆环的圈数只表示当天是否有记录及完成度，不显示具体数字。'
                  '中环优先按步数计算，跑步、骑行或力量训练较多时也会点亮。',
                  style: TextStyle(
                    fontSize: 10,
                    height: 1.4,
                    color: healthSub(context),
                  ),
                ),
              ],
            );
          }),
        ),
        const MyQuoteFooter(),
      ],
    );
  }

  Widget _buildDayCell(BuildContext context, int day, DateTime date,
      _DayRingData data, String todayKey, DateTime todayDate) {
    final isToday = Tools.fmtYMD(date) == todayKey;
    final hasData = data.hasData;
    final inFuture = date.isAfter(todayDate);

    return Container(
      decoration: BoxDecoration(
        color: isToday
            ? kHealthAccent.tint(context)
            : (hasData ? glassFill(context) : Colors.transparent),
        borderRadius: BorderRadius.circular(11),
        border: isToday
            ? Border.all(
                color: kHealthAccent.base.withValues(alpha: 0.55),
                width: 1,
              )
            : (hasData
                ? Border.all(color: glassStroke(context), width: 0.8)
                : null),
      ),
      child: Stack(
        children: [
          Positioned(
            left: 5,
            top: 3,
            child: Text(
              '$day',
              style: TextStyle(
                fontSize: 10,
                height: 1.0,
                fontWeight: isToday ? FontWeight.w800 : FontWeight.w500,
                color: isToday
                    ? kHealthAccent.ink(context)
                    : (inFuture
                        ? healthSub(context).withValues(alpha: 0.45)
                        : healthSub(context)),
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ),
          if (hasData)
            Align(
              alignment: const Alignment(0, 0.32),
              child: SizedBox(
                width: 34,
                height: 34,
                child: CustomPaint(
                  painter: _HealthRingsPainter(
                    weightProgress: data.weightProgress,
                    exerciseProgress: data.exerciseProgress,
                    dietProgress: data.dietProgress,
                    weightColor: kWeightColor.ink(context),
                    stepColor: kStepColor.ink(context),
                    dietColor: kDietLunch.ink(context),
                    trackColor: healthSub(context).withValues(alpha: 0.16),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  static double _exerciseProgress(ExerciseRecord? e) {
    if (e == null || e.isEmpty) return 0;
    // 步数达到 8000 步视为满环；手动锻炼按跑步/骑行 5km 或力量 100 次折算
    final stepPart = (e.steps / 8000.0).clamp(0.0, 1.0);
    final cardio = e.run + e.ride;
    final strength =
        (e.pushups + e.situps + e.squats + e.curl).toDouble();
    final manual = (cardio / 5.0 + strength / 100.0).clamp(0.0, 1.0);
    return math.max(stepPart, manual);
  }

  static double _dietProgress(DietRecord? d) {
    if (d == null) return 0;
    final avg = (d.breakfast + d.lunch + d.dinner) / 3.0;
    return (avg / 10.0).clamp(0.0, 1.0);
  }
}

/// 某一天的三个圆环进度（在 Obx 同步构建时预先算好）。
class _DayRingData {
  const _DayRingData({
    required this.weightProgress,
    required this.exerciseProgress,
    required this.dietProgress,
  });

  final double weightProgress;
  final double exerciseProgress;
  final double dietProgress;

  bool get hasData =>
      weightProgress > 0 || exerciseProgress > 0 || dietProgress > 0;
}

class _RingLegend extends StatelessWidget {
  const _RingLegend({required this.accent, required this.label});

  final AppAccent accent;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 8,
          height: 8,
          decoration: BoxDecoration(
              color: accent.ink(context), shape: BoxShape.circle),
        ),
        const SizedBox(width: 4),
        Text(
          label,
          style: TextStyle(
            fontSize: 10.5,
            fontWeight: FontWeight.w600,
            color: healthSub(context),
          ),
        ),
      ],
    );
  }
}

/// 苹果健身三环样式：从外到内分别为体重 / 步数与锻炼 / 饮食。
class _HealthRingsPainter extends CustomPainter {
  _HealthRingsPainter({
    required this.weightProgress,
    required this.exerciseProgress,
    required this.dietProgress,
    required this.weightColor,
    required this.stepColor,
    required this.dietColor,
    required this.trackColor,
  });

  final double weightProgress;
  final double exerciseProgress;
  final double dietProgress;
  final Color weightColor;
  final Color stepColor;
  final Color dietColor;
  final Color trackColor;

  @override
  void paint(Canvas canvas, Size size) {
    const stroke = 2.6;
    final center = Offset(size.width / 2, size.height / 2);
    final maxRadius = math.min(size.width, size.height) / 2;
    const gap = 1.8;

    final rings = <({double radius, Color color, double progress})>[
      (
        radius: maxRadius - stroke / 2,
        color: weightColor,
        progress: weightProgress
      ),
      (
        radius: maxRadius - stroke - gap - stroke / 2,
        color: stepColor,
        progress: exerciseProgress
      ),
      (
        radius: maxRadius - 2 * (stroke + gap) - stroke / 2,
        color: dietColor,
        progress: dietProgress
      ),
    ];

    for (final ring in rings) {
      final trackPaint = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = stroke
        ..color = trackColor;
      canvas.drawCircle(center, ring.radius, trackPaint);

      if (ring.progress <= 0) continue;
      final arcPaint = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = stroke
        ..strokeCap = StrokeCap.round
        ..color = ring.color;
      final sweep = 2 * math.pi * ring.progress.clamp(0.0, 1.0);
      if (ring.progress >= 0.999) {
        canvas.drawCircle(center, ring.radius, arcPaint);
      } else {
        canvas.drawArc(
          Rect.fromCircle(center: center, radius: ring.radius),
          -math.pi / 2,
          sweep,
          false,
          arcPaint,
        );
      }
    }
  }

  @override
  bool shouldRepaint(covariant _HealthRingsPainter oldDelegate) {
    return oldDelegate.weightProgress != weightProgress ||
        oldDelegate.exerciseProgress != exerciseProgress ||
        oldDelegate.dietProgress != dietProgress ||
        oldDelegate.weightColor != weightColor ||
        oldDelegate.stepColor != stepColor ||
        oldDelegate.dietColor != dietColor ||
        oldDelegate.trackColor != trackColor;
  }
}