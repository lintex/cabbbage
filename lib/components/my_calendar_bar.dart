import 'package:cabbbage/tools/tools.dart';
import 'package:cabbbage/theme/glass.dart';
import 'package:flutter/material.dart';

/// 日记顶部的日期选择条：
/// - 横向展示最近 14 天（含今天），选中日期更早时自动补到最前；
/// - 点击日期切换选中；下方小圆点表示当天有记录；
/// - 右侧日历按钮可弹出日期选择器，跳转到任意历史日期。
class MyCalendarBar extends StatefulWidget {
  const MyCalendarBar({
    super.key,
    required this.selectedDate,
    required this.onChanged,
    this.counts = const {},
    this.daysBefore = 13,
  });

  final DateTime selectedDate;
  final ValueChanged<DateTime> onChanged;

  /// key 为 "yyyy-MM-dd"，value 为当天记录条数。
  final Map<String, int> counts;
  final int daysBefore;

  @override
  State<MyCalendarBar> createState() => _MyCalendarBarState();
}

class _MyCalendarBarState extends State<MyCalendarBar> {
  static const double _tileWidth = 46;
  static const double _tileHeight = 72;
  static const double _gap = 8;
  static const double _itemExtent = _tileWidth + _gap;

  final ScrollController _scrollController = ScrollController();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _scrollToSelected(animate: false);
    });
  }

  @override
  void didUpdateWidget(covariant MyCalendarBar oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!Tools.isSameDay(oldWidget.selectedDate, widget.selectedDate)) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _scrollToSelected(animate: true);
      });
    }
  }

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  List<DateTime> _buildDates() {
    final today = Tools.dateOnly(DateTime.now());
    final selected = Tools.dateOnly(widget.selectedDate);
    final recentStart = today.subtract(Duration(days: widget.daysBefore));
    final dates = <DateTime>[];
    if (selected.isBefore(recentStart)) {
      dates.add(selected);
    }
    for (int offset = -widget.daysBefore; offset <= 0; offset++) {
      dates.add(today.add(Duration(days: offset)));
    }
    return dates;
  }

  void _scrollToSelected({required bool animate}) {
    if (!_scrollController.hasClients) return;
    final dates = _buildDates();
    final index = dates.indexWhere(
        (d) => Tools.isSameDay(d, widget.selectedDate));
    if (index < 0) return;
    final position = _scrollController.position;
    final raw = index * _itemExtent - (position.viewportDimension - _tileWidth) / 2;
    final target = raw.clamp(0.0, position.maxScrollExtent).toDouble();
    if (animate) {
      _scrollController.animateTo(
        target,
        duration: const Duration(milliseconds: 260),
        curve: Curves.easeOutCubic,
      );
    } else {
      _scrollController.jumpTo(target);
    }
  }

  Future<void> _pickDate() async {
    final today = Tools.dateOnly(DateTime.now());
    final initial = Tools.dateOnly(widget.selectedDate);
    final picked = await showDatePicker(
      context: context,
      initialDate: initial.isAfter(today) ? today : initial,
      firstDate: DateTime(2000, 1, 1),
      lastDate: today,
      helpText: '选择日期',
      cancelText: '取消',
      confirmText: '确定',
    );
    if (picked != null) {
      widget.onChanged(Tools.dateOnly(picked));
    }
  }

  @override
  Widget build(BuildContext context) {
    final dates = _buildDates();
    final today = Tools.dateOnly(DateTime.now());
    final scheme = Theme.of(context).colorScheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final accent =
        isDark ? Colors.lightGreen.shade300 : Colors.lightGreen.shade800;

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 0),
      child: Row(
        children: [
          Expanded(
            child: SizedBox(
              height: _tileHeight,
              child: ListView.separated(
                controller: _scrollController,
                scrollDirection: Axis.horizontal,
                clipBehavior: Clip.none,
                itemCount: dates.length,
                separatorBuilder: (_, __) => const SizedBox(width: _gap),
                itemBuilder: (context, index) {
                  final date = dates[index];
                  final key = Tools.fmtYMD(date);
                  return MyCalendarBarTile(
                    date: date,
                    selected: Tools.isSameDay(date, widget.selectedDate),
                    isToday: Tools.isSameDay(date, today),
                    hasRecords: (widget.counts[key] ?? 0) > 0,
                    onTap: () => widget.onChanged(date),
                    width: _tileWidth,
                    height: _tileHeight,
                    accent: accent,
                    scheme: scheme,
                    isDark: isDark,
                  );
                },
              ),
            ),
          ),
          const SizedBox(width: _gap),
          GestureDetector(
            onTap: _pickDate,
            behavior: HitTestBehavior.opaque,
            child: Container(
              width: 48,
              height: _tileHeight,
              decoration: BoxDecoration(
                color: glassFill(context),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: glassStroke(context), width: 1),
              ),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(
                    Icons.calendar_month_outlined,
                    size: 20,
                    color: scheme.inversePrimary,
                  ),
                  const SizedBox(height: 4),
                  Text(
                    '选日期',
                    style: TextStyle(fontSize: 10, color: scheme.tertiary),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class MyCalendarBarTile extends StatelessWidget {
  const MyCalendarBarTile({
    super.key,
    required this.date,
    required this.selected,
    required this.isToday,
    required this.hasRecords,
    required this.onTap,
    this.width = 46,
    this.height = 72,
    this.accent,
    this.scheme,
    this.isDark = false,
  });

  final DateTime date;
  final bool selected;
  final bool isToday;
  final bool hasRecords;
  final VoidCallback onTap;
  final double width;
  final double height;
  final Color? accent;
  final ColorScheme? scheme;
  final bool isDark;

  static const List<String> _weekdays = ['', '一', '二', '三', '四', '五', '六', '日'];

  @override
  Widget build(BuildContext context) {
    final cs = scheme ?? Theme.of(context).colorScheme;
    final dark = isDark || Theme.of(context).brightness == Brightness.dark;
    final accentColor = accent ??
        (dark ? Colors.lightGreen.shade300 : Colors.lightGreen.shade800);
    final onAccent = dark ? const Color(0xFF1B260F) : Colors.white;
    final label = isToday ? '今天' : _weekdays[date.weekday];

    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        curve: Curves.easeOut,
        width: width,
        height: height,
        decoration: BoxDecoration(
          color: selected ? accentColor : glassFill(context),
          borderRadius: BorderRadius.circular(14),
          border: isToday && !selected
              ? Border.all(color: accentColor.withValues(alpha: 0.55), width: 1.2)
              : null,
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(
              label,
              style: TextStyle(
                fontSize: 11,
                height: 1.1,
                fontWeight:
                    selected || isToday ? FontWeight.w600 : FontWeight.normal,
                color: selected
                    ? onAccent.withValues(alpha: 0.85)
                    : (isToday ? accentColor : cs.tertiary),
              ),
            ),
            const SizedBox(height: 4),
            Text(
              '${date.day}',
              style: TextStyle(
                fontSize: 19,
                height: 1.1,
                fontWeight: FontWeight.w700,
                color: selected ? onAccent : cs.inversePrimary,
              ),
            ),
            const SizedBox(height: 6),
            Container(
              width: 5,
              height: 5,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: hasRecords
                    ? (selected ? onAccent : accentColor)
                    : Colors.transparent,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
