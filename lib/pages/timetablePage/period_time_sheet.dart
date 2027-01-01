import 'package:cabbbage/controllers/timetable_controller.dart';
import 'package:cabbbage/pages/timetablePage/timetable_style.dart';
import 'package:cabbbage/theme/glass.dart';
import 'package:flutter/material.dart';

Future<void> showPeriodTimeSheet(
  BuildContext context,
  TimetableController controller,
  int periodIndex,
) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (_) => _PeriodTimeSheet(
      controller: controller,
      periodIndex: periodIndex,
    ),
  );
}

class _PeriodTimeSheet extends StatefulWidget {
  const _PeriodTimeSheet({
    required this.controller,
    required this.periodIndex,
  });

  final TimetableController controller;
  final int periodIndex;

  @override
  State<_PeriodTimeSheet> createState() => _PeriodTimeSheetState();
}

class _PeriodTimeSheetState extends State<_PeriodTimeSheet> {
  late int _start;
  late int _end;
  String? _notice;

  TimetableController get c => widget.controller;

  @override
  void initState() {
    super.initState();
    final range = c.initialRangeForPeriod(widget.periodIndex);
    _start = range[0];
    _end = range[1];
  }

  TimeOfDay _toTimeOfDay(int minutes) =>
      TimeOfDay(hour: minutes ~/ 60, minute: minutes % 60);

  Future<void> _pickStart() async {
    final picked = await showTimePicker(
      context: context,
      initialTime: _toTimeOfDay(_start),
      helpText: '选择第 ${c.periods[widget.periodIndex].label} 节上课时间',
      cancelText: '取消',
      confirmText: '确定',
    );
    if (picked == null || !mounted) return;
    final minutes = picked.hour * 60 + picked.minute;
    final defaultEnd = TimetableController.suggestedEndForStart(minutes);
    if (defaultEnd == null) {
      setState(() {
        _notice = '上课时间太晚，需预留 ${TimetableController.defaultClassMinutes} 分钟课时';
      });
      return;
    }
    setState(() {
      _notice = null;
      if (minutes != _start) {
        _start = minutes;
        // 上课时间调整后，下课时间默认调整为上课时间 + 45 分钟。
        _end = defaultEnd;
      }
    });
  }

  Future<void> _pickEnd() async {
    final picked = await showTimePicker(
      context: context,
      initialTime: _toTimeOfDay(_end),
      helpText: '选择第 ${c.periods[widget.periodIndex].label} 节下课时间',
      cancelText: '取消',
      confirmText: '确定',
    );
    if (picked == null || !mounted) return;
    setState(() {
      _notice = null;
      _end = picked.hour * 60 + picked.minute;
    });
  }

  void _save() {
    final err = c.updatePeriodTime(widget.periodIndex, _start, _end);
    if (err != null) {
      setState(() => _notice = err);
      return;
    }
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.of(context).padding.bottom;
    final index = widget.periodIndex;
    final period = c.periods[index];
    final validation = c.validatePeriodTime(index, _start, _end);
    final error = _notice ?? validation;
    final canSave = error == null;
    final duration = _end > _start ? _end - _start : 0;
    final following = c.followingIndexesInSameHalfDay(index);
    final half = TimetableController.isMorning(index) ? '上午' : '下午';
    final cascadeText = following.isEmpty
        ? '本节为$half最后一节，不会影响后续课节'
        : '同一$half时段内，保存后第 ${following.map((i) => c.periods[i].label).join('、')} 节将按 ${TimetableController.breakMinutes} 分钟课间自动顺延';

    return GlassPanel(
      margin: const EdgeInsets.fromLTRB(10, 0, 10, 10),
      borderRadius: 28,
      padding: EdgeInsets.fromLTRB(16, 8, 16, 12 + bottomInset),
      // 底部弹窗底色用 90% 不透明，避免底层课表文字透出干扰阅读
      settings: popupGlassSettings(context),
      useOwnLayer: true,
      child: SafeArea(
        top: false,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(
                child: Container(
                  width: 36,
                  height: 4,
                  decoration: BoxDecoration(
                    color: ttSub(context).withValues(alpha: 0.4),
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Text(
                    '第 ${period.label} 节',
                    style: TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w700,
                      color: ttInk(context),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                    decoration: BoxDecoration(
                      color: ttAccentSoft(context),
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Text(
                      period.time.isEmpty ? '未设置时间' : period.time,
                      style: TextStyle(
                        fontSize: 10.5,
                        fontWeight: FontWeight.w600,
                        color: ttAccent(context),
                      ),
                    ),
                  ),
                  const Spacer(),
                  InkWell(
                    borderRadius: BorderRadius.circular(16),
                    onTap: () => Navigator.of(context).pop(),
                    child: Padding(
                      padding: const EdgeInsets.all(4),
                      child: Icon(
                        Icons.close_rounded,
                        size: 20,
                        color: ttSub(context),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  Expanded(
                    child: _TimeCard(
                      label: '上课时间',
                      hm: TimetableController.formatHm(_start),
                      highlight: true,
                      onTap: _pickStart,
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                    child: Icon(
                      Icons.arrow_forward_rounded,
                      size: 18,
                      color: ttSub(context),
                    ),
                  ),
                  Expanded(
                    child: _TimeCard(
                      label: '下课时间',
                      hm: TimetableController.formatHm(_end),
                      highlight: false,
                      onTap: _pickEnd,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                runSpacing: 6,
                children: [
                  _InfoPill(
                    icon: Icons.timer_outlined,
                    text: duration > 0 ? '课时 $duration 分钟' : '课时 --',
                  ),
                  const _InfoPill(
                    icon: Icons.more_horiz_rounded,
                    text: '课间 ${TimetableController.breakMinutes} 分钟',
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Text(
                '调整上课时间后，下课时间默认按 +${TimetableController.defaultClassMinutes} 分钟计算',
                style: TextStyle(
                  fontSize: 10.5,
                  color: ttSub(context),
                  height: 1.3,
                ),
              ),
              const SizedBox(height: 12),
              if (error != null)
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 11, vertical: 10),
                  decoration: BoxDecoration(
                    color: ttDanger(context).withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: ttDanger(context).withValues(alpha: 0.35),
                      width: 0.8,
                    ),
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(
                        Icons.error_outline_rounded,
                        size: 16,
                        color: ttDanger(context),
                      ),
                      const SizedBox(width: 7),
                      Expanded(
                        child: Text(
                          error,
                          style: TextStyle(
                            fontSize: 11.5,
                            color: ttDanger(context),
                            height: 1.35,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ),
                    ],
                  ),
                )
              else
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 11, vertical: 10),
                  decoration: BoxDecoration(
                    color: ttAccentSoft(context),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(
                        Icons.update_rounded,
                        size: 16,
                        color: ttAccent(context),
                      ),
                      const SizedBox(width: 7),
                      Expanded(
                        child: Text(
                          cascadeText,
                          style: TextStyle(
                            fontSize: 11.5,
                            color: ttAccent(context),
                            height: 1.35,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              const SizedBox(height: 14),
              Row(
                children: [
                  Expanded(
                    child: SizedBox(
                      height: 46,
                      child: OutlinedButton(
                        style: OutlinedButton.styleFrom(
                          foregroundColor: ttInk(context),
                          side: BorderSide(color: ttLine(context), width: 1),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                        ),
                        onPressed: () => Navigator.of(context).pop(),
                        child: const Text(
                          '取消',
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    flex: 2,
                    child: SizedBox(
                      height: 46,
                      child: FilledButton(
                        style: FilledButton.styleFrom(
                          backgroundColor: ttAccent(context),
                          foregroundColor: ttOnAccent(context),
                          disabledBackgroundColor:
                              ttAccent(context).withValues(alpha: 0.35),
                          disabledForegroundColor:
                              ttOnAccent(context).withValues(alpha: 0.75),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                        ),
                        onPressed: canSave ? _save : null,
                        child: const Text(
                          '保存',
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _TimeCard extends StatelessWidget {
  const _TimeCard({
    required this.label,
    required this.hm,
    required this.highlight,
    required this.onTap,
  });

  final String label;
  final String hm;
  final bool highlight;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final accent = ttAccent(context);
    return Material(
      color: highlight ? ttAccentSoft(context) : ttInset(context),
      borderRadius: BorderRadius.circular(16),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.fromLTRB(13, 11, 12, 12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: highlight ? accent.withValues(alpha: 0.55) : ttLine(context),
              width: 1,
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Text(
                    label,
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w600,
                      color: highlight ? accent : ttSub(context),
                    ),
                  ),
                  const Spacer(),
                  Icon(
                    Icons.schedule_rounded,
                    size: 14,
                    color: highlight ? accent : ttSub(context),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Text(
                  hm,
                  style: TextStyle(
                    fontSize: 26,
                    fontWeight: FontWeight.w700,
                    color: ttInk(context),
                    height: 1.1,
                    letterSpacing: -0.3,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _InfoPill extends StatelessWidget {
  const _InfoPill({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: ttInset(context),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 12, color: ttSub(context)),
          const SizedBox(width: 4),
          Text(
            text,
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w500,
              color: ttSub(context),
            ),
          ),
        ],
      ),
    );
  }
}
