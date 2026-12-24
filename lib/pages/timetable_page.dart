import 'package:cabbbage/components/my_app_bar.dart';
import 'package:cabbbage/components/my_quote_footer.dart';
import 'package:cabbbage/components/my_input_field.dart';
import 'package:cabbbage/controllers/timetable_controller.dart';
import 'package:cabbbage/models/timetable_models.dart';
import 'package:cabbbage/tools/tools.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';

/// 可编辑课程表：周一~周五 5 列；点节次可改时间，点格子可编辑班级/老师/地点，当前节次高亮。
class TimetablePage extends StatefulWidget {
  const TimetablePage({super.key});

  @override
  State<TimetablePage> createState() => _TimetablePageState();
}

class _TimetablePageState extends State<TimetablePage> {
  final TimetableController c = Get.find<TimetableController>();

  bool _isCurrentPeriod(String time) {
    final range = TimetableController.parseRangeMinutes(time);
    if (range == null) return false;
    final now = DateTime.now();
    final minutes = now.hour * 60 + now.minute;
    return minutes >= range[0] && minutes <= range[1];
  }

  String _hm(TimeOfDay t) => '${Tools.pad2(t.hour)}:${Tools.pad2(t.minute)}';

  Future<void> _editPeriodTime(int p, TimetablePeriod period) async {
    var start = const TimeOfDay(hour: 8, minute: 0);
    var end = const TimeOfDay(hour: 8, minute: 45);
    final range = TimetableController.parseRangeMinutes(period.time);
    if (range != null) {
      start = TimeOfDay(hour: range[0] ~/ 60, minute: range[0] % 60);
      end = TimeOfDay(hour: range[1] ~/ 60, minute: range[1] % 60);
    }
    final pickedStart = await showTimePicker(
      context: context,
      initialTime: start,
      helpText: '选择开始时间',
    );
    if (pickedStart == null || !mounted) return;
    final pickedEnd = await showTimePicker(
      context: context,
      initialTime: end,
      helpText: '选择结束时间',
    );
    if (pickedEnd == null || !mounted) return;
    c.updatePeriodTime(p, '${_hm(pickedStart)}-${_hm(pickedEnd)}');
  }

  Future<void> _showCellDialog(int p, int d) async {
    final existing = c.cellAt(p, d);
    final clsCtl = TextEditingController(text: existing?.cls ?? '');
    final teacherCtl = TextEditingController(text: existing?.teacher ?? '');
    final locCtl = TextEditingController(text: existing?.loc ?? '');
    final periodLabel = p < c.periods.length ? c.periods[p].label : '';
    final dayLabel = d < c.days.length ? c.days[d] : '';

    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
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
            onPressed: () {
              c.clearCell(p, d);
              Navigator.pop(ctx);
            },
            child: const Text('清空'),
          ),
          TextButton(
            onPressed: () {
              c.setCell(
                p,
                d,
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
    final scheme = Theme.of(context).colorScheme;
    final accent = Theme.of(context).focusColor;
    return Scaffold(
      appBar: const MyAppBar(title: '课程表'),
      body: Obx(() {
        final days = c.days;
        final periods = c.periods;
        final todayIndex = DateTime.now().weekday - 1; // 周一=0 ... 周五=4
        final columnWidths = <int, TableColumnWidth>{
          0: const FixedColumnWidth(64),
        };
        for (var i = 0; i < days.length; i++) {
          columnWidths[i + 1] = const FlexColumnWidth(1);
        }

        return SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(8, 6, 8, 30),
          child: Column(
            children: [
              Table(
                columnWidths: columnWidths,
                defaultVerticalAlignment: TableCellVerticalAlignment.middle,
                border: TableBorder.all(
                  color: scheme.outline,
                  width: 0.7,
                  borderRadius: BorderRadius.circular(8),
                ),
                children: [
                  TableRow(
                    children: [
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 8),
                        child: Text(
                          '节次 / 时间',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 10,
                            color: scheme.tertiary,
                          ),
                        ),
                      ),
                      for (var d = 0; d < days.length; d++)
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 8),
                          child: Text(
                            days[d],
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: d == todayIndex
                                  ? FontWeight.bold
                                  : FontWeight.normal,
                              color: d == todayIndex
                                  ? accent
                                  : scheme.inversePrimary,
                            ),
                          ),
                        ),
                    ],
                  ),
                  for (var p = 0; p < periods.length; p++)
                    TableRow(
                      children: [
                        GestureDetector(
                          behavior: HitTestBehavior.opaque,
                          onTap: () => _editPeriodTime(p, periods[p]),
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 2, vertical: 6),
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Text(
                                  periods[p].label,
                                  style: TextStyle(
                                    fontSize: 13,
                                    fontWeight: FontWeight.bold,
                                    color: scheme.inversePrimary,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  periods[p].time.isEmpty
                                      ? '点击设时间'
                                      : periods[p].time,
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                    fontSize: 9,
                                    color: scheme.tertiary,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                        for (var d = 0; d < days.length; d++)
                          _buildCell(p, d, todayIndex),
                      ],
                    ),
                ],
              ),
              const SizedBox(height: 12),
              Text(
                '点击左侧节次可修改上课时间；点击格子编辑班级 / 老师 / 地点；当前上课节次会淡红高亮。',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 11, color: scheme.tertiary),
              ),
              // 随机语录：页面滚动的最后一项
              const MyQuoteFooter(padding: EdgeInsets.fromLTRB(34, 14, 34, 4)),
            ],
          ),
        );
      }),
    );
  }

  Widget _buildCell(int p, int d, int todayIndex) {
    final scheme = Theme.of(context).colorScheme;
    final cell = c.cellAt(p, d);
    final highlight = d == todayIndex &&
        p < c.periods.length &&
        _isCurrentPeriod(c.periods[p].time);
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () => _showCellDialog(p, d),
      child: Container(
        constraints: const BoxConstraints(minHeight: 58),
        padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 4),
        decoration: BoxDecoration(
          color: highlight ? Colors.red.withOpacity(0.12) : null,
        ),
        child: cell == null
            ? const SizedBox.shrink()
            : Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  if (cell.cls.isNotEmpty)
                    Text(
                      cell.cls,
                      textAlign: TextAlign.center,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.bold,
                        color: scheme.inversePrimary,
                      ),
                    ),
                  if (cell.teacher.isNotEmpty)
                    Text(
                      cell.teacher,
                      textAlign: TextAlign.center,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 9,
                        color: scheme.tertiary,
                      ),
                    ),
                  if (cell.loc.isNotEmpty)
                    Text(
                      cell.loc,
                      textAlign: TextAlign.center,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 9,
                        color: scheme.tertiary,
                      ),
                    ),
                ],
              ),
      ),
    );
  }
}
