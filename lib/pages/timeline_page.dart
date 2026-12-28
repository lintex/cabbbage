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
import 'package:cabbbage/models/note.dart';
import 'package:cabbbage/services/ai_summary_service.dart';
import 'package:cabbbage/services/cloud/cloud_api.dart';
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
  static const Color _kNoteColor = Color(0xFF4A90D9);
  static const Color _kWeightColor = Color(0xFF08C160);
  static const Color _kExerciseColor = Color(0xFFE8736A);
  static const Color _kDietColor = Color(0xFFF0A44A);

  late final Database _db;
  late final AiSummaryService _aiSummaryService;
  final HealthController _health = Get.find<HealthController>();
  final TextEditingController _controller = TextEditingController();
  final FocusNode _focusNode = FocusNode();
  final ScrollController _scrollController = ScrollController();
  late DateTime _selectedDay;

  /// 手动选择的添加时间；为空时默认使用当前时间（查看历史日期时为所选日期下的当前时分）
  DateTime? _manualAddTime;

  // ---------------- 日记 AI 总结状态 ----------------
  /// 当前日期用于总结的纯文本内容（全部笔记 + 健康记录）及其 SHA-1 指纹
  String _summaryContent = '';
  String _summaryHash = '';

  /// 上次触发总结检查时的列表内容指纹，用于避免每次重建都重复查询
  String _summarySignature = '';

  /// 当前展示的总结正文、它对应的内容指纹、是否已落后于最新内容
  String? _aiSummary;
  bool _aiSummaryStale = false;

  bool _aiSummaryLoading = false;
  String? _aiSummaryError;
  bool _aiSummaryNeedLogin = false;
  int _aiSummaryReqSeq = 0;
  String _aiSummaryDate = '';

  @override
  void initState() {
    super.initState();
    _db = Get.isRegistered<Database>()
        ? Get.find<Database>()
        : Get.put(Database());
    _aiSummaryService = Get.isRegistered<AiSummaryService>()
        ? Get.find<AiSummaryService>()
        : Get.put(AiSummaryService());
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
    setState(() {
      _selectedDay = target;
      _manualAddTime = null;
    });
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

  /// 默认添加时间：今天用当前时刻；历史日期则补记在所选日期下的当前时分
  DateTime _defaultAddTime() {
    final now = DateTime.now();
    if (_isToday) return now;
    return DateTime(_selectedDay.year, _selectedDay.month, _selectedDay.day,
        now.hour, now.minute);
  }

  DateTime _effectiveAddTime() => _manualAddTime ?? _defaultAddTime();

  String _addTimeLabel() {
    final t = _effectiveAddTime();
    final sameDay = Tools.isSameDay(t, _selectedDay);
    return sameDay
        ? Tools.fmtTime(t)
        : '${t.month}/${t.day} ${Tools.fmtTime(t)}';
  }

  Future<void> _pickAddTime() async {
    _focusNode.unfocus();
    final picked = await showGlassSheet<DateTime>(
      context: context,
      builder: (_) => _AddTimeSheet(initial: _effectiveAddTime()),
    );
    if (picked == null || !mounted) return;
    setState(() => _manualAddTime = picked);
  }

  Future<void> _send() async {
    final content = _controller.text.trim();
    if (content.isEmpty) {
      Get.snackbar('error', '内容为空！', duration: const Duration(seconds: 1));
      return;
    }
    final now = DateTime.now();
    final today = Tools.dateOnly(now);
    final created = _effectiveAddTime();
    final targetDay = Tools.dateOnly(created);
    final isToday = Tools.isSameDay(targetDay, today);
    _controller.clear();
    final changedDay = !Tools.isSameDay(targetDay, _selectedDay);
    setState(() {
      _manualAddTime = null;
      if (changedDay) _selectedDay = targetDay;
    });
    if (changedDay) {
      await _db.setTimelineDay(targetDay);
    }
    await _db.addNote(content, cabId: 10, createdTime: created);
    if (!mounted) return;
    _scrollToTop();
    Get.snackbar(
      'success',
      isToday ? '草稿添加成功！' : '已补记到 ${Tools.fmtMD(Tools.fmtYMD(targetDay))}',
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
          Obx(() {
            final counts = <String, int>{..._db.dayCounts};
            _mergeHealthCounts(counts);
            return MyCalendarBar(
              selectedDate: _selectedDay,
              counts: counts,
              onChanged: _selectDay,
            );
          }),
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

  /// 所选日期的体重 / 锻炼 / 饮食记录，转为时间线条目（带添加时间）
  List<_HealthEntry> _healthItems(String date) {
    final items = <_HealthEntry>[];
    final weight = _health.weightOf(date);
    if (weight != null) {
      items.add(_HealthEntry(
        tag: '体重',
        text: '${weight.value.toStringAsFixed(2)} 斤',
        icon: Icons.monitor_weight_outlined,
        color: _kWeightColor,
        time: weight.recordedAt,
      ));
    }
    final exercise = _health.exerciseOf(date);
    if (exercise != null) {
      items.add(_HealthEntry(
        tag: '锻炼',
        text: _exerciseText(exercise),
        note: exercise.note.trim(),
        icon: Icons.fitness_center_rounded,
        color: _kExerciseColor,
        time: exercise.recordedAt,
      ));
    }
    final diet = _health.dietOf(date);
    if (diet != null) {
      items.add(_HealthEntry(
        tag: '饮食',
        text: '早 ${diet.breakfast} · 午 ${diet.lunch} · 晚 ${diet.dinner}（饱腹度）',
        note: diet.note.trim(),
        icon: Icons.restaurant_rounded,
        color: _kDietColor,
        time: diet.recordedAt,
      ));
    }
    return items;
  }

  /// 日期条圆点计数同时纳入健康记录，避免只有健康数据的日期没有圆点
  void _mergeHealthCounts(Map<String, int> counts) {
    void add(String date) {
      if (date.isEmpty) return;
      counts[date] = (counts[date] ?? 0) + 1;
    }

    for (final w in _health.weights) {
      add(w.date);
    }
    for (final e in _health.exercises) {
      add(e.date);
    }
    for (final d in _health.diets) {
      add(d.date);
    }
  }

  List<_TimelineEntry> _buildEntries(
    ColorScheme scheme,
    List<Note> notes,
    List<_HealthEntry> healthItems,
  ) {
    var order = 0;
    final entries = <_TimelineEntry>[];
    final accent = _accent(context);

    for (final note in notes) {
      final created = note.createdTime;
      final isDraft = note.cabId == 10;
      entries.add(_TimelineEntry(
        time: created,
        timeLabel: created == null ? '全天' : Tools.fmtTime(created),
        tag: isDraft ? '草稿' : '笔记',
        icon: isDraft ? Icons.edit_note_rounded : Icons.article_outlined,
        color: isDraft ? accent : _kNoteColor,
        child: MyCardContent(note: note, textCollapsed: false),
        onTap: () => Get.toNamed('/editNote', arguments: note),
        order: order++,
      ));
    }

    for (final item in healthItems) {
      entries.add(_TimelineEntry(
        time: item.time,
        timeLabel: item.time == null ? '全天' : Tools.fmtTime(item.time!),
        tag: item.tag,
        icon: item.icon,
        color: item.color,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(item.text),
            if (item.note.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 3),
                child: Text(
                  item.note,
                  style: TextStyle(
                    fontSize: 13,
                    height: 1.45,
                    color: scheme.tertiary,
                  ),
                ),
              ),
          ],
        ),
        onTap: () => Get.toNamed('/health'),
        order: order++,
      ));
    }

    // 按添加时间倒序混排（最新在上）；旧健康记录没有时间时标记为「全天」排在末尾
    entries.sort((a, b) {
      final at = a.time;
      final bt = b.time;
      if (at == null && bt == null) return a.order.compareTo(b.order);
      if (at == null) return 1;
      if (bt == null) return -1;
      final cmp = bt.compareTo(at);
      return cmp != 0 ? cmp : a.order.compareTo(b.order);
    });
    return entries;
  }

  Widget _noteTile({
    required Note note,
    required String timeLabel,
    required bool isFirst,
    required bool isLast,
  }) {
    final accent = _accent(context);
    final isDraft = note.cabId == 10;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () => Get.toNamed('/editNote', arguments: note),
      child: MyTimelineTile(
        MyCardContent(note: note, textCollapsed: false),
        timeLabel: timeLabel,
        tag: isDraft ? '草稿' : '笔记',
        tagIcon: isDraft ? Icons.edit_note_rounded : Icons.article_outlined,
        tagColor: isDraft ? accent : _kNoteColor,
        isFirst: isFirst,
        isLast: isLast,
      ),
    );
  }

  /// 将某一天的全部笔记 + 健康记录拼成送给 AI 的纯文本
  String _buildSummaryContent(List<Note> notes, List<_HealthEntry> healthItems) {
    final lines = <String>[];
    for (final note in notes) {
      final text = note.text.trim();
      if (text.isEmpty) continue;
      final t = note.createdTime;
      final time = t == null ? '全天' : Tools.fmtTime(t);
      final tag = note.cabId == 10 ? '日记' : '笔记';
      lines.add('$time $tag：$text');
    }
    for (final item in healthItems) {
      final t = item.time;
      final time = t == null ? '全天' : Tools.fmtTime(t);
      final note = item.note.trim();
      lines.add('$time ${item.tag}：${item.text}${note.isEmpty ? '' : '（$note）'}');
    }
    return lines.join('\n');
  }

  /// 列表内容的轻量指纹：日期 / 已加载笔记 / 健康记录有变化时触发总结检查
  String _summarySignatureOf(List<Note> notes, List<_HealthEntry> healthItems) {
    final buf = StringBuffer(_dateStr);
    buf.write('|${_db.dayNotesTotal.value}');
    for (final n in notes) {
      buf.write(
          '|${n.id}:${n.cabId}:${n.lastEditedTime?.millisecondsSinceEpoch ?? 0}:${n.text.hashCode}:${n.images.length}');
    }
    for (final h in healthItems) {
      buf.write('|${h.tag}:${h.text}:${h.note}');
    }
    return buf.toString();
  }

  void _scheduleSummarySync(List<Note> notes, List<_HealthEntry> healthItems) {
    final sig = _summarySignatureOf(notes, healthItems);
    if (sig == _summarySignature) return;
    _summarySignature = sig;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _loadSummaryForCurrentDay();
    });
  }

  /// 根据当前选中日期，从本地缓存读取或自动生成一次 AI 总结
  Future<void> _loadSummaryForCurrentDay() async {
    final day = _selectedDay;
    final date = Tools.fmtYMD(day);
    final List<Note> allNotes;
    try {
      allNotes = await _db.fetchAllDayNotes(day);
    } catch (_) {
      return;
    }
    if (!mounted || _dateStr != date) return;

    // 切换到了另一天：作废上一天还没返回的请求，避免旧总结写进新日期的界面
    if (_aiSummaryDate != date) {
      _aiSummaryDate = date;
      _aiSummaryReqSeq++;
    }

    final content = _buildSummaryContent(allNotes, _healthItems(date));
    if (content.trim().isEmpty) {
      if (_summaryContent.isEmpty && _aiSummary == null) return;
      _aiSummaryReqSeq++;
      setState(() {
        _summaryContent = '';
        _summaryHash = '';
        _aiSummary = null;
        _aiSummaryStale = false;
        _aiSummaryLoading = false;
        _aiSummaryError = null;
        _aiSummaryNeedLogin = false;
      });
      return;
    }

    final hash = _aiSummaryService.hashContent(content);
    final cache = _aiSummaryService.read(date);

    setState(() {
      _summaryContent = content;
      _summaryHash = hash;
      _aiSummaryError = null;
      _aiSummaryNeedLogin = false;
      _aiSummaryLoading = false;
    });

    if (cache != null && cache.hash == hash) {
      // 内容没变：直接用缓存的总结
      setState(() {
        _aiSummary = cache.text;
        _aiSummaryStale = false;
      });
      return;
    }

    if (cache != null) {
      // 这一天有旧总结但日记内容改过了：先保留旧总结并提示可刷新
      setState(() {
        _aiSummary = cache.text;
        _aiSummaryStale = true;
      });
      return;
    }

    // 这一天还没有总结：自动生成一次
    setState(() {
      _aiSummary = null;
      _aiSummaryStale = false;
    });
    await _generateSummary();
  }

  /// 请求 Worker 生成 AI 总结并写入本地缓存
  Future<void> _generateSummary() async {
    final date = _dateStr;
    final content = _summaryContent;
    final hash = _summaryHash;
    if (content.isEmpty || _aiSummaryLoading) return;

    final seq = ++_aiSummaryReqSeq;
    setState(() {
      _aiSummaryLoading = true;
      _aiSummaryError = null;
      _aiSummaryNeedLogin = false;
    });
    try {
      final text =
          await _aiSummaryService.generate(date: date, content: content);
      if (!mounted || seq != _aiSummaryReqSeq) return;
      await _aiSummaryService.save(date, hash, text);
      if (!mounted || seq != _aiSummaryReqSeq) return;
      setState(() {
        _aiSummary = text;
        _aiSummaryStale = hash != _summaryHash;
        _aiSummaryLoading = false;
      });
    } on CloudApiException catch (e) {
      if (!mounted || seq != _aiSummaryReqSeq) return;
      setState(() {
        _aiSummaryLoading = false;
        _aiSummaryError = e.message;
        _aiSummaryNeedLogin = e.code == 'NOT_LOGGED_IN' || e.isUnauthorized;
      });
    } catch (_) {
      if (!mounted || seq != _aiSummaryReqSeq) return;
      setState(() {
        _aiSummaryLoading = false;
        _aiSummaryError = 'AI 总结失败，请稍后重试';
      });
    }
  }

  /// 日记列表顶部的 AI 总结卡片
  Widget _aiSummaryCard(ColorScheme scheme) {
    final accent = _accent(context);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final hasSummary = (_aiSummary ?? '').isNotEmpty;
    final error = _aiSummaryError;
    final errorColor =
        isDark ? Colors.redAccent.shade100 : Colors.red.shade600;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 0, 8),
      child: GlassPanel(
        width: double.infinity,
        padding: const EdgeInsets.fromLTRB(14, 11, 10, 12),
        borderRadius: 18,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(Icons.auto_awesome_rounded, size: 15, color: accent),
                const SizedBox(width: 5),
                Text(
                  'AI 总结',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: scheme.inversePrimary,
                  ),
                ),
                if (_aiSummaryStale && hasSummary) ...[
                  const SizedBox(width: 6),
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                    decoration: BoxDecoration(
                      color: accent.withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      '内容有更新',
                      style: TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.w600,
                        color: accent,
                      ),
                    ),
                  ),
                ],
                const Spacer(),
                if (_aiSummaryLoading)
                  Padding(
                    padding: const EdgeInsets.only(right: 6),
                    child: SizedBox(
                      width: 14,
                      height: 14,
                      child: CircularProgressIndicator(
                        strokeWidth: 1.8,
                        color: accent,
                      ),
                    ),
                  )
                else
                  GestureDetector(
                    onTap: _summaryContent.isEmpty ? null : _generateSummary,
                    behavior: HitTestBehavior.opaque,
                    child: Padding(
                      padding: const EdgeInsets.all(4),
                      child: Icon(
                        Icons.refresh_rounded,
                        size: 18,
                        color: accent,
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 7),
            if (hasSummary) ...[
              Text(
                _aiSummary!,
                style: TextStyle(
                  fontSize: 13.5,
                  height: 1.55,
                  color: scheme.onSurface.withValues(alpha: 0.86),
                ),
              ),
              if (error != null)
                Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Text(
                    error,
                    style: TextStyle(fontSize: 11.5, color: errorColor),
                  ),
                ),
            ] else if (_aiSummaryLoading)
              Text(
                '正在整理这一天的记录…',
                style: TextStyle(
                  fontSize: 12.5,
                  height: 1.5,
                  color: scheme.tertiary,
                ),
              )
            else
              Row(
                children: [
                  Expanded(
                    child: Text(
                      error ?? '点右侧刷新，生成这一天的 AI 总结',
                      style: TextStyle(
                        fontSize: 12.5,
                        height: 1.5,
                        color: error != null ? errorColor : scheme.tertiary,
                      ),
                    ),
                  ),
                  if (_aiSummaryNeedLogin)
                    GestureDetector(
                      onTap: () => Get.toNamed('/cloud'),
                      behavior: HitTestBehavior.opaque,
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 8, vertical: 4),
                        child: Text(
                          '去登录',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: accent,
                          ),
                        ),
                      ),
                    ),
                ],
              ),
          ],
        ),
      ),
    );
  }

  Widget _dayContent(ColorScheme scheme) {
    return Obx(() {
      final notes = _db.dayNotes;
      final hasMore = _db.hasMoreDayNotes;
      final healthItems = _healthItems(_dateStr);
      _scheduleSummarySync(notes, healthItems);
      if (notes.isEmpty && healthItems.isEmpty) return _emptyState(scheme);

      // 还有更早的笔记未加载完时，先按页展示笔记并继续加载，避免健康条目插入导致跳动
      if (hasMore) {
        return MyAutoLoadMore(
          hasMore: true,
          onLoadMore: _db.loadMoreDayNotes,
          child: ListView.builder(
            controller: _scrollController,
            padding: const EdgeInsets.fromLTRB(0, 6, 16, 12),
            itemCount: notes.length + 2,
            itemBuilder: (context, index) {
              if (index == 0) return _aiSummaryCard(scheme);
              if (index == notes.length + 1) {
                return Padding(
                  padding: const EdgeInsets.fromLTRB(62, 18, 20, 8),
                  child: Center(
                    child: Text(
                      '上滑加载更多…',
                      style: TextStyle(fontSize: 12, color: scheme.tertiary),
                    ),
                  ),
                );
              }
              final note = notes[index - 1];
              final created = note.createdTime;
              return _noteTile(
                note: note,
                timeLabel: created == null ? '全天' : Tools.fmtTime(created),
                isFirst: index == 1,
                isLast: false,
              );
            },
          ),
        );
      }

      final entries = _buildEntries(scheme, notes, healthItems);
      return MyAutoLoadMore(
        hasMore: false,
        onLoadMore: _db.loadMoreDayNotes,
        child: ListView.builder(
          controller: _scrollController,
          padding: const EdgeInsets.fromLTRB(0, 6, 16, 12),
          // 顶部：AI 总结卡片；末尾：随机语录，随列表一起滚动
          itemCount: entries.length + 2,
          itemBuilder: (context, index) {
            if (index == 0) return _aiSummaryCard(scheme);
            if (index == entries.length + 1) {
              return const MyQuoteFooter(
                padding: EdgeInsets.fromLTRB(62, 18, 20, 8),
              );
            }
            final entry = entries[index - 1];
            return GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: entry.onTap,
              child: MyTimelineTile(
                entry.child,
                timeLabel: entry.timeLabel,
                tag: entry.tag,
                tagIcon: entry.icon,
                tagColor: entry.color,
                isFirst: index == 1,
                isLast: index == entries.length,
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

  Widget _addTimeChip() {
    final scheme = Theme.of(context).colorScheme;
    final accent = _accent(context);
    final custom = _manualAddTime != null;
    return GestureDetector(
      onTap: _pickAddTime,
      behavior: HitTestBehavior.opaque,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 13),
        decoration: BoxDecoration(
          color: glassFill(context),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color:
                custom ? accent.withValues(alpha: 0.55) : glassStroke(context),
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.schedule_rounded,
              size: 13,
              color: custom ? accent : scheme.tertiary,
            ),
            const SizedBox(width: 3),
            Text(
              _addTimeLabel(),
              style: TextStyle(
                fontSize: 11.5,
                height: 1.2,
                fontWeight: FontWeight.w600,
                fontFeatures: const [FontFeature.tabularFigures()],
                color: custom ? scheme.inversePrimary : scheme.tertiary,
              ),
            ),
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
            _addTimeChip(),
            const SizedBox(width: 6),
            Expanded(
              child: MyInputTextField(
                controller: _controller,
                focusNode: _focusNode,
                hintText: hint,
              ),
            ),
            const SizedBox(width: 6),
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

class _TimelineEntry {
  final DateTime? time;
  final String timeLabel;
  final String tag;
  final IconData icon;
  final Color color;
  final Widget child;
  final VoidCallback onTap;
  final int order;
  const _TimelineEntry({
    required this.time,
    required this.timeLabel,
    required this.tag,
    required this.icon,
    required this.color,
    required this.child,
    required this.onTap,
    required this.order,
  });
}

class _HealthEntry {
  final String tag;
  final String text;
  final String note;
  final IconData icon;
  final Color color;
  final DateTime? time;
  const _HealthEntry({
    required this.tag,
    required this.text,
    this.note = '',
    required this.icon,
    required this.color,
    this.time,
  });
}

/// 添加日记时手动选择日期和时间的玻璃底部弹窗。
class _AddTimeSheet extends StatefulWidget {
  const _AddTimeSheet({required this.initial});

  final DateTime initial;

  @override
  State<_AddTimeSheet> createState() => _AddTimeSheetState();
}

class _AddTimeSheetState extends State<_AddTimeSheet> {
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
      helpText: '选择添加日期',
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
      helpText: '选择添加时间',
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
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final accent =
        isDark ? Colors.lightGreen.shade300 : Colors.lightGreen.shade700;
    final onAccent = isDark ? const Color(0xFF1B260F) : Colors.white;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          '选择添加时间',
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
              child: _AddTimeField(
                label: '日期',
                value: _dateLabel(),
                icon: Icons.calendar_today_rounded,
                onTap: _pickDate,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: _AddTimeField(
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

class _AddTimeField extends StatelessWidget {
  const _AddTimeField({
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
    final accent = Theme.of(context).brightness == Brightness.dark
        ? Colors.lightGreen.shade300
        : Colors.lightGreen.shade700;
    return GestureDetector(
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
    );
  }
}
