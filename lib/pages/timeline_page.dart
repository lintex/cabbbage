import 'package:cabbbage/components/my_calendar_bar.dart';
import 'package:cabbbage/components/my_auto_load_more.dart';
import 'package:cabbbage/components/my_card_content.dart';
import 'package:cabbbage/components/my_circle_tool_button.dart';
import 'package:cabbbage/components/my_input_textfield.dart';
import 'package:cabbbage/components/my_quote_footer.dart';
import 'package:cabbbage/components/my_timeline_tile.dart';
import 'package:cabbbage/controllers/health_controller.dart';
import 'package:cabbbage/models/database.dart';
import 'package:cabbbage/models/health_models.dart';
import 'package:cabbbage/tools/tools.dart';
import 'package:cabbbage/theme/glass.dart';
import 'package:flutter/material.dart';
import 'package:cabbbage/components/my_app_bar.dart';
import 'package:get/get.dart';

class TimelinePage extends StatefulWidget {
  const TimelinePage({super.key});

  @override
  State<TimelinePage> createState() => _TimelinePageState();
}

class _TimelinePageState extends State<TimelinePage> {
  late final Database _db;
  final HealthController _health = Get.find<HealthController>();
  final TextEditingController _controller = TextEditingController();
  final FocusNode _focusNode = FocusNode();
  final ScrollController _scrollController = ScrollController();
  late DateTime _selectedDay;

  @override
  void initState() {
    super.initState();
    _db = Get.isRegistered<Database>()
        ? Get.find<Database>()
        : Get.put(Database());
    _selectedDay = Tools.dateOnly(DateTime.now());
    _focusNode.addListener(_onFocusChanged);

    // 首次进入：加载今天的数据（倒序展示，最新一条在最上方）
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      await _db.setTimelineDay(_selectedDay);
      if (!mounted) return;
      await _scrollToTop(animate: false);
    });
  }

  void _onFocusChanged() {
    if (_focusNode.hasFocus) {
      Future.delayed(const Duration(milliseconds: 320), () {
        if (mounted) _scrollToTop();
      });
    }
  }

  @override
  void dispose() {
    _focusNode.removeListener(_onFocusChanged);
    _focusNode.dispose();
    _controller.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  Future<void> _scrollToTop({bool animate = true}) async {
    await Future.delayed(const Duration(milliseconds: 60));
    if (!mounted || !_scrollController.hasClients) return;
    if (animate) {
      await _scrollController.animateTo(
        0,
        duration: const Duration(milliseconds: 320),
        curve: Curves.easeOutCubic,
      );
    } else {
      _scrollController.jumpTo(0);
    }
  }

  Future<void> _selectDay(DateTime day) async {
    final target = Tools.dateOnly(day);
    if (Tools.isSameDay(target, _selectedDay)) return;
    setState(() => _selectedDay = target);
    await _db.setTimelineDay(target);
    if (!mounted) return;
    await _scrollToTop(animate: false);
  }

  void _backToToday() => _selectDay(Tools.dateOnly(DateTime.now()));

  bool get _isToday =>
      Tools.isSameDay(_selectedDay, Tools.dateOnly(DateTime.now()));

  Color _accent(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark
          ? Colors.lightGreen.shade300
          : Colors.lightGreen.shade700;

  Future<void> _send() async {
    final content = _controller.text.trim();
    if (content.isEmpty) {
      Get.snackbar('error', '内容为空！', duration: const Duration(seconds: 1));
      return;
    }
    final now = DateTime.now();
    // 查看历史日期时补记：时间使用所选日期的当天此刻，方便按时间顺序归入那一天
    final DateTime created = _isToday
        ? now
        : DateTime(_selectedDay.year, _selectedDay.month, _selectedDay.day,
            now.hour, now.minute, now.second);
    _controller.clear();
    await _db.addNote(content, cabId: 10, createdTime: created);
    if (!mounted) return;
    _scrollToTop();
    Get.snackbar(
      'success',
      _isToday ? '草稿添加成功！' : '已补记到 ${Tools.fmtMD(Tools.fmtYMD(_selectedDay))}',
      duration: const Duration(seconds: 1),
    );
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Scaffold(
      resizeToAvoidBottomInset: true,
      appBar: const MyAppBar(title: '日记'),
      body: Column(
        children: [
          const SizedBox(height: 2),
          Obx(() => MyCalendarBar(
                selectedDate: _selectedDay,
                counts: Map<String, int>.from(_db.dayCounts),
                onChanged: _selectDay,
              )),
          _dayHeader(scheme),
          Expanded(child: _dayContent(scheme)),
          _bottomInput(),
        ],
      ),
    );
  }

  Widget _dayHeader(ColorScheme scheme) {
    final accent = _accent(context);
    final today = _isToday;
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 14, 20, 4),
      child: Row(
        children: [
          Expanded(
            child: Text(
              Tools.fmtMDWeek(_selectedDay),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w600,
                letterSpacing: 0.2,
                color: scheme.inversePrimary,
              ),
            ),
          ),
          Obx(() => Text(
                '共 ${_db.dayNotesTotal.value + _healthItems(_dateStr).length} 条',
                style: TextStyle(fontSize: 12, color: scheme.tertiary),
              )),
          if (!today) ...[
            const SizedBox(width: 10),
            GestureDetector(
              onTap: _backToToday,
              behavior: HitTestBehavior.opaque,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                decoration: BoxDecoration(
                  color: accent.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.today_rounded, size: 13, color: accent),
                    const SizedBox(width: 3),
                    Text(
                      '回今天',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        color: accent,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  String get _dateStr => Tools.fmtYMD(_selectedDay);

  String _trimNum(double v) {
    if (v == v.roundToDouble()) return v.toInt().toString();
    return v.toStringAsFixed(1);
  }

  String _exerciseText(ExerciseRecord rec) {
    final parts = <String>[];
    if (rec.pushups > 0) parts.add('俯卧撑 ${rec.pushups}');
    if (rec.situps > 0) parts.add('仰卧起坐 ${rec.situps}');
    if (rec.squats > 0) parts.add('深蹲 ${rec.squats}');
    if (rec.curl > 0) parts.add('哑铃弯举 ${rec.curl}');
    if (rec.run > 0) parts.add('跑步 ${_trimNum(rec.run)} km');
    if (rec.ride > 0) parts.add('骑行 ${_trimNum(rec.ride)} km');
    return parts.isEmpty ? '已记录' : parts.join(' · ');
  }

  /// 所选日期的体重 / 锻炼 / 饮食记录，转为时间线条目
  List<_HealthEntry> _healthItems(String date) {
    final items = <_HealthEntry>[];
    final weight = _health.weightOf(date);
    if (weight != null) {
      items.add(_HealthEntry(
        tag: '体重',
        text: '${weight.value.toStringAsFixed(2)} 斤',
      ));
    }
    final exercise = _health.exerciseOf(date);
    if (exercise != null) {
      items.add(_HealthEntry(
        tag: '锻炼',
        text: _exerciseText(exercise),
        note: exercise.note.trim(),
      ));
    }
    final diet = _health.dietOf(date);
    if (diet != null) {
      items.add(_HealthEntry(
        tag: '饮食',
        text: '早 ${diet.breakfast} · 午 ${diet.lunch} · 晚 ${diet.dinner}（饱腹度）',
        note: diet.note.trim(),
      ));
    }
    return items;
  }

  Widget _dayContent(ColorScheme scheme) {
    return Obx(() {
      final notes = _db.dayNotes;
      final hasMore = _db.hasMoreDayNotes;
      final healthItems = _healthItems(_dateStr);
      // 还有更早的记录时，先不展示健康条目和底部语录，避免加载下一页后内容插入导致跳动
      final total = hasMore ? notes.length + 1 : notes.length + healthItems.length;
      if (total == 0) return _emptyState(scheme);
      return MyAutoLoadMore(
        hasMore: hasMore,
        onLoadMore: _db.loadMoreDayNotes,
        child: ListView.builder(
          controller: _scrollController,
          padding: const EdgeInsets.fromLTRB(0, 8, 16, 12),
          // 末尾多一项：随机语录，随列表一起滚动
          itemCount: total + 1,
          itemBuilder: (context, index) {
            if (hasMore && index == notes.length) {
              return Padding(
                padding: const EdgeInsets.fromLTRB(34, 18, 20, 8),
                child: Center(
                  child: Text(
                    '上滑加载更多…',
                    style: TextStyle(fontSize: 12, color: scheme.tertiary),
                  ),
                ),
              );
            }
            if (index == total) {
              return const MyQuoteFooter(
                padding: EdgeInsets.fromLTRB(34, 18, 20, 8),
              );
            }
            if (index < notes.length) {
              final note = notes[index];
              final created =
                  note.createdTime ?? DateTime.fromMillisecondsSinceEpoch(0);
              return GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () => Get.toNamed('/editNote', arguments: note),
                child: MyTimelineTile(
                  MyCardContent(note: note, textCollapsed: false),
                  timeLabel: Tools.fmtTime(created),
                  tag: note.cabId == 10 ? '草稿' : null,
                  isFirst: index == 0,
                  isLast: index == total - 1,
                ),
              );
            }
            final item = healthItems[index - notes.length];
            return GestureDetector(
              onTap: () => Get.toNamed('/health'),
              child: MyTimelineTile(
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(item.text),
                    if (item.note.isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.only(top: 4),
                        child: Text(
                          item.note,
                          style: TextStyle(
                            fontSize: 12.5,
                            color: scheme.tertiary,
                          ),
                        ),
                      ),
                  ],
                ),
                tag: item.tag,
                isFirst: index == 0,
                isLast: index == total - 1,
              ),
            );
          },
        ),
      );
    });
  }

  Widget _emptyState(ColorScheme scheme) {
    final accent = _accent(context);
    final today = _isToday;
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 64,
              height: 64,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: glassFill(context),
                border: Border.all(color: glassStroke(context)),
              ),
              child: Icon(
                Icons.auto_stories_outlined,
                size: 28,
                color: scheme.tertiary,
              ),
            ),
            const SizedBox(height: 16),
            Text(
              '这一天还没有记录',
              style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w600,
                color: scheme.inversePrimary,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              today ? '在下方写下此刻的想法吧' : '在下方补记这一天的片段，或切换到其他日期',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 12,
                height: 1.5,
                color: scheme.tertiary,
              ),
            ),
            if (!today) ...[
              const SizedBox(height: 16),
              GestureDetector(
                onTap: _backToToday,
                behavior: HitTestBehavior.opaque,
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                  decoration: BoxDecoration(
                    color: accent.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(
                    '回到今天',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: accent,
                    ),
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _bottomInput() {
    final today = _isToday;
    final hint = today
        ? '写下此刻的想法…'
        : '补记 ${Tools.fmtMD(Tools.fmtYMD(_selectedDay))} 的片段…';
    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 6, 16, 12),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Expanded(
              child: MyInputTextField(
                controller: _controller,
                focusNode: _focusNode,
                hintText: hint,
              ),
            ),
            const SizedBox(width: 8),
            MyCircleToolButton(
              icon: Icons.send_rounded,
              onPressed: _send,
            ),
          ],
        ),
      ),
    );
  }
}

class _HealthEntry {
  final String tag;
  final String text;
  final String note;
  const _HealthEntry({required this.tag, required this.text, this.note = ''});
}
