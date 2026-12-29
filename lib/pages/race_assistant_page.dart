import 'package:cabbbage/components/my_quote_footer.dart';
import 'package:cabbbage/controllers/race_extra_controller.dart';
import 'package:cabbbage/models/database.dart';
import 'package:cabbbage/models/marathon.dart';
import 'package:cabbbage/models/race_extra.dart';
import 'package:cabbbage/pages/raceAssistantPage/race_style.dart';
import 'package:cabbbage/theme/app_colors.dart';
import 'package:cabbbage/tools/tools.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:cabbbage/theme/glass.dart';

/// 马拉松比赛助手：
/// 列表 / 日历双视图、下一场比赛概览、三组折叠（已确定 / 未确定 / 已过期）、
/// 11 种比赛状态、抽签倒计时提示；点击赛事卡片进入赛事详情页。
class RaceAssistantPage extends StatefulWidget {
  const RaceAssistantPage({super.key});

  @override
  State<RaceAssistantPage> createState() => _RaceAssistantPageState();
}

class _RaceAssistantPageState extends State<RaceAssistantPage> {
  late final Database db;
  final RaceExtraController extraCtrl = Get.find<RaceExtraController>();

  bool _calendar = false;
  bool _scrollCalendarOnBuild = false;
  final GlobalKey _currentMonthKey = GlobalKey();
  bool _normalExpanded = true;
  bool _uncertainExpanded = true;
  bool _expiredExpanded = false;

  // 列表视图分页：首屏先展示 _racePageSize 条赛事，滚到底部自动追加下一页
  static const int _racePageSize = 20;
  int _visibleRaceCount = _racePageSize;
  int _displayedRaceCount = 0;
  final ScrollController _listScrollController = ScrollController();

  @override
  void initState() {
    super.initState();
    db = Get.find<Database>();
    db.fetchMarathons();
    _listScrollController.addListener(_onListScroll);
  }

  @override
  void dispose() {
    _listScrollController.removeListener(_onListScroll);
    _listScrollController.dispose();
    super.dispose();
  }

  // 列表视图滚动到底部附近时追加下一批赛事
  void _onListScroll() {
    if (_calendar || !_listScrollController.hasClients) return;
    if (_visibleRaceCount >= _displayedRaceCount) return;
    final pos = _listScrollController.position;
    if (pos.maxScrollExtent <= 0) return;
    if (pos.pixels >= pos.maxScrollExtent - 240) {
      setState(() => _visibleRaceCount += _racePageSize);
    }
  }

  Future<void> _openEdit([Marathon? m, String? date]) async {
    await Get.toNamed('/raceEdit', arguments: {
      'marathon': m,
      'extra': m == null ? null : extraCtrl.effectiveExtra(m),
      'date': date,
    });
  }

  Future<void> _openDetail(Marathon m) async {
    await Get.toNamed('/raceDetail', arguments: m);
  }

  String _ymd(DateTime d) =>
      '${d.year}-${Tools.pad2(d.month)}-${Tools.pad2(d.day)}';

  Marathon? _nextRace(List<Marathon> normal, DateTime now) {
    Marathon? next;
    DateTime? nextTime;
    for (final m in normal) {
      final t = m.time;
      if (t == null || t.isBefore(now)) continue;
      if (nextTime == null || t.isBefore(nextTime)) {
        next = m;
        nextTime = t;
      }
    }
    return next;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: GlassBar(
        title: const Text('马拉松比赛助手', style: TextStyle(fontSize: 18)),
        centerTitle: true,
        leading: const GlassBackButton(),
      ),
      body: Column(
        children: [
          _buildTopBar(context),
          Expanded(
            child: Obx(() {
              final all = db.rawMarathons.whereType<Marathon>().toList();
              all.sort((a, b) {
                final at = a.time ?? DateTime(2100);
                final bt = b.time ?? DateTime(2100);
                return at.compareTo(bt);
              });
              if (all.isEmpty) return _buildEmpty(context);
              if (_calendar) return _buildCalendar(all);

              final now = DateTime.now();
              final normal = <Marathon>[];
              final uncertain = <Marathon>[];
              final expired = <Marathon>[];
              for (final m in all) {
                final t = m.time;
                if (t != null && t.isBefore(now)) {
                  expired.add(m);
                } else if (isUncertainRaceStatus(extraCtrl.statusOf(m))) {
                  uncertain.add(m);
                } else {
                  normal.add(m);
                }
              }

              // 列表分页切片：按 已确定 → 未确定 → 已过期 依次分配展示条数，
              // 折叠的分组不占条数；滚动到底部由 _onListScroll 追加下一批。
              var remaining = _visibleRaceCount;
              List<Marathon> takeShown(List<Marathon> list, bool expanded) {
                if (!expanded || remaining <= 0) return const <Marathon>[];
                final count = list.length < remaining ? list.length : remaining;
                remaining -= count;
                return list.sublist(0, count);
              }

              final shownNormal = takeShown(normal, _normalExpanded);
              final shownUncertain = takeShown(uncertain, _uncertainExpanded);
              final shownExpired = takeShown(expired, _expiredExpanded);
              _displayedRaceCount =
                  (_normalExpanded ? normal.length : 0) +
                      (_uncertainExpanded ? uncertain.length : 0) +
                      (_expiredExpanded ? expired.length : 0);
              final hasMoreRaces = _visibleRaceCount < _displayedRaceCount;

              return ListView(
                controller: _listScrollController,
                padding: const EdgeInsets.only(bottom: 40),
                children: [
                  _heroCard(context, _nextRace(normal, now)),
                  _sectionHeader(
                    '已确定比赛',
                    normal.length,
                    kRaceGreen,
                    _normalExpanded,
                    () => setState(() => _normalExpanded = !_normalExpanded),
                  ),
                  if (_normalExpanded)
                    if (normal.isEmpty)
                      _emptyHint('暂无已确定的比赛')
                    else
                      ...shownNormal.map(_raceTile),
                  _sectionHeader(
                    '未确定比赛',
                    uncertain.length,
                    kRaceYellow,
                    _uncertainExpanded,
                    () => setState(
                        () => _uncertainExpanded = !_uncertainExpanded),
                  ),
                  if (_uncertainExpanded)
                    if (uncertain.isEmpty)
                      _emptyHint('暂无未确定的比赛')
                    else
                      ...shownUncertain.map(_raceTile),
                  _sectionHeader(
                    '已过期比赛',
                    expired.length,
                    kRaceGrey,
                    _expiredExpanded,
                    () => setState(() => _expiredExpanded = !_expiredExpanded),
                  ),
                  if (_expiredExpanded)
                    if (expired.isEmpty)
                      _emptyHint('暂无已过期的比赛')
                    else
                      ...shownExpired.map(_raceTile),
                  // 还有未展示的赛事时给出提示，滚动到底部会自动加载
                  if (hasMoreRaces)
                    Padding(
                      padding: const EdgeInsets.only(top: 18),
                      child: Center(
                        child: Text(
                          '上滑加载更多…',
                          style: TextStyle(fontSize: 12, color: raceSub(context)),
                        ),
                      ),
                    ),
                  // 随机语录：列表最后一项，随页面滚动
                  const MyQuoteFooter(),
                ],
              );
            }),
          ),
        ],
      ),
    );
  }

  // ---------------------------------------------------------------- 顶部操作条

  Widget _buildTopBar(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(18, 4, 18, 4),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(3),
            decoration: BoxDecoration(
              color: glassFill(context),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: glassStroke(context)),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                _viewTab(
                  context,
                  icon: Icons.view_list_rounded,
                  label: '列表',
                  selected: !_calendar,
                  onTap: () => setState(() => _calendar = false),
                ),
                _viewTab(
                  context,
                  icon: Icons.calendar_month_rounded,
                  label: '日历',
                  selected: _calendar,
                  onTap: () {
                    if (!_calendar) _scrollCalendarOnBuild = true;
                    setState(() => _calendar = true);
                  },
                ),
              ],
            ),
          ),
          const Spacer(),
          Semantics(
            button: true,
            label: '添加比赛',
            excludeSemantics: true,
            child: Material(
              color: kRaceAccent.fill(context),
              borderRadius: BorderRadius.circular(11),
              clipBehavior: Clip.antiAlias,
              child: InkWell(
                onTap: () => _openEdit(),
                child: Padding(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.add_rounded,
                          size: 17, color: kRaceAccent.on(context)),
                      const SizedBox(width: 2),
                      Text(
                        '添加比赛',
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                          color: kRaceAccent.on(context),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _viewTab(
    BuildContext context, {
    required IconData icon,
    required String label,
    required bool selected,
    required VoidCallback onTap,
  }) {
    return Semantics(
      button: true,
      selected: selected,
      label: label,
      excludeSemantics: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          decoration: BoxDecoration(
            color:
                selected ? kRaceAccent.fill(context) : Colors.transparent,
            borderRadius: BorderRadius.circular(9),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                icon,
                size: 15,
                color: selected ? kRaceAccent.on(context) : raceSub(context),
              ),
              const SizedBox(width: 4),
              Text(
                label,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                  color: selected ? kRaceAccent.on(context) : raceInk(context),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // ---------------------------------------------------------------- 空状态

  Widget _buildEmpty(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 32),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              width: 76,
              height: 76,
              decoration: BoxDecoration(
                color: raceTint(context, kRaceAccent),
                shape: BoxShape.circle,
              ),
              child: Icon(Icons.flag_rounded,
                  size: 36, color: kRaceAccent.ink(context)),
            ),
            const SizedBox(height: 14),
            Text(
              '还没有比赛日程',
              style: TextStyle(
                fontSize: 15.5,
                fontWeight: FontWeight.w700,
                color: raceInk(context),
              ),
            ),
            const SizedBox(height: 6),
            Text(
              '记录想跑的比赛，倒计时会显示在这里',
              style: TextStyle(fontSize: 12, color: raceSub(context)),
            ),
            const SizedBox(height: 16),
            ElevatedButton.icon(
              style: ElevatedButton.styleFrom(
                backgroundColor: kRaceAccent.fill(context),
                foregroundColor: kRaceAccent.on(context),
                elevation: 0,
                padding:
                    const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              onPressed: () => _openEdit(),
              icon: const Icon(Icons.add_rounded, size: 18),
              label: const Text('添加第一场比赛'),
            ),
          ],
        ),
      ),
    );
  }

  // ---------------------------------------------------------------- 下一场比赛

  Widget _heroCard(BuildContext context, Marathon? next) {
    return Container(
      margin: const EdgeInsets.fromLTRB(18, 6, 18, 4),
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            kRaceAccent.tint(context, lightAlpha: 0.16, darkAlpha: 0.24),
            kRaceAccent.tint(context, lightAlpha: 0.05, darkAlpha: 0.10),
          ],
        ),
        borderRadius: BorderRadius.circular(16),
      ),
      child: next == null
          ? Row(
              children: [
                Icon(Icons.flag_outlined,
                    size: 17, color: kRaceAccent.ink(context)),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    '暂无已确定的下一场比赛',
                    style: TextStyle(fontSize: 12.5, color: raceSub(context)),
                  ),
                ),
              ],
            )
          : Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Icon(Icons.flag_rounded,
                              size: 13, color: kRaceAccent.ink(context)),
                          const SizedBox(width: 4),
                          Text(
                            '下一场比赛',
                            style: TextStyle(
                              fontSize: 10.5,
                              fontWeight: FontWeight.w700,
                              color: kRaceAccent.ink(context),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Text(
                        next.name,
                        style: TextStyle(
                          fontSize: 15.5,
                          fontWeight: FontWeight.w700,
                          color: raceInk(context),
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 4),
                      Text(
                        raceDateTimeText(next.time),
                        style:
                            TextStyle(fontSize: 11.5, color: raceSub(context)),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 10),
                _countdownBlock(context, raceCountdown(next.time), 30),
              ],
            ),
    );
  }

  Widget _countdownBlock(BuildContext context, RaceCountdown cd, double size) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        if (cd.label.isNotEmpty)
          Text(
            cd.label,
            style: TextStyle(fontSize: 10, color: raceSub(context)),
          ),
        const SizedBox(height: 2),
        Row(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.baseline,
          textBaseline: TextBaseline.alphabetic,
          children: [
            Text(
              cd.value,
              style: TextStyle(
                fontSize: size,
                fontWeight: FontWeight.w800,
                height: 1.0,
                color: cd.expired ? raceSub(context) : kRaceAccent.ink(context),
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
            if (cd.unit.isNotEmpty) ...[
              const SizedBox(width: 2),
              Text(
                cd.unit,
                style: TextStyle(fontSize: 10.5, color: raceSub(context)),
              ),
            ],
          ],
        ),
      ],
    );
  }

  // ---------------------------------------------------------------- 列表视图

  Widget _sectionHeader(
      String title, int count, AppAccent accent, bool expanded, VoidCallback onTap) {
    return Semantics(
      button: true,
      expanded: expanded,
      label: '$title，$count 场',
      excludeSemantics: true,
      child: GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(18, 18, 18, 4),
        child: Row(
          children: [
            Container(
              width: 4,
              height: 15,
              decoration: BoxDecoration(
                color: accent.base,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            const SizedBox(width: 8),
            Text(
              title,
              style: TextStyle(
                fontSize: 14.5,
                fontWeight: FontWeight.w700,
                color: raceInk(context),
              ),
            ),
            const SizedBox(width: 8),
            RacePill(text: '$count', accent: accent),
            const Spacer(),
            Icon(
              expanded ? Icons.expand_less_rounded : Icons.expand_more_rounded,
              size: 21,
              color: raceSub(context),
            ),
          ],
        ),
      ),
      ),
    );
  }

  Widget _emptyHint(String text) {
    return Container(
      margin: const EdgeInsets.fromLTRB(18, 4, 18, 0),
      padding: const EdgeInsets.symmetric(vertical: 13),
      decoration: BoxDecoration(
        color: glassFill(context),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Center(
        child: Text(
          text,
          style: TextStyle(fontSize: 12, color: raceSub(context)),
        ),
      ),
    );
  }

  Widget _raceTile(Marathon m) {
    final status = extraCtrl.statusOf(m);
    final ex = extraCtrl.effectiveExtra(m);
    final statusAccent = raceStatusAccent(status);
    final cd = raceCountdown(m.time);
    final lotteryHint = status == '待抽签' ? raceLotteryHint(ex) : '';
    final signupHint = raceSignupDeadlineHint(ex);
    final signupClosed = raceSignupClosed(ex);

    final locationParts = <String>[];
    if ((m.start ?? '').isNotEmpty) locationParts.add(m.start!);
    if ((m.finish ?? '').isNotEmpty) locationParts.add('→ ${m.finish}');
    final locationText = locationParts.join(' ');

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () => _openDetail(m),
      child: GlassPanel(
        margin: const EdgeInsets.fromLTRB(18, 8, 18, 0),
        padding: const EdgeInsets.fromLTRB(14, 13, 10, 12),
        borderRadius: 16,
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    m.name,
                    style: TextStyle(
                      fontSize: 15.5,
                      fontWeight: FontWeight.w700,
                      height: 1.25,
                      color: raceInk(context),
                    ),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 7),
                  Wrap(
                    spacing: 5,
                    runSpacing: 5,
                    children: [
                      RacePill(text: status, accent: statusAccent),
                      if (ex.events.isNotEmpty)
                        RacePill(text: ex.events, accent: kRaceAccent),
                      if (lotteryHint.isNotEmpty)
                        RacePill(
                          text: lotteryHint,
                          accent: statusAccent,
                          icon: Icons.hourglass_top_rounded,
                        ),
                      if (signupHint.isNotEmpty)
                        RacePill(
                          text: signupHint,
                          accent: signupClosed ? kRaceGrey : kRaceYellow,
                          icon: Icons.event_available_rounded,
                        ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  _infoLine(
                    context,
                    Icons.calendar_today_rounded,
                    raceDateTimeText(m.time),
                  ),
                  if (locationText.isNotEmpty)
                    _infoLine(context, Icons.place_outlined, locationText),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Padding(
              padding: const EdgeInsets.only(top: 2, right: 2),
              child: Column(
                children: [
                  _countdownBlock(context, cd, 26),
                  const SizedBox(height: 6),
                  Icon(
                    Icons.chevron_right_rounded,
                    size: 18,
                    color: raceSub(context).withValues(alpha: 0.55),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _infoLine(BuildContext context, IconData icon, String text) {
    return Padding(
      padding: const EdgeInsets.only(top: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(top: 1.5),
            child: Icon(icon, size: 13, color: raceSub(context)),
          ),
          const SizedBox(width: 4),
          Expanded(
            child: Text(
              text,
              style: TextStyle(
                fontSize: 11.5,
                color: raceSub(context),
                height: 1.35,
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ---------------------------------------------------------------- 日历视图

  Widget _buildCalendar(List<Marathon> all) {
    final now = DateTime.now();
    final currentMonth = DateTime(now.year, now.month, 1);
    var minMonth = currentMonth;
    var maxMonth = currentMonth;
    for (final m in all) {
      final t = m.time;
      if (t == null) continue;
      final month = DateTime(t.year, t.month, 1);
      if (month.isBefore(minMonth)) minMonth = month;
      if (month.isAfter(maxMonth)) maxMonth = month;
    }

    // 最多展示 60 个月，并保证窗口内一定包含当月（避免很早的比赛把当月挤出范围）
    var windowStart = minMonth;
    final earliestAllowed =
        DateTime(currentMonth.year, currentMonth.month - 36, 1);
    if (windowStart.isBefore(earliestAllowed)) windowStart = earliestAllowed;
    var windowEnd = maxMonth;
    final latestAllowed = DateTime(windowStart.year, windowStart.month + 59, 1);
    if (windowEnd.isAfter(latestAllowed)) windowEnd = latestAllowed;

    final months = <Widget>[];
    var cur = windowStart;
    while (!cur.isAfter(windowEnd)) {
      months.add(_calendarMonth(
        cur,
        all,
        key: cur == currentMonth ? _currentMonthKey : null,
      ));
      cur = DateTime(cur.year, cur.month + 1, 1);
    }

    // 进入日历视图后默认滚动到当月
    if (_scrollCalendarOnBuild) {
      _scrollCalendarOnBuild = false;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        _scrollToCurrentMonth();
      });
    }

    // 用 SingleChildScrollView 一次性构建全部月份：ListView 只会构建可视区附近的孩子，
    // 当月在靠下位置时拿不到 _currentMonthKey 的 context，ensureVisible 会静默失效。
    return SingleChildScrollView(
      padding: const EdgeInsets.only(top: 4, bottom: 40),
      child: Column(
        children: [
          ...months,
          // 随机语录：列表最后一项，随页面滚动
          const MyQuoteFooter(),
        ],
      ),
    );
  }

  void _scrollToCurrentMonth({int attempt = 0}) {
    if (!mounted || !_calendar) return;
    final ctx = _currentMonthKey.currentContext;
    if (ctx != null) {
      Scrollable.ensureVisible(
        ctx,
        alignment: 0,
        duration: Duration.zero,
        alignmentPolicy: ScrollPositionAlignmentPolicy.explicit,
      );
      return;
    }
    // 当月卡片尚未挂载（例如数据异步刷新触发重建）：下一帧重建后再试，最多 3 次
    if (attempt < 3) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted || !_calendar) return;
        setState(() {});
        _scrollToCurrentMonth(attempt: attempt + 1);
      });
    }
  }

  Widget _calendarMonth(DateTime month, List<Marathon> all, {Key? key}) {
    final year = month.year;
    final mon = month.month;
    final daysInMonth = DateTime(year, mon + 1, 0).day;
    const weekdayLabels = ['周一', '周二', '周三', '周四', '周五', '周六', '周日'];

    int raceCount = 0;
    for (final m in all) {
      final t = m.time;
      if (t != null && t.year == year && t.month == mon) raceCount++;
    }

    final rows = <Widget>[];
    for (var day = 1; day <= daysInMonth; day++) {
      final dt = DateTime(year, mon, day);
      final weekday = dt.weekday; // 1=Mon ... 7=Sun
      final isSunday = weekday == 7;
      final dayRaces = <Marathon>[];
      for (final m in all) {
        final t = m.time;
        if (t != null && t.year == year && t.month == mon && t.day == day) {
          dayRaces.add(m);
        }
      }
      if (dayRaces.isEmpty && !isSunday) continue;

      final dateStr = _ymd(dt);
      rows.add(Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color: isSunday
                    ? raceTint(context, kRaceAccent)
                    : raceSurface(context),
                borderRadius: BorderRadius.circular(11),
              ),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(
                    '$day',
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w800,
                      height: 1.0,
                      color: isSunday
                          ? kRaceAccent.ink(context)
                          : raceInk(context),
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    weekdayLabels[weekday - 1],
                    style: TextStyle(
                      fontSize: 9,
                      height: 1.0,
                      color: raceSub(context),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: dayRaces.isEmpty
                  ? GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: () => _openEdit(null, dateStr),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 10, vertical: 10),
                        decoration: BoxDecoration(
                          color: raceSurface(context),
                          borderRadius: BorderRadius.circular(11),
                        ),
                        child: Row(
                          children: [
                            Icon(Icons.add_circle_outline_rounded,
                                size: 15, color: raceSub(context)),
                            const SizedBox(width: 5),
                            Text('无赛事，点击添加',
                                style: TextStyle(
                                    fontSize: 12, color: raceSub(context))),
                          ],
                        ),
                      ),
                    )
                  : Column(
                      children: dayRaces.map((m) {
                        final status = extraCtrl.statusOf(m);
                        return GestureDetector(
                          behavior: HitTestBehavior.opaque,
                          onTap: () => _openDetail(m),
                          child: Container(
                            margin: const EdgeInsets.only(bottom: 5),
                            padding: const EdgeInsets.symmetric(
                                horizontal: 10, vertical: 8),
                            decoration: BoxDecoration(
                              color: raceSurface(context),
                              borderRadius: BorderRadius.circular(11),
                            ),
                            child: Row(
                              children: [
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        m.name,
                                        style: TextStyle(
                                          fontSize: 13,
                                          fontWeight: FontWeight.w600,
                                          color: raceInk(context),
                                        ),
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                      if (m.time != null)
                                        Text(
                                          '${Tools.pad2(m.time!.hour)}:${Tools.pad2(m.time!.minute)}',
                                          style: TextStyle(
                                              fontSize: 10,
                                              color: raceSub(context)),
                                        ),
                                    ],
                                  ),
                                ),
                                RacePill(
                                    text: status,
                                    accent: raceStatusAccent(status)),
                              ],
                            ),
                          ),
                        );
                      }).toList(),
                    ),
            ),
          ],
        ),
      ));
    }

    final card = GlassPanel(
      margin: const EdgeInsets.fromLTRB(18, 10, 18, 0),
      padding: const EdgeInsets.fromLTRB(12, 12, 12, 8),
      borderRadius: 16,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 4,
                height: 15,
                decoration: BoxDecoration(
                  color: kRaceAccent.base,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              const SizedBox(width: 8),
              Text(
                '$year年$mon月',
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                  color: raceInk(context),
                ),
              ),
              const Spacer(),
              RacePill(text: '共 $raceCount 场', accent: kRaceAccent),
            ],
          ),
          const SizedBox(height: 8),
          ...rows,
        ],
      ),
    );
    // 当月卡片带一点顶部留白，滚动定位后不会紧贴顶部
    return key == null
        ? card
        : Padding(
            key: key, padding: const EdgeInsets.only(top: 10), child: card);
  }
}
