import 'package:cabbbage/theme/app_colors.dart';
import 'package:cabbbage/theme/glass.dart';
import 'package:cabbbage/tools/tools.dart';
import 'package:flutter/material.dart';

/// 选择日期 + 时间的玻璃底部弹窗（日记补记时间 / 修改日记记录时间共用）。
Future<DateTime?> showRecordTimeSheet(
  BuildContext context, {
  required DateTime initial,
  String title = '选择时间',
}) {
  return showGlassSheet<DateTime>(
    context: context,
    builder: (_) => RecordTimeSheet(initial: initial, title: title),
  );
}

class RecordTimeSheet extends StatefulWidget {
  const RecordTimeSheet({
    super.key,
    required this.initial,
    this.title = '选择时间',
  });

  final DateTime initial;
  final String title;

  @override
  State<RecordTimeSheet> createState() => _RecordTimeSheetState();
}

class _RecordTimeSheetState extends State<RecordTimeSheet> {
  late DateTime _date;
  late TimeOfDay _time;

  @override
  void initState() {
    super.initState();
    _date = Tools.dateOnly(widget.initial);
    _time = TimeOfDay.fromDateTime(widget.initial);
  }

  String get _hm =>
      '${_time.hour.toString().padLeft(2, '0')}:${_time.minute.toString().padLeft(2, '0')}';

  String _dateLabel() {
    const weekdays = ['', '一', '二', '三', '四', '五', '六', '日'];
    return '${_date.month}月${_date.day}日 周${weekdays[_date.weekday]}';
  }

  Future<void> _pickDate() async {
    final today = Tools.dateOnly(DateTime.now());
    final initial = _date.isAfter(today) ? today : _date;
    final picked = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: DateTime(2000, 1, 1),
      lastDate: today,
      helpText: '选择日期',
      cancelText: '取消',
      confirmText: '确定',
    );
    if (picked != null && mounted) {
      setState(() => _date = Tools.dateOnly(picked));
    }
  }

  Future<void> _pickTime() async {
    final picked = await showTimePicker(
      context: context,
      initialTime: _time,
      helpText: '选择时间',
      cancelText: '取消',
      confirmText: '确定',
    );
    if (picked != null && mounted) {
      setState(() => _time = picked);
    }
  }

  void _useNow() {
    final now = DateTime.now();
    setState(() {
      _date = Tools.dateOnly(now);
      _time = TimeOfDay.fromDateTime(now);
    });
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final accent = kAccentGreen.ink(context);
    final onAccent = kAccentGreen.on(context);
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          widget.title,
          style: TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w700,
            color: scheme.inversePrimary,
          ),
        ),
        const SizedBox(height: 14),
        Row(
          children: [
            Expanded(
              child: _RecordTimeField(
                label: '日期',
                value: _dateLabel(),
                icon: Icons.calendar_today_rounded,
                onTap: _pickDate,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: _RecordTimeField(
                label: '时间',
                value: _hm,
                icon: Icons.schedule_rounded,
                onTap: _pickTime,
              ),
            ),
          ],
        ),
        const SizedBox(height: 14),
        Row(
          children: [
            TextButton(
              onPressed: _useNow,
              style: TextButton.styleFrom(
                foregroundColor: accent,
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 8),
                minimumSize: const Size(0, 36),
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              ),
              child: const Text(
                '设为当前时间',
                style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600),
              ),
            ),
            const Spacer(),
            TextButton(
              onPressed: () => Navigator.pop(context),
              style: TextButton.styleFrom(
                foregroundColor: scheme.tertiary,
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                minimumSize: const Size(0, 36),
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              ),
              child: const Text('取消', style: TextStyle(fontSize: 13)),
            ),
            const SizedBox(width: 4),
            TextButton(
              onPressed: () {
                final picked = DateTime(
                  _date.year,
                  _date.month,
                  _date.day,
                  _time.hour,
                  _time.minute,
                );
                Navigator.pop(context, picked);
              },
              style: TextButton.styleFrom(
                foregroundColor: onAccent,
                backgroundColor: accent,
                padding:
                    const EdgeInsets.symmetric(horizontal: 18, vertical: 8),
                minimumSize: const Size(0, 36),
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                shape: const StadiumBorder(),
              ),
              child: const Text(
                '确定',
                style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _RecordTimeField extends StatelessWidget {
  const _RecordTimeField({
    required this.label,
    required this.value,
    required this.icon,
    required this.onTap,
  });

  final String label;
  final String value;
  final IconData icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final accent = kAccentGreen.ink(context);
    return Semantics(
      button: true,
      label: '$label $value',
      excludeSemantics: true,
      child: GestureDetector(
        onTap: onTap,
        behavior: HitTestBehavior.opaque,
        child: Container(
          padding: const EdgeInsets.fromLTRB(10, 9, 10, 9),
          decoration: BoxDecoration(
            color: glassFill(context),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: glassStroke(context)),
          ),
          child: Row(
            children: [
              Icon(icon, size: 16, color: accent),
              const SizedBox(width: 7),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      label,
                      style: TextStyle(
                        fontSize: 10.5,
                        height: 1.2,
                        color: scheme.tertiary,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      value,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 13,
                        height: 1.25,
                        fontWeight: FontWeight.w600,
                        color: scheme.inversePrimary,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
