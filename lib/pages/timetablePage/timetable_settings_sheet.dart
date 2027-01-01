import 'package:cabbbage/controllers/timetable_controller.dart';
import 'package:cabbbage/pages/timetablePage/timetable_style.dart';
import 'package:cabbbage/theme/glass.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';

Future<void> showTimetableSettingsSheet(
  BuildContext context,
  TimetableController controller,
) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (_) => _TimetableSettingsSheet(controller: controller),
  );
}

class _TimetableSettingsSheet extends StatefulWidget {
  const _TimetableSettingsSheet({required this.controller});

  final TimetableController controller;

  @override
  State<_TimetableSettingsSheet> createState() =>
      _TimetableSettingsSheetState();
}

class _TimetableSettingsSheetState extends State<_TimetableSettingsSheet> {
  bool _dayWarning = false;

  TimetableController get c => widget.controller;

  void _toggleDay(int weekdayIndex) {
    final ok = c.toggleVisibleDay(weekdayIndex);
    if (!ok) {
      setState(() => _dayWarning = true);
    } else if (_dayWarning) {
      setState(() => _dayWarning = false);
    }
  }

  void _applyQuickDays(List<int> days) {
    c.setVisibleDays(days);
    if (_dayWarning) setState(() => _dayWarning = false);
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.of(context).padding.bottom;
    final today = DateTime.now().weekday - 1;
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
                    '课表设置',
                    style: TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w700,
                      color: ttInk(context),
                    ),
                  ),
                  const Spacer(),
                  Semantics(
                    button: true,
                    label: '关闭设置',
                    child: InkWell(
                      borderRadius: BorderRadius.circular(18),
                      onTap: () => Navigator.of(context).pop(),
                      child: Padding(
                        padding: const EdgeInsets.all(8),
                        child: Icon(
                          Icons.close_rounded,
                          size: 20,
                          color: ttSub(context),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Obx(() {
                final count = c.periods.length;
                return Container(
                  padding: const EdgeInsets.fromLTRB(14, 12, 10, 12),
                  decoration: BoxDecoration(
                    color: ttInset(context),
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: ttLine(context), width: 0.7),
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              '每天课节数',
                              style: TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w600,
                                color: ttInk(context),
                              ),
                            ),
                            const SizedBox(height: 3),
                            Text(
                              '${TimetableController.minPeriodCount}–${TimetableController.maxPeriodCount} 节可选 · 第 4、5 节之间为午休',
                              style: TextStyle(
                                fontSize: 10.5,
                                color: ttSub(context),
                                height: 1.3,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      _StepButton(
                        icon: Icons.remove_rounded,
                        enabled: count > TimetableController.minPeriodCount,
                        onTap: () => c.setPeriodCount(count - 1),
                      ),
                      SizedBox(
                        width: 46,
                        child: Center(
                          child: Text(
                            '$count 节',
                            style: TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w700,
                              color: ttInk(context),
                            ),
                          ),
                        ),
                      ),
                      _StepButton(
                        icon: Icons.add_rounded,
                        enabled: count < TimetableController.maxPeriodCount,
                        onTap: () => c.setPeriodCount(count + 1),
                      ),
                    ],
                  ),
                );
              }),
              const SizedBox(height: 16),
              Row(
                children: [
                  Text(
                    '每周显示',
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      color: ttInk(context),
                    ),
                  ),
                  const Spacer(),
                  _QuickDayChip(
                    label: '工作日',
                    onTap: () => _applyQuickDays(const [0, 1, 2, 3, 4]),
                  ),
                  const SizedBox(width: 6),
                  _QuickDayChip(
                    label: '全周',
                    onTap: () => _applyQuickDays(const [0, 1, 2, 3, 4, 5, 6]),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Obx(() {
                final selected = c.visibleDays.toSet();
                return Row(
                  children: [
                    for (var i = 0;
                        i < TimetableController.allDayNames.length;
                        i++) ...[
                      if (i > 0) const SizedBox(width: 5),
                      Expanded(
                        child: _DayChip(
                          label: TimetableController.allDayNames[i],
                          selected: selected.contains(i),
                          isToday: i == today,
                          onTap: () => _toggleDay(i),
                        ),
                      ),
                    ],
                  ],
                );
              }),
              const SizedBox(height: 8),
              Align(
                alignment: Alignment.centerLeft,
                child: Text(
                  _dayWarning ? '至少保留一天显示' : '隐藏某天后课程仍会保留，重新显示即可恢复',
                  style: TextStyle(
                    fontSize: 11,
                    color: _dayWarning ? ttDanger(context) : ttSub(context),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              SizedBox(
                height: 46,
                child: FilledButton(
                  style: FilledButton.styleFrom(
                    backgroundColor: ttAccent(context),
                    foregroundColor: ttOnAccent(context),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                  onPressed: () => Navigator.of(context).pop(),
                  child: const Text(
                    '完成',
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                    ),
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

class _StepButton extends StatelessWidget {
  const _StepButton({
    required this.icon,
    required this.enabled,
    required this.onTap,
  });

  final IconData icon;
  final bool enabled;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      enabled: enabled,
      label: icon == Icons.add_rounded ? '增加课节数' : '减少课节数',
      child: InkWell(
        borderRadius: BorderRadius.circular(10),
        onTap: enabled ? onTap : null,
        child: Container(
          width: 40,
          height: 40,
          decoration: BoxDecoration(
            color: ttCard(context),
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: ttLine(context), width: 0.8),
          ),
          child: Icon(
            icon,
            size: 19,
            color: enabled
                ? ttInk(context)
                : ttSub(context).withValues(alpha: 0.35),
          ),
        ),
      ),
    );
  }
}

class _QuickDayChip extends StatelessWidget {
  const _QuickDayChip({required this.label, required this.onTap});

  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: '每周显示$label',
      excludeSemantics: true,
      child: Material(
        color: ttInset(context),
        borderRadius: BorderRadius.circular(8),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Container(
            constraints: const BoxConstraints(minHeight: 32),
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            alignment: Alignment.center,
            child: Text(
              label,
              style: TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w600,
                color: ttAccent(context),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _DayChip extends StatelessWidget {
  const _DayChip({
    required this.label,
    required this.selected,
    required this.isToday,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final bool isToday;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final accent = ttAccent(context);
    final bg = selected ? ttAccentSoft(context) : ttInset(context);
    final borderColor = selected ? accent.withValues(alpha: 0.65) : ttLine(context);
    return Material(
      color: bg,
      borderRadius: BorderRadius.circular(12),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Container(
          height: 42,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: borderColor, width: selected ? 1.2 : 0.8),
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(
                label,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                  color: selected ? accent : ttInk(context),
                  height: 1.1,
                ),
              ),
              const SizedBox(height: 3),
              Container(
                width: 4,
                height: 4,
                decoration: BoxDecoration(
                  color: isToday
                      ? (selected ? accent : ttSub(context))
                      : Colors.transparent,
                  shape: BoxShape.circle,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
