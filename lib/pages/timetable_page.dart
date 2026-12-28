import 'dart:async';

import 'package:cabbbage/components/my_app_bar.dart';
import 'package:cabbbage/components/my_input_field.dart';
import 'package:cabbbage/components/my_quote_footer.dart';
import 'package:cabbbage/controllers/timetable_controller.dart';
import 'package:cabbbage/models/timetable_models.dart';
import 'package:cabbbage/pages/timetablePage/period_time_sheet.dart';
import 'package:cabbbage/pages/timetablePage/timetable_settings_sheet.dart';
import 'package:cabbbage/pages/timetablePage/timetable_style.dart';
import 'package:cabbbage/theme/app_colors.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:cabbbage/theme/glass.dart';

/// 可编辑课程表：支持每天课节数 / 显示星期设置、第 4-5 节间午休行、
/// 今天整列淡绿高亮、当前节次整行淡橙高亮，以及按 10 分钟课间自动顺延。
class TimetablePage extends StatefulWidget {
  const TimetablePage({super.key});

  @override
  State<TimetablePage> createState() => _TimetablePageState();
}

class _TimetablePageState extends State<TimetablePage> {
  static const double _timeColWidth = 62;
  static const double _rowMinHeight = 62;

  final TimetableController c = Get.find<TimetableController>();
  Timer? _clockTimer;
  DateTime _now = DateTime.now();

  @override
  void initState() {
    super.initState();
    _clockTimer = Timer.periodic(const Duration(seconds: 30), (_) {
      if (!mounted) return;
      final next = DateTime.now();
      if (next.minute != _now.minute) {
        setState(() => _now = next);
      }
    });
  }

  @override
  void dispose() {
    _clockTimer?.cancel();
    super.dispose();
  }

  int? _currentPeriodIndex(List<TimetablePeriod> periods) {
    final nowMinutes = _now.hour * 60 + _now.minute;
    for (var i = 0; i < periods.length; i++) {
      final range = TimetableController.parseRangeMinutes(periods[i].time);
      if (range != null &&
          range[1] > range[0] &&
          nowMinutes >= range[0] &&
          nowMinutes < range[1]) {
        return i;
      }
    }
    return null;
  }

  Future<void> _openSettings() async {
    await showTimetableSettingsSheet(context, c);
  }

  Future<void> _openPeriodTime(int periodIndex) async {
    await showPeriodTimeSheet(context, c, periodIndex);
  }

  Future<void> _showCellDialog(int p, int weekday) async {
    final existing = c.cellAt(p, weekday);
    final clsCtl = TextEditingController(text: existing?.cls ?? '');
    final teacherCtl = TextEditingController(text: existing?.teacher ?? '');
    final locCtl = TextEditingController(text: existing?.loc ?? '');
    final periodLabel = p < c.periods.length ? c.periods[p].label : '';
    final dayLabel = c.dayName(weekday);

    await showDialog<void>(
      context: context,
      builder: (ctx) => GlassAlertDialog(
        title: Text('编辑课程 · $dayLabel 第 $periodLabel 节'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              MyInputField(
                controller: clsCtl,
                label: '班级 / 课程',
                hint: '如：9班',
                autofocus: true,
              ),
              const SizedBox(height: 10),
              MyInputField(
                controller: teacherCtl,
                label: '老师',
                hint: '如：王老师',
              ),
              const SizedBox(height: 10),
              MyInputField(
                controller: locCtl,
                label: '地点',
                hint: '如：三楼',
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('取消'),
          ),
          TextButton(
            style: TextButton.styleFrom(foregroundColor: appDanger(ctx)),
            onPressed: () {
              c.clearCell(p, weekday);
              Navigator.pop(ctx);
            },
            child: const Text('清空'),
          ),
          TextButton(
            onPressed: () {
              c.setCell(
                p,
                weekday,
                TimetableCell(
                  cls: clsCtl.text.trim(),
                  teacher: teacherCtl.text.trim(),
                  loc: locCtl.text.trim(),
                ),
              );
              Navigator.pop(ctx);
            },
            child: const Text('保存'),
          ),
        ],
      ),
    );
    clsCtl.dispose();
    teacherCtl.dispose();
    locCtl.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: const MyAppBar(title: '课程表'),
      body: Column(
        children: [
          _buildSummaryBar(),
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(12, 0, 12, 28),
              child: Obx(() {
                final days = c.visibleDays.toList();
                final periods = c.periods.toList();
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _buildGrid(days, periods),
                    // 随机语录：页面滚动的最后一项（原表格下方说明文字已移除）
                    const MyQuoteFooter(
                      padding: EdgeInsets.fromLTRB(22, 14, 22, 4),
                    ),
                  ],
                );
              }),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSummaryBar() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 4, 12, 10),
      child: Obx(() {
        final count = c.periods.length;
        final dayLabel = c.visibleDaysLabel;
        return Material(
          color: ttCard(context),
          borderRadius: BorderRadius.circular(14),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: _openSettings,
            child: Container(
              padding: const EdgeInsets.fromLTRB(10, 8, 10, 8),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: ttLine(context), width: 0.8),
              ),
              child: Row(
                children: [
                  Container(
                    width: 28,
                    height: 28,
                    decoration: BoxDecoration(
                      color: ttAccentSoft(context),
                      borderRadius: BorderRadius.circular(9),
                    ),
                    child: Icon(
                      Icons.tune_rounded,
                      size: 16,
                      color: ttAccent(context),
                    ),
                  ),
                  const SizedBox(width: 9),
                  Expanded(
                    child: Text(
                      '每天 $count 节 · $dayLabel',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: ttInk(context),
                      ),
                    ),
                  ),
                  const SizedBox(width: 6),
                  Text(
                    '设置',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: ttAccent(context),
                    ),
                  ),
                  Icon(
                    Icons.chevron_right_rounded,
                    size: 17,
                    color: ttAccent(context),
                  ),
                ],
              ),
            ),
          ),
        );
      }),
    );
  }

  Widget _buildGrid(List<int> days, List<TimetablePeriod> periods) {
    final line = ttGridLine(context);
    final today = _now.weekday - 1;
    final current = _currentPeriodIndex(periods);
    final compact = days.length >= 6;
    return Container(
      decoration: BoxDecoration(
        color: ttCard(context),
        borderRadius: BorderRadius.circular(16),
      ),
      clipBehavior: Clip.antiAlias,
      child: DecoratedBox(
        position: DecorationPosition.foreground,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: line, width: 0.8),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _buildHeaderRow(days, today, line, compact),
            for (var p = 0; p < periods.length; p++) ...[
              _buildPeriodRow(
                p,
                periods[p],
                periods.length,
                days,
                today,
                current,
                line,
                compact,
              ),
              if (p == TimetableController.morningPeriodCount - 1 &&
                  periods.length > TimetableController.morningPeriodCount)
                _buildLunchRow(line),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildHeaderRow(
    List<int> days,
    int today,
    Color line,
    bool compact,
  ) {
    final dayFontSize = compact ? 12.0 : 13.5;
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            width: _timeColWidth,
            padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 2),
            decoration: BoxDecoration(
              color: ttCellBg(context, header: true, timeCol: true),
              border: Border(
                right: BorderSide(color: line, width: 0.7),
                bottom: BorderSide(color: line, width: 0.7),
              ),
            ),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  '节次',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    color: ttInk(context),
                    height: 1.2,
                  ),
                ),
                const SizedBox(height: 1),
                Text(
                  '时间',
                  style: TextStyle(
                    fontSize: 9.5,
                    color: ttSub(context),
                    height: 1.2,
                  ),
                ),
              ],
            ),
          ),
          for (var i = 0; i < days.length; i++)
            Expanded(
              child: Container(
                padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 2),
                decoration: BoxDecoration(
                  color: ttCellBg(
                    context,
                    header: true,
                    today: days[i] == today,
                  ),
                  border: Border(
                    right: i == days.length - 1
                        ? BorderSide.none
                        : BorderSide(color: line, width: 0.7),
                    bottom: BorderSide(color: line, width: 0.7),
                  ),
                ),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      c.dayName(days[i]),
                      maxLines: 1,
                      overflow: TextOverflow.clip,
                      style: TextStyle(
                        fontSize: dayFontSize,
                        fontWeight: days[i] == today
                            ? FontWeight.w700
                            : FontWeight.w500,
                        color: days[i] == today
                            ? ttAccent(context)
                            : ttInk(context),
                        height: 1.2,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Container(
                      width: 4,
                      height: 4,
                      decoration: BoxDecoration(
                        color: days[i] == today
                            ? ttAccent(context)
                            : Colors.transparent,
                        shape: BoxShape.circle,
                      ),
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildPeriodRow(
    int p,
    TimetablePeriod period,
    int periodCount,
    List<int> days,
    int today,
    int? current,
    Color line,
    bool compact,
  ) {
    final isNow = p == current;
    final isLastRow = p == periodCount - 1;
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _buildTimeCell(p, period, isNow, line, isLastRow),
          for (var i = 0; i < days.length; i++)
            Expanded(
              child: _buildDayCell(
                p,
                days[i],
                isNow: isNow,
                isToday: days[i] == today,
                isLastCol: i == days.length - 1,
                isLastRow: isLastRow,
                compact: compact,
                line: line,
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildTimeCell(
    int p,
    TimetablePeriod period,
    bool isNow,
    Color line,
    bool isLastRow,
  ) {
    final timeText = period.time.isEmpty ? '点击设时间' : period.time;
    final amber = ttAmberFg(context);
    return Container(
      width: _timeColWidth,
      decoration: BoxDecoration(
        color: ttCellBg(context, now: isNow, timeCol: true),
        border: Border(
          right: BorderSide(color: line, width: 0.7),
          bottom:
              isLastRow ? BorderSide.none : BorderSide(color: line, width: 0.7),
        ),
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: () => _openPeriodTime(p),
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: _rowMinHeight),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 3, vertical: 6),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      if (isNow) ...[
                        Container(
                          width: 5,
                          height: 5,
                          decoration: BoxDecoration(
                            color: amber,
                            shape: BoxShape.circle,
                          ),
                        ),
                        const SizedBox(width: 3),
                      ],
                      Text(
                        period.label,
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                          color: isNow ? amber : ttInk(context),
                          height: 1.15,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 3),
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      timeText,
                      maxLines: 1,
                      style: TextStyle(
                        fontSize: 9,
                        fontWeight: isNow ? FontWeight.w600 : FontWeight.w400,
                        color: isNow ? amber : ttSub(context),
                        height: 1.1,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildDayCell(
    int p,
    int weekday, {
    required bool isNow,
    required bool isToday,
    required bool isLastCol,
    required bool isLastRow,
    required bool compact,
    required Color line,
  }) {
    final cell = c.cellAt(p, weekday);
    final cls = cell?.cls.trim() ?? '';
    final teacher = cell?.teacher.trim() ?? '';
    final loc = cell?.loc.trim() ?? '';
    final subFontSize = compact ? 8.5 : 9.0;
    return Container(
      decoration: BoxDecoration(
        color: ttCellBg(context, today: isToday, now: isNow),
        border: Border(
          right:
              isLastCol ? BorderSide.none : BorderSide(color: line, width: 0.7),
          bottom:
              isLastRow ? BorderSide.none : BorderSide(color: line, width: 0.7),
        ),
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: () => _showCellDialog(p, weekday),
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: _rowMinHeight),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 5),
              child: Center(
                child: cell == null
                    ? const SizedBox.shrink()
                    : Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          if (cls.isNotEmpty)
                            Text(
                              cls,
                              textAlign: TextAlign.center,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: compact ? 10.5 : 11.5,
                                fontWeight: FontWeight.w700,
                                color: ttInk(context),
                                height: 1.2,
                              ),
                            ),
                          if (teacher.isNotEmpty) ...[
                            if (cls.isNotEmpty) const SizedBox(height: 2),
                            Text(
                              teacher,
                              textAlign: TextAlign.center,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: subFontSize,
                                color: ttSub(context),
                                height: 1.2,
                              ),
                            ),
                          ],
                          if (loc.isNotEmpty) ...[
                            if (cls.isNotEmpty || teacher.isNotEmpty)
                              const SizedBox(height: 1),
                            Text(
                              loc,
                              textAlign: TextAlign.center,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: subFontSize,
                                color: ttSub(context),
                                height: 1.2,
                              ),
                            ),
                          ],
                        ],
                      ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildLunchRow(Color line) {
    final amber = ttAmberFg(context);
    return Container(
      constraints: const BoxConstraints(minHeight: 28),
      padding: const EdgeInsets.symmetric(vertical: 4),
      decoration: BoxDecoration(
        color: ttLunchBg(context),
        border: Border(
          bottom: BorderSide(color: line, width: 0.7),
        ),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.bedtime_rounded, size: 12, color: amber),
          const SizedBox(width: 5),
          Text(
            '午休',
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w600,
              letterSpacing: 1.5,
              color: amber,
              height: 1.2,
            ),
          ),
        ],
      ),
    );
  }
}
