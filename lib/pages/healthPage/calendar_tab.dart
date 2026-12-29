import 'package:cabbbage/components/my_quote_footer.dart';
import 'package:cabbbage/components/my_section_card.dart';
import 'package:cabbbage/controllers/health_controller.dart';
import 'package:cabbbage/pages/healthPage/health_style.dart';
import 'package:cabbbage/theme/app_colors.dart';
import 'package:cabbbage/theme/glass.dart';
import 'package:cabbbage/tools/tools.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';

/// 健康记录 · 日历视图
///
/// 月历格子只显示日期数字；某一天有哪项健康数据，就在日期下方显示对应的小图标
/// （体重 / 早餐·午餐·晚餐 / 步数 / 俯卧撑·仰卧起坐·深蹲·哑铃弯举·跑步·骑行），
/// 没有数据的项目不显示图标。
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

  /// 某一天全部有数据项目的图标（在 Obx 同步构建时算好，避免 GridView 延迟
  /// 构建时读 Rx 触发 GetX improper use）。
  List<_CalendarMark> _marksFor(String key) {
    final marks = <_CalendarMark>[];
    if (c.weightOf(key) != null) marks.add(_markWeight);
    if (c.dietOf(key) != null) {
      marks.add(_markBreakfast);
      marks.add(_markLunch);
      marks.add(_markDinner);
    }
    final e = c.exerciseOf(key);
    if (e != null) {
      if (e.steps > 0) marks.add(_markSteps);
      if (e.pushups > 0) marks.add(_markPushups);
      if (e.situps > 0) marks.add(_markSitups);
      if (e.squats > 0) marks.add(_markSquats);
      if (e.curl > 0) marks.add(_markCurl);
      if (e.run > 0) marks.add(_markRun);
      if (e.ride > 0) marks.add(_markRide);
    }
    return marks;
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

            final cells = List<List<_CalendarMark>>.generate(totalCells, (index) {
              final day = index - leading + 1;
              if (day < 1 || day > daysInMonth) return const [];
              final key = Tools.fmtYMD(DateTime(month.year, month.month, day));
              return _marksFor(key);
            });

            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const HealthCardHeader(
                  icon: Icons.calendar_month_rounded,
                  title: '健康日历',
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
                MediaQuery(
                  data: MediaQuery.of(context)
                      .copyWith(textScaler: TextScaler.noScaling),
                  child: LayoutBuilder(
                    builder: (context, constraints) {
                      const gap = 4.0;
                      const iconSize = 11.0;
                      const iconGap = 2.0;
                      final cellWidth = (constraints.maxWidth - gap * 6) / 7;
                      final innerWidth =
                          (cellWidth - 4).clamp(1.0, double.infinity);
                      final perRow = ((innerWidth + iconGap) /
                              (iconSize + iconGap))
                          .floor()
                          .clamp(1, 11);
                      final weekCount = (totalCells / 7).ceil();
                      return Column(
                        children: [
                          for (var w = 0; w < weekCount; w++) ...[
                            if (w > 0) const SizedBox(height: gap),
                            _buildWeekRow(
                              context,
                              w,
                              cells,
                              leading,
                              month,
                              daysInMonth,
                              todayKey,
                              todayDate,
                              perRow,
                            ),
                          ],
                        ],
                      );
                    },
                  ),
                ),
                const SizedBox(height: 12),
                const Wrap(
                  spacing: 10,
                  runSpacing: 6,
                  children: [
                    _MarkLegend(mark: _markWeight, label: '体重'),
                    _MarkLegend(mark: _markBreakfast, label: '早餐'),
                    _MarkLegend(mark: _markLunch, label: '午餐'),
                    _MarkLegend(mark: _markDinner, label: '晚餐'),
                    _MarkLegend(mark: _markSteps, label: '步数'),
                    _MarkLegend(mark: _markPushups, label: '俯卧撑'),
                    _MarkLegend(mark: _markSitups, label: '仰卧起坐'),
                    _MarkLegend(mark: _markSquats, label: '深蹲'),
                    _MarkLegend(mark: _markCurl, label: '哑铃弯举'),
                    _MarkLegend(mark: _markRun, label: '跑步'),
                    _MarkLegend(mark: _markRide, label: '骑行'),
                  ],
                ),
              ],
            );
          }),
        ),
        const MyQuoteFooter(),
      ],
    );
  }

  /// 一行 7 天。这一周里图标最多的一天决定整行高度：没有图标或图标少的周
  /// 会明显变矮，不再按「每天都有 11 个图标」预留一大块空白。
  Widget _buildWeekRow(
    BuildContext context,
    int weekIndex,
    List<List<_CalendarMark>> cells,
    int leading,
    DateTime month,
    int daysInMonth,
    String todayKey,
    DateTime todayDate,
    int perRow,
  ) {
    const gap = 4.0;
    const iconSize = 11.0;
    const iconGap = 2.0;
    final start = weekIndex * 7;
    var maxMarks = 0;
    for (var i = 0; i < 7; i++) {
      final idx = start + i;
      if (idx >= cells.length) break;
      final n = cells[idx].length;
      if (n > maxMarks) maxMarks = n;
    }
    final rows = maxMarks == 0 ? 0 : (maxMarks / perRow).ceil();
    final double height = 5.0 +
        11.0 +
        (rows == 0 ? 0.0 : 2.0 + rows * iconSize + (rows - 1) * iconGap) +
        5.0;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (var i = 0; i < 7; i++) ...[
          if (i > 0) const SizedBox(width: gap),
          Expanded(
            child: _buildWeekCell(
              context,
              start + i,
              cells,
              leading,
              month,
              daysInMonth,
              todayKey,
              todayDate,
              height,
            ),
          ),
        ],
      ],
    );
  }

  Widget _buildWeekCell(
    BuildContext context,
    int idx,
    List<List<_CalendarMark>> cells,
    int leading,
    DateTime month,
    int daysInMonth,
    String todayKey,
    DateTime todayDate,
    double height,
  ) {
    if (idx >= cells.length) return SizedBox(height: height);
    final day = idx - leading + 1;
    if (day < 1 || day > daysInMonth) return SizedBox(height: height);
    final date = DateTime(month.year, month.month, day);
    return _buildDayCell(
        context, day, date, cells[idx], todayKey, todayDate, height);
  }

  Widget _buildDayCell(
    BuildContext context,
    int day,
    DateTime date,
    List<_CalendarMark> marks,
    String todayKey,
    DateTime todayDate,
    double height,
  ) {
    final isToday = Tools.fmtYMD(date) == todayKey;
    final inFuture = date.isAfter(todayDate);
    final dateColor = isToday
        ? kHealthAccent.ink(context)
        : (inFuture
            ? healthSub(context).withValues(alpha: 0.45)
            : (marks.isNotEmpty
                ? healthInk(context)
                : healthSub(context)));
    return Container(
      height: height,
      decoration: BoxDecoration(
        color: isToday
            ? kHealthAccent.tint(context, lightAlpha: 0.18, darkAlpha: 0.26)
            : glassFill(context),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Column(
        children: [
          const SizedBox(height: 5),
          Text(
            '$day',
            style: TextStyle(
              fontSize: 10,
              height: 1.0,
              fontWeight: isToday ? FontWeight.w800 : FontWeight.w500,
              color: dateColor,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
          if (marks.isNotEmpty) ...[
            const SizedBox(height: 2),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 2),
              child: Wrap(
                alignment: WrapAlignment.center,
                spacing: 2,
                runSpacing: 2,
                children: [
                  for (final mark in marks)
                    Icon(
                      mark.icon,
                      size: 11,
                      color: mark.accent.ink(context),
                    ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// 日历小图标定义（图标 + 所属调色板色系）。
class _CalendarMark {
  const _CalendarMark(this.icon, this.accent);

  final IconData icon;
  final AppAccent accent;
}

const _markWeight = _CalendarMark(Icons.monitor_weight_outlined, kWeightColor);
const _markBreakfast =
    _CalendarMark(Icons.free_breakfast_rounded, kDietBreakfast);
const _markLunch = _CalendarMark(Icons.lunch_dining_rounded, kDietLunch);
const _markDinner = _CalendarMark(Icons.dinner_dining_rounded, kDietDinner);
const _markSteps = _CalendarMark(Icons.directions_walk_rounded, kStepColor);
const _markPushups =
    _CalendarMark(Icons.sports_gymnastics_rounded, kExercisePush);
const _markSitups =
    _CalendarMark(Icons.airline_seat_recline_normal_rounded, kExerciseSit);
const _markSquats =
    _CalendarMark(Icons.accessibility_new_rounded, kExerciseSquat);
const _markCurl = _CalendarMark(Icons.fitness_center_rounded, kExerciseCurl);
const _markRun = _CalendarMark(Icons.directions_run_rounded, kExerciseRun);
const _markRide = _CalendarMark(Icons.directions_bike_rounded, kExerciseRide);

class _MarkLegend extends StatelessWidget {
  const _MarkLegend({required this.mark, required this.label});

  final _CalendarMark mark;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(mark.icon, size: 12, color: mark.accent.ink(context)),
        const SizedBox(width: 3),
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
