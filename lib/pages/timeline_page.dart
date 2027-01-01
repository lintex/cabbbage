import 'dart:ui' show ImageFilter;

import 'package:cabbbage/components/my_calendar_bar.dart';
import 'package:cabbbage/components/my_auto_load_more.dart';
import 'package:cabbbage/components/my_card_content.dart';
import 'package:cabbbage/components/my_circle_tool_button.dart';
import 'package:cabbbage/components/my_input_textfield.dart';
import 'package:cabbbage/components/my_quote_footer.dart';
import 'package:cabbbage/components/my_timeline_tile.dart';
import 'package:cabbbage/controllers/drink_controller.dart';
import 'package:cabbbage/controllers/health_controller.dart';
import 'package:cabbbage/controllers/race_record_controller.dart';
import 'package:cabbbage/controllers/sex_life_controller.dart';
import 'package:cabbbage/models/database.dart';
import 'package:cabbbage/models/drink_models.dart';
import 'package:cabbbage/models/health_models.dart';
import 'package:cabbbage/models/note.dart';
import 'package:cabbbage/models/race_record.dart';
import 'package:cabbbage/models/sex_life_models.dart';
import 'package:cabbbage/services/ai_summary_service.dart';
import 'package:cabbbage/services/cloud/cloud_api.dart';
import 'package:cabbbage/tools/diary_input_parser.dart';
import 'package:cabbbage/tools/tools.dart';
import 'package:cabbbage/theme/app_colors.dart';
import 'package:cabbbage/theme/glass.dart';
import 'package:flutter/material.dart';
import 'package:cabbbage/components/my_app_bar.dart';
import 'package:get/get.dart';

class TimelinePage extends StatefulWidget {
  const TimelinePage({super.key, this.embedded = false, this.onMenu});

  /// 是否嵌在主页容器内：嵌入时导航栏左侧显示菜单键而不是返回键
  final bool embedded;

  /// 嵌入时的菜单键回调（打开容器抽屉）
  final VoidCallback? onMenu;

  @override
  State<TimelinePage> createState() => _TimelinePageState();
}

class _TimelinePageState extends State<TimelinePage> {
  late final Database _db;
  late final AiSummaryService _aiSummaryService;
  final HealthController _health = Get.find<HealthController>();
  late final SexLifeController _sex;
  late final DrinkController _drink;
  late final RaceRecordController _race;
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
    _sex = Get.isRegistered<SexLifeController>()
        ? Get.find<SexLifeController>()
        : Get.put(SexLifeController());
    _drink = Get.isRegistered<DrinkController>()
        ? Get.find<DrinkController>()
        : Get.put(DrinkController());
    _race = Get.isRegistered<RaceRecordController>()
        ? Get.find<RaceRecordController>()
        : Get.put(RaceRecordController());
    _selectedDay = Tools.dateOnly(DateTime.now());
    // 支持从全局搜索 / 别处带日期参数进入，直接定位到指定日期
    final initialDate = _parseInitialDate(Get.arguments);
    if (initialDate != null) _selectedDay = Tools.dateOnly(initialDate);
    _focusNode.addListener(_onFocusChanged);

    // 首次进入：加载今天的数据（倒序展示，最新一条在最上方）
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      await _db.setTimelineDay(_selectedDay);
      if (!mounted) return;
      await _scrollToTop(animate: false);
    });
  }

  DateTime? _parseInitialDate(dynamic arg) {
    if (arg is DateTime) return arg;
    if (arg is String) return DateTime.tryParse(arg);
    if (arg is Map && arg['date'] != null) {
      final v = arg['date'];
      if (v is DateTime) return v;
      if (v is String) return DateTime.tryParse(v);
    }
    return null;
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

  Color _accent(BuildContext context) => kAccentGreen.ink(context);

  /// 默认添加时间：今天用当前时刻；历史日期则补记在所选日期下的当前时分
  DateTime _defaultAddTime() {
    final now = DateTime.now();
    if (_isToday) return now;
    return DateTime(_selectedDay.year, _selectedDay.month, _selectedDay.day,
        now.hour, now.minute);
  }

  DateTime _effectiveAddTime() => _manualAddTime ?? _defaultAddTime();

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
    // 按行首时间格式拆成多条日记：没有时间前缀的内容使用当前添加时间
    final drafts = parseDiaryDrafts(content, _effectiveAddTime());
    if (drafts.isEmpty) {
      Get.snackbar('error', '内容为空！', duration: const Duration(seconds: 1));
      return;
    }
    final now = DateTime.now();
    final today = Tools.dateOnly(now);
    final targetDay = Tools.dateOnly(drafts.first.time);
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
    for (final draft in drafts) {
      await _db.addNote(draft.text, cabId: 10, createdTime: draft.time);
    }
    if (!mounted) return;
    _scrollToTop();
    final message = drafts.length > 1
        ? '已添加 ${drafts.length} 条日记'
        : (isToday
            ? '日记添加成功！'
            : '已补记到 ${Tools.fmtMD(Tools.fmtYMD(targetDay))}');
    Get.snackbar(
      'success',
      message,
      duration: const Duration(seconds: 1),
    );
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Scaffold(
      resizeToAvoidBottomInset: true,
      appBar: widget.embedded
          ? (GlassBar(
              title: const Text('日记', style: TextStyle(fontSize: 18)),
              leading: GlassMenuButton(onPressed: widget.onMenu),
            ) as PreferredSizeWidget)
          : const MyAppBar(title: '日记'),
      // 日历、日期标题都放进列表里随页面一起滚动，不再固定在顶部
      body: Column(
        children: [
          Expanded(child: _dayContent(scheme)),
          _bottomInput(),
        ],
      ),
    );
  }

  /// 顶部日期条（横向最近 14 天 + 选日期按钮），作为列表第一项随页面滚动。
  Widget _calendarItem() {
    final counts = <String, int>{..._db.dayCounts};
    _mergeHealthCounts(counts);
    return MyCalendarBar(
      selectedDate: _selectedDay,
      counts: counts,
      onChanged: _selectDay,
    );
  }

  /// 列表区域的磨砂底板：把壁纸的彩色光斑模糊并压淡，
  /// 日记正文仍然平铺无卡片，但底色更干净、文字更容易读。
  Widget _frostedList(BuildContext context, Widget child) {
    final dark = appIsDark(context);
    return ClipRRect(
      borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 14, sigmaY: 14),
        child: ColoredBox(
          color: dark
              ? const Color(0xFF11161C).withValues(alpha: 0.80)
              : Colors.white.withValues(alpha: 0.62),
          child: child,
        ),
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
            Semantics(
              button: true,
              label: '回到今天',
              excludeSemantics: true,
              child: Material(
                color: kAccentGreen.tint(context, lightAlpha: 0.12),
                shape: const StadiumBorder(),
                clipBehavior: Clip.antiAlias,
                child: InkWell(
                  onTap: _backToToday,
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(minHeight: 32),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 10, vertical: 6),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.today_rounded, size: 14, color: accent),
                          const SizedBox(width: 4),
                          Text(
                            '回今天',
                            style: TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w600,
                              color: accent,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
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

  /// 单条锻炼记录的日记文案，如「做了10个俯卧撑」
  String _exerciseLogText(ExerciseLog log) {
    final value = _trimNum(log.value);
    switch (log.type) {
      case ExerciseLog.typePushups:
        return '做了$value个俯卧撑';
      case ExerciseLog.typeSitups:
        return '做了$value个仰卧起坐';
      case ExerciseLog.typeSquats:
        return '做了$value个深蹲';
      case ExerciseLog.typeCurl:
        return '做了$value个哑铃弯举';
      case ExerciseLog.typeRun:
        return '跑了$value km';
      case ExerciseLog.typeRide:
        return '骑行了$value km';
    }
    return '已记录';
  }

  String _stars(int value) {
    final v = value.clamp(0, 5);
    return '${'★' * v}${'☆' * (5 - v)}';
  }

  String _md(DateTime d) => '${d.month}月${d.day}日';

  String _sexViewText(SexRecord s) {
    final methods = s.methods.join('、');
    return methods.isEmpty ? '已记录' : methods;
  }

  String _drinkViewText(DrinkRecord d) {
    final parts = <String>[];
    if (d.hosts.isNotEmpty) parts.add('主人 ${d.hosts.join('、')}');
    if (d.companions.isNotEmpty) parts.add('同喝 ${d.companions.join('、')}');
    final place = d.place.trim();
    if (place.isNotEmpty) parts.add(place);
    if (d.baijiuLiang > 0) {
      final brand = d.baijiuBrand.trim();
      parts.add('白酒 ${_trimNum(d.baijiuLiang)} 两${brand.isEmpty ? '' : '（$brand）'}');
    }
    if (d.beerBottles > 0) {
      final brand = d.beerBrand.trim();
      parts.add('啤酒 ${d.beerBottles} 瓶${brand.isEmpty ? '' : '（$brand）'}');
    }
    return parts.isEmpty ? '已记录' : parts.join(' · ');
  }

  String _drinkViewNote(DrinkRecord d) {
    final parts = <String>[];
    if (d.drunkenness > 0) parts.add('醉酒 ${_stars(d.drunkenness)}');
    if (d.cost > 0) parts.add('花费 ${_trimNum(d.cost)} 元');
    final note = d.note.trim();
    if (note.isNotEmpty) parts.add(note);
    return parts.join(' · ');
  }

  String _raceViewText(RaceRecord r) {
    final name = r.name.trim();
    final event = r.event.trim();
    if (name.isEmpty) return event.isEmpty ? '已记录' : event;
    return event.isEmpty ? name : '$name · $event';
  }

  String _raceViewNote(RaceRecord r) {
    final parts = <String>[];
    final location = '${r.province.trim()}${r.city.trim()}';
    if (location.isNotEmpty) parts.add(location);
    final finish = r.finishTime.trim();
    if (finish.isNotEmpty) parts.add('成绩 $finish');
    if (r.rank != null) {
      parts.add(r.finishers == null
          ? '排名 ${r.rank}'
          : '排名 ${r.rank} / ${r.finishers}');
    }
    final percent = r.finishPercentText;
    if (percent != '--') parts.add('完赛比例 $percent');
    final note = r.note.trim();
    if (note.isNotEmpty) parts.add(note);
    return parts.join(' · ');
  }

  /// 所选日期的全部记录：健康（体重 / 锻炼 / 饮食）、性生活、经期、喝酒、参赛。
  /// 页面上的任何新增或修改都会在下一次构建时直接反映到时间线中。
  List<_HealthEntry> _healthItems(String date) {
    final items = <_HealthEntry>[];
    final weight = _health.weightOf(date);
    if (weight != null) {
      items.add(_HealthEntry(
        tag: '体重',
        text: '${weight.value.toStringAsFixed(2)} 斤',
        icon: Icons.monitor_weight_outlined,
        color: kAccentGreen.ink(context),
        time: weight.recordedAt,
        route: '/health',
      ));
    }
    final exercise = _health.exerciseOf(date);
    if (exercise != null) {
      // 每条单项锻炼分别显示（如「做了10个俯卧撑」「做了20个仰卧起坐」），
      // 备注挂在最新一条上，旧记录没有 logs 时按当天各项总数补出。
      final logs = List<ExerciseLog>.from(exercise.effectiveLogs);
      logs.sort((a, b) {
        final at = a.time;
        final bt = b.time;
        if (at == null && bt == null) return 0;
        if (at == null) return -1;
        if (bt == null) return 1;
        return at.compareTo(bt);
      });
      for (var i = 0; i < logs.length; i++) {
        final log = logs[i];
        final isLatest = i == logs.length - 1;
        items.add(_HealthEntry(
          tag: '锻炼',
          text: _exerciseLogText(log),
          note: isLatest ? exercise.note.trim() : '',
          icon: Icons.fitness_center_rounded,
          color: kAccentOrange.ink(context),
          time: log.time,
          route: '/health',
        ));
      }
    }
    final diet = _health.dietOf(date);
    if (diet != null) {
      // 三餐拆成三条，分别落在时间线「早上 / 中午 / 晚上」分段标记后面
      final day = DateTime.tryParse(date) ?? _selectedDay;
      void addMeal({
        required String label,
        required int satiety,
        required String food,
        required int kcal,
        required bool recorded,
        required int hour,
        required IconData icon,
      }) {
        if (!recorded) return;
        final trimmed = food.trim();
        final buf = StringBuffer('$label$satiety分饱');
        if (trimmed.isNotEmpty) buf.write('，吃了$trimmed');
        if (kcal > 0) buf.write(' · $kcal kcal');
        items.add(_HealthEntry(
          tag: '饮食',
          text: buf.toString(),
          icon: icon,
          color: kAccentAmber.ink(context),
          time: DateTime(day.year, day.month, day.day, hour),
          route: '/health',
        ));
      }

      addMeal(
        label: '早上',
        satiety: diet.breakfast,
        food: diet.breakfastFood,
        kcal: diet.breakfastKcal,
        recorded: diet.hasBreakfastMeal,
        hour: 8,
        icon: Icons.free_breakfast_rounded,
      );
      addMeal(
        label: '中午',
        satiety: diet.lunch,
        food: diet.lunchFood,
        kcal: diet.lunchKcal,
        recorded: diet.hasLunchMeal,
        hour: 12,
        icon: Icons.lunch_dining_rounded,
      );
      addMeal(
        label: '晚上',
        satiety: diet.dinner,
        food: diet.dinnerFood,
        kcal: diet.dinnerKcal,
        recorded: diet.hasDinnerMeal,
        hour: 18,
        icon: Icons.dinner_dining_rounded,
      );
    }

    for (final s in _sex.records) {
      if (s.dateKey != date) continue;
      items.add(_HealthEntry(
        tag: '性生活',
        text: _sexViewText(s),
        note: '硬度 ${_stars(s.hardness)} · 愉悦 ${_stars(s.pleasure)}',
        icon: Icons.favorite_rounded,
        color: kAccentPink.ink(context),
        time: s.dateTime,
        route: '/sexlife',
      ));
    }

    for (final p in _sex.periods) {
      final start = p.startDate;
      var end = p.endDate.isEmpty ? start : p.endDate;
      if (end.compareTo(start) < 0) end = start;
      if (date.compareTo(start) < 0 || date.compareTo(end) > 0) continue;
      final sd = DateTime.tryParse(start.length >= 10 ? start.substring(0, 10) : start);
      final ed = DateTime.tryParse(end.length >= 10 ? end.substring(0, 10) : end);
      final day = DateTime.tryParse(date);
      var index = 1;
      if (sd != null && day != null) {
        index = DateTime(day.year, day.month, day.day)
                .difference(DateTime(sd.year, sd.month, sd.day))
                .inDays +
            1;
      }
      final range = sd != null && ed != null
          ? '${_md(sd)} — ${_md(ed)}'
          : '$start — $end';
      items.add(_HealthEntry(
        tag: '经期',
        text: '经期第 $index 天',
        note: range,
        icon: Icons.water_drop_rounded,
        color: kAccentRed.ink(context),
        route: '/sexlife',
      ));
    }

    for (final d in _drink.records) {
      if (d.date != date) continue;
      items.add(_HealthEntry(
        tag: '喝酒',
        text: _drinkViewText(d),
        note: _drinkViewNote(d),
        icon: Icons.local_bar_rounded,
        color: kAccentAmber.ink(context),
        time: d.dateTime,
        route: '/drink',
      ));
    }

    for (final r in _race.records) {
      if (r.date != date) continue;
      items.add(_HealthEntry(
        tag: '参赛',
        text: _raceViewText(r),
        note: _raceViewNote(r),
        icon: Icons.emoji_events_rounded,
        color: kAccentOrange.ink(context),
        route: '/raceRecords',
      ));
    }
    return items;
  }

  /// 日期条圆点计数纳入所有记录（健康 / 性生活 / 经期 / 喝酒 / 参赛），
  /// 避免只有这些记录、没有日记文本的日期没有圆点。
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
    for (final s in _sex.records) {
      add(s.dateKey);
    }
    for (final p in _sex.periods) {
      DateTime? cur = DateTime.tryParse(
          p.startDate.length >= 10 ? p.startDate.substring(0, 10) : p.startDate);
      final endStr = p.endDate.isEmpty ? p.startDate : p.endDate;
      final DateTime? end = DateTime.tryParse(
          endStr.length >= 10 ? endStr.substring(0, 10) : endStr);
      if (cur == null || end == null || end.isBefore(cur)) {
        add(p.startDate);
        continue;
      }
      var guard = 0;
      while (!cur!.isAfter(end) && guard < 400) {
        add(Tools.fmtYMD(cur));
        cur = cur.add(const Duration(days: 1));
        guard++;
      }
    }
    for (final d in _drink.records) {
      add(d.date);
    }
    for (final r in _race.records) {
      add(r.date);
    }
  }

  /// 笔记类记录在日记时间线中的标签、图标与配色：
  /// 日记分类（cabId = 10）显示「日记」，待办（cabId = 0/1）显示「待办」，其余显示「笔记」。
  ({String tag, IconData icon, Color color}) _noteTag(Note note) {
    if (note.cabId == 10) {
      return (
        tag: '日记',
        icon: Icons.edit_note_rounded,
        color: _accent(context),
      );
    }
    if (note.cabId == 0 || note.cabId == 1) {
      return (
        tag: '待办',
        icon: Icons.check_box_outlined,
        color: kAccentBlue.ink(context),
      );
    }
    return (
      tag: '笔记',
      icon: Icons.article_outlined,
      color: kAccentPurple.ink(context),
    );
  }

  List<_TimelineEntry> _buildEntries(
    ColorScheme scheme,
    List<Note> notes,
    List<_HealthEntry> healthItems,
  ) {
    var order = 0;
    final entries = <_TimelineEntry>[];

    for (final note in notes) {
      final created = note.createdTime;
      final tagInfo = _noteTag(note);
      entries.add(_TimelineEntry(
        time: created,
        timeLabel: created == null ? '全天' : Tools.fmtTime(created),
        tag: tagInfo.tag,
        icon: tagInfo.icon,
        color: tagInfo.color,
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
        onTap: () => Get.toNamed(item.route),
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
    final tagInfo = _noteTag(note);
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () => Get.toNamed('/editNote', arguments: note),
      child: MyTimelineTile(
        MyCardContent(note: note, textCollapsed: false),
        timeLabel: timeLabel,
        tag: tagInfo.tag,
        tagIcon: tagInfo.icon,
        tagColor: tagInfo.color,
        isFirst: isFirst,
        isLast: isLast,
      ),
    );
  }

  /// 将某一天的全部笔记 + 健康记录拼成送给 AI 的纯文本
  String _buildSummaryContent(
      List<Note> notes, List<_HealthEntry> healthItems) {
    final lines = <String>[];
    for (final note in notes) {
      final text = note.text.trim();
      if (text.isEmpty) continue;
      final t = note.createdTime;
      final time = t == null ? '全天' : Tools.fmtTime(t);
      final tag = _noteTag(note).tag;
      lines.add('$time $tag：$text');
    }
    for (final item in healthItems) {
      final t = item.time;
      final time = t == null ? '全天' : Tools.fmtTime(t);
      final note = item.note.trim();
      lines.add(
          '$time ${item.tag}：${item.text}${note.isEmpty ? '' : '（$note）'}');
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
    final hasSummary = (_aiSummary ?? '').isNotEmpty;
    final error = _aiSummaryError;
    final errorColor = appDanger(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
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
                  IconButton(
                    onPressed:
                        _summaryContent.isEmpty ? null : _generateSummary,
                    tooltip: '重新生成今日总结',
                    visualDensity: VisualDensity.compact,
                    padding: EdgeInsets.zero,
                    constraints:
                        const BoxConstraints.tightFor(width: 36, height: 36),
                    iconSize: 19,
                    color: accent,
                    icon: const Icon(Icons.refresh_rounded),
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
                    TextButton(
                      onPressed: () => Get.toNamed('/cloud'),
                      style: TextButton.styleFrom(
                        foregroundColor: accent,
                        minimumSize: const Size(48, 36),
                        padding: const EdgeInsets.symmetric(horizontal: 8),
                        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        textStyle: const TextStyle(
                            fontSize: 12, fontWeight: FontWeight.w700),
                      ),
                      child: const Text('去登录'),
                    ),
                ],
              ),
          ],
        ),
      ),
    );
  }

  /// 当前日期已经到达的时间段标记（晚上 18:00 / 中午 12:00 / 早上 8:00，按时间倒序）。
  /// 只有当前时刻已经到达对应时间点才显示；历史日期三个都会显示，未来日期不显示。
  List<_PeriodMarker> _activePeriodMarkers() {
    final now = DateTime.now();
    final day = _selectedDay;
    final defs = <({int hour, String label, IconData icon, AppAccent accent})>[
      (
        hour: _eveningStartHour,
        label: '晚上',
        icon: Icons.nights_stay_rounded,
        accent: kAccentPurple
      ),
      (
        hour: _noonStartHour,
        label: '中午',
        icon: Icons.light_mode_rounded,
        accent: kAccentOrange
      ),
      (
        hour: _morningStartHour,
        label: '早上',
        icon: Icons.wb_sunny_outlined,
        accent: kAccentAmber
      ),
    ];
    final markers = <_PeriodMarker>[];
    for (final d in defs) {
      final at = DateTime(day.year, day.month, day.day, d.hour);
      if (!at.isAfter(now)) {
        markers.add(_PeriodMarker(
          label: d.label,
          icon: d.icon,
          accent: d.accent,
          at: at,
        ));
      }
    }
    return markers;
  }

  /// 把时间段标记当作「分段标题」插进倒序列表：
  /// 晚上为 18:00 起、中午为 12:00 起、早上为 12:00 之前；
  /// 每个标记都排在它那一段第一条记录的上方（如 12:00 的午餐归在「中午」下面，
  /// 09:59、08:30 的上午记录归在「早上」下面），没有记录的分段只保留标记本身。
  List<Object> _mergeMarkerItems(
    List<_TimelineEntry> entries,
    List<_PeriodMarker> markers,
  ) {
    final active = {for (final m in markers) m.label: m};
    final sections = <String, List<_TimelineEntry>>{
      '晚上': <_TimelineEntry>[],
      '中午': <_TimelineEntry>[],
      '早上': <_TimelineEntry>[],
    };
    final untimed = <_TimelineEntry>[];
    for (final e in entries) {
      final t = e.time;
      if (t == null) {
        untimed.add(e);
      } else if (t.hour >= _eveningStartHour) {
        sections['晚上']!.add(e);
      } else if (t.hour >= _noonStartHour) {
        sections['中午']!.add(e);
      } else {
        sections['早上']!.add(e);
      }
    }
    final items = <Object>[];
    for (final label in const ['晚上', '中午', '早上']) {
      final marker = active[label];
      if (marker != null) items.add(marker);
      items.addAll(sections[label]!);
    }
    // 没有时间或时间早于早上分段的记录排在最后
    items.addAll(untimed);
    return items;
  }

  // 时间段起点：晚上 18:00、中午 12:00、早上 8:00
  static const int _eveningStartHour = 18;
  static const int _noonStartHour = 12;
  static const int _morningStartHour = 8;

  Widget _periodMarkerRow(_PeriodMarker marker) {
    final color = marker.accent.ink(context);
    final line = appLine(context);
    // 横向分隔线：用分段强调色的极淡版本，只起分隔作用，不抢正文
    final horizontalLine = color.withValues(
      alpha: appIsDark(context) ? 0.22 : 0.16,
    );
    return SizedBox(
      height: 32,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(
            width: 44,
            child: Center(
              child: Padding(
                padding: const EdgeInsets.only(right: 7),
                child: Text(
                  marker.label,
                  textAlign: TextAlign.right,
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w700,
                    color: color,
                  ),
                ),
              ),
            ),
          ),
          SizedBox(
            width: 14,
            child: Column(
              children: [
                Expanded(child: Container(width: 1.2, color: line)),
                Container(
                  width: 18,
                  height: 18,
                  decoration: BoxDecoration(
                    color: marker.accent.tint(context,
                        lightAlpha: 0.18, darkAlpha: 0.28),
                    shape: BoxShape.circle,
                  ),
                  child: Icon(marker.icon, size: 11, color: color),
                ),
                Expanded(child: Container(width: 1.2, color: line)),
              ],
            ),
          ),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.only(left: 4),
              child: Center(
                child: Container(
                  height: 1,
                  color: horizontalLine,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _dayContent(ColorScheme scheme) {
    return Obx(() {
      final notes = _db.dayNotes;
      final hasMore = _db.hasMoreDayNotes;
      final healthItems = _healthItems(_dateStr);
      _scheduleSummarySync(notes, healthItems);

      // 列表头部（随页面滚动）：0 日历条、1 日期标题、2 AI 总结卡片
      const headerCount = 3;

      // 还有更早的笔记未加载完时，先按页展示笔记并继续加载，避免健康条目插入导致跳动
      if (hasMore) {
        return _frostedList(
          context,
          MyAutoLoadMore(
            hasMore: true,
            onLoadMore: _db.loadMoreDayNotes,
            child: ListView.builder(
              controller: _scrollController,
              padding: const EdgeInsets.only(top: 4, bottom: 12),
              itemCount: headerCount + notes.length + 1,
              itemBuilder: (context, index) {
                if (index == 0) return _calendarItem();
                if (index == 1) return _dayHeader(scheme);
                if (index == 2) return _aiSummaryCard(scheme);
                if (index == headerCount + notes.length) {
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
                final note = notes[index - headerCount];
                final created = note.createdTime;
                return Padding(
                  padding: const EdgeInsets.only(right: 16),
                  child: _noteTile(
                    note: note,
                    timeLabel: created == null ? '全天' : Tools.fmtTime(created),
                    isFirst: index == headerCount,
                    isLast: false,
                  ),
                );
              },
            ),
          ),
        );
      }

      final entries = _buildEntries(scheme, notes, healthItems);
      final markers = _activePeriodMarkers();
      final displayItems = _mergeMarkerItems(entries, markers);
      final showEmpty = entries.isEmpty;
      final emptyIndex =
          showEmpty ? headerCount + displayItems.length : null;
      final footerIndex =
          headerCount + displayItems.length + (showEmpty ? 1 : 0);
      return _frostedList(
        context,
        MyAutoLoadMore(
          hasMore: false,
          onLoadMore: _db.loadMoreDayNotes,
          child: ListView.builder(
            controller: _scrollController,
            padding: const EdgeInsets.only(top: 4, bottom: 12),
            // 顶部：日历条、日期标题、AI 总结卡片；中间：时间段标记与记录条目；末尾：随机语录
            itemCount: footerIndex + 1,
            itemBuilder: (context, index) {
              if (index == 0) return _calendarItem();
              if (index == 1) return _dayHeader(scheme);
              if (index == 2) return _aiSummaryCard(scheme);
              if (index == footerIndex) {
                return const MyQuoteFooter(
                  padding: EdgeInsets.fromLTRB(62, 18, 20, 8),
                );
              }
              if (emptyIndex != null && index == emptyIndex) {
                return Padding(
                  padding: const EdgeInsets.only(top: 6, bottom: 10),
                  child: _emptyState(scheme),
                );
              }
              final displayIndex = index - headerCount;
              final item = displayItems[displayIndex];
              if (item is _PeriodMarker) return _periodMarkerRow(item);
              final entry = item as _TimelineEntry;
              return Padding(
                padding: const EdgeInsets.only(right: 16),
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: entry.onTap,
                  child: MyTimelineTile(
                    entry.child,
                    timeLabel: entry.timeLabel,
                    tag: entry.tag,
                    tagIcon: entry.icon,
                    tagColor: entry.color,
                    isFirst: index == headerCount,
                    isLast: displayIndex == displayItems.length - 1,
                  ),
                ),
              );
            },
          ),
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

  /// 输入框内左上角的添加时间：纯文本只显示小时分钟，点击可修改
  Widget _addTimeHeader() {
    final scheme = Theme.of(context).colorScheme;
    final accent = _accent(context);
    final custom = _manualAddTime != null;
    return Align(
      alignment: Alignment.centerLeft,
      child: GestureDetector(
        onTap: _pickAddTime,
        behavior: HitTestBehavior.opaque,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(15, 8, 15, 0),
          child: Text(
            Tools.fmtTime(_effectiveAddTime()),
            style: TextStyle(
              fontSize: 11.5,
              height: 1.2,
              fontWeight: FontWeight.w600,
              fontFeatures: const [FontFeature.tabularFigures()],
              color: custom ? accent : scheme.tertiary,
            ),
          ),
        ),
      ),
    );
  }

  Widget _bottomInput() {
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
                header: _addTimeHeader(),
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

/// 时间线上的时间段标记（早上 8:00 / 中午 12:00 / 晚上 18:00）。
class _PeriodMarker {
  const _PeriodMarker({
    required this.label,
    required this.icon,
    required this.accent,
    required this.at,
  });

  final String label;
  final IconData icon;
  final AppAccent accent;
  final DateTime at;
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
  final String route;
  const _HealthEntry({
    required this.tag,
    required this.text,
    this.note = '',
    required this.icon,
    required this.color,
    this.time,
    this.route = '/health',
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
    final accent = kAccentGreen.ink(context);
    final onAccent = kAccentGreen.on(context);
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
    final accent = kAccentGreen.ink(context);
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
