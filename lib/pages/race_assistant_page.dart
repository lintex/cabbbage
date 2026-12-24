import 'package:cabbbage/components/my_quote_footer.dart';
import 'package:cabbbage/controllers/race_extra_controller.dart';
import 'package:cabbbage/models/database.dart';
import 'package:cabbbage/models/marathon.dart';
import 'package:cabbbage/models/race_extra.dart';
import 'package:cabbbage/tools/tools.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';

/// 马拉松比赛助手（升级版）：
/// 列表 / 月历双视图、三组折叠（已确定 / 未确定 / 已过期）、11 种比赛状态、
/// 抽签倒计时提示、新增 / 编辑 / 删除。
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

  @override
  void initState() {
    super.initState();
    db = Get.find<Database>();
    db.fetchMarathons();
  }

  Future<void> _openEdit([Marathon? m, String? date]) async {
    await Get.toNamed('/raceEdit', arguments: {
      'marathon': m,
      'extra': m == null ? null : extraCtrl.effectiveExtra(m),
      'date': date,
    });
  }

  Future<void> _confirmDelete(Marathon m) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('删除比赛'),
        content: Text('确定删除「${m.name}」吗？'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('取消')),
          TextButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('删除')),
        ],
      ),
    );
    if (ok == true) {
      await db.deleteMarathon(m.id);
      extraCtrl.removeExtra(m.id);
      Get.snackbar('已删除', '「${m.name}」已删除',
          duration: const Duration(seconds: 1),
          snackPosition: SnackPosition.BOTTOM);
    }
  }

  Color _statusColor(String s) {
    const green = {'已中签', '已完赛', '候补中签', '执裁'};
    const blue = {'待抽签', '已报名'};
    const yellow = {'报名中'};
    const red = {'未报名', '未中签', '弃赛', '退赛'};
    if (green.contains(s)) return const Color(0xFF08C160);
    if (blue.contains(s)) return const Color(0xFF3370FF);
    if (yellow.contains(s)) return const Color(0xFFF0A44A);
    if (red.contains(s)) return const Color(0xFFE8736A);
    return const Color(0xFF9AA0A6);
  }

  Widget _badge(String status) {
    final color = _statusColor(status);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: color.withOpacity(0.15),
        borderRadius: BorderRadius.circular(6),
      ),
      child: Text(
        status,
        style: TextStyle(
            fontSize: 10, color: color, fontWeight: FontWeight.bold),
      ),
    );
  }

  String _ymd(DateTime d) =>
      '${d.year}-${Tools.pad2(d.month)}-${Tools.pad2(d.day)}';

  String _fmtDateTime(DateTime? t) {
    if (t == null) return '未设置时间';
    return '${t.year}-${Tools.pad2(t.month)}-${Tools.pad2(t.day)} '
        '${Tools.pad2(t.hour)}:${Tools.pad2(t.minute)}';
  }

  String _lotteryHint(RaceExtra ex) {
    if (ex.lotteryDate.isEmpty) return '';
    final t = DateTime.tryParse(
        '${ex.lotteryDate} ${ex.lotteryTime.isEmpty ? '00:00' : ex.lotteryTime}');
    if (t == null) return '';
    final diff = t.difference(DateTime.now());
    if (diff.isNegative) return '抽签已过';
    final days = (diff.inMinutes / 1440).ceil();
    if (days <= 0) return '今天抽签';
    return '距抽签 $days 天';
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final accent = Theme.of(context).focusColor;
    return Scaffold(
      appBar: AppBar(
        title: const Text('马拉松比赛助手', style: TextStyle(fontSize: 18)),
        centerTitle: true,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new_rounded),
          onPressed: () => Navigator.of(context).maybePop(),
        ),
        actions: [
          IconButton(
            tooltip: '列表视图',
            icon: Icon(Icons.view_list_rounded,
                color: _calendar ? null : accent),
            onPressed: () => setState(() => _calendar = false),
          ),
          IconButton(
            tooltip: '日历视图',
            icon: Icon(Icons.calendar_month_rounded,
                color: _calendar ? accent : null),
            onPressed: () {
              if (!_calendar) _scrollCalendarOnBuild = true;
              setState(() => _calendar = true);
            },
          ),
          IconButton(
            tooltip: '添加比赛',
            icon: const Icon(Icons.add),
            onPressed: () => _openEdit(),
          ),
        ],
      ),
      body: Obx(() {
        final all = db.rawMarathons.whereType<Marathon>().toList();
        all.sort((a, b) {
          final at = a.time ?? DateTime(2100);
          final bt = b.time ?? DateTime(2100);
          return at.compareTo(bt);
        });
        if (all.isEmpty) {
          return Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(Icons.flag_outlined,
                    size: 64, color: scheme.tertiary.withOpacity(0.6)),
                const SizedBox(height: 10),
                Text('还没有比赛日程',
                    style: TextStyle(fontSize: 15, color: scheme.tertiary)),
                const SizedBox(height: 12),
                ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: accent,
                    foregroundColor: Colors.white,
                    elevation: 0,
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12)),
                  ),
                  onPressed: () => _openEdit(),
                  icon: const Icon(Icons.add),
                  label: const Text('添加第一场比赛'),
                ),
              ],
            ),
          );
        }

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

        return ListView(
          padding: const EdgeInsets.only(bottom: 40),
          children: [
            _sectionHeader(
              '已确定比赛',
              normal.length,
              _normalExpanded,
              () => setState(() => _normalExpanded = !_normalExpanded),
            ),
            if (_normalExpanded)
              if (normal.isEmpty)
                _emptyHint('暂无已确定的比赛')
              else
                ...normal.map(_raceTile),
            _sectionHeader(
              '未确定比赛',
              uncertain.length,
              _uncertainExpanded,
              () => setState(() => _uncertainExpanded = !_uncertainExpanded),
            ),
            if (_uncertainExpanded)
              if (uncertain.isEmpty)
                _emptyHint('暂无未确定的比赛')
              else
                ...uncertain.map(_raceTile),
            _sectionHeader(
              '已过期比赛',
              expired.length,
              _expiredExpanded,
              () => setState(() => _expiredExpanded = !_expiredExpanded),
            ),
            if (_expiredExpanded)
              if (expired.isEmpty)
                _emptyHint('暂无已过期的比赛')
              else
                ...expired.map(_raceTile),
            // 随机语录：列表最后一项，随页面滚动
            const MyQuoteFooter(),
          ],
        );
      }),
    );
  }

  Widget _emptyHint(String text) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 4, 24, 6),
      child: Text(
        text,
        style: TextStyle(
            fontSize: 12, color: Theme.of(context).colorScheme.tertiary),
      ),
    );
  }

  Widget _sectionHeader(
      String title, int count, bool expanded, VoidCallback onTap) {
    final scheme = Theme.of(context).colorScheme;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(22, 14, 22, 4),
        child: Row(
          children: [
            Icon(
              expanded
                  ? Icons.expand_more_rounded
                  : Icons.chevron_right_rounded,
              size: 20,
              color: scheme.tertiary,
            ),
            const SizedBox(width: 2),
            Text(title,
                style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.bold,
                    color: scheme.inversePrimary)),
            const SizedBox(width: 6),
            Text('$count',
                style: TextStyle(fontSize: 12, color: scheme.tertiary)),
          ],
        ),
      ),
    );
  }

  Widget _raceTile(Marathon m) {
    final scheme = Theme.of(context).colorScheme;
    final accent = Theme.of(context).focusColor;
    final status = extraCtrl.statusOf(m);
    final ex = extraCtrl.effectiveExtra(m);
    final now = DateTime.now();
    final t = m.time;

    String top = '';
    String big = '--';
    String unit = '天';
    if (t != null) {
      final diff = t.difference(now);
      if (diff.isNegative) {
        final days = ((-diff.inMinutes) / 1440).ceil();
        top = '已过';
        unit = '天';
        big = days <= 0 ? '0' : '$days';
      } else {
        final mins = diff.inMinutes;
        if (mins < 1440) {
          top = '还有';
          unit = '小时';
          final hours = diff.inHours;
          big = hours <= 0 ? '${mins.clamp(0, 59).toInt()}' : '$hours';
          if (hours <= 0) unit = '分钟';
        } else {
          top = '还有';
          unit = '天';
          big = '${(mins / 1440).ceil()}';
        }
      }
    }

    final locationParts = <String>[];
    if ((m.start ?? '').isNotEmpty) locationParts.add(m.start!);
    if ((m.finish ?? '').isNotEmpty) locationParts.add('→ ${m.finish}');
    final locationText = locationParts.join(' ');
    final lotteryHint = _lotteryHint(ex);

    return GestureDetector(
      onTap: () => _openEdit(m),
      child: Container(
        margin: const EdgeInsets.fromLTRB(18, 8, 18, 0),
        padding: const EdgeInsets.fromLTRB(14, 12, 10, 12),
        decoration: BoxDecoration(
          color: scheme.primary,
          borderRadius: BorderRadius.circular(14),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Flexible(
                        child: Text(
                          m.name,
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.bold,
                            fontFamily: '霞鹜文楷',
                            color: scheme.inversePrimary,
                          ),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      const SizedBox(width: 6),
                      _badge(status),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(
                    _fmtDateTime(m.time),
                    style: TextStyle(fontSize: 12, color: scheme.tertiary),
                  ),
                  if (ex.events.isNotEmpty) ...[
                    const SizedBox(height: 2),
                    Text('类型：${ex.events}',
                        style:
                            TextStyle(fontSize: 11, color: scheme.tertiary)),
                  ],
                  if (locationText.isNotEmpty) ...[
                    const SizedBox(height: 2),
                    Text(locationText,
                        style:
                            TextStyle(fontSize: 11, color: scheme.tertiary)),
                  ],
                  if (lotteryHint.isNotEmpty) ...[
                    const SizedBox(height: 3),
                    Text(
                      lotteryHint,
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.bold,
                        color: _statusColor(status),
                      ),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(width: 6),
            Column(
              children: [
                if (top.isNotEmpty)
                  Text(top,
                      style: TextStyle(fontSize: 10, color: scheme.tertiary)),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.baseline,
                  textBaseline: TextBaseline.alphabetic,
                  children: [
                    Text(
                      big,
                      style: TextStyle(
                        fontSize: 24,
                        fontFamily: 'DigitalNumbers',
                        fontWeight: FontWeight.bold,
                        color: t != null && t.isBefore(now)
                            ? scheme.tertiary
                            : accent,
                      ),
                    ),
                    const SizedBox(width: 2),
                    Text(unit,
                        style:
                            TextStyle(fontSize: 10, color: scheme.tertiary)),
                  ],
                ),
                InkWell(
                  onTap: () => _confirmDelete(m),
                  borderRadius: BorderRadius.circular(20),
                  child: Padding(
                    padding: const EdgeInsets.all(4),
                    child: Icon(Icons.delete_outline,
                        size: 18, color: scheme.tertiary),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildCalendar(List<Marathon> all) {
    final now = DateTime.now();
    var minMonth = DateTime(now.year, now.month, 1);
    var maxMonth = minMonth;
    for (final m in all) {
      final t = m.time;
      if (t == null) continue;
      final month = DateTime(t.year, t.month, 1);
      if (month.isBefore(minMonth)) minMonth = month;
      if (month.isAfter(maxMonth)) maxMonth = month;
    }

    final currentMonth = DateTime(now.year, now.month, 1);
    final months = <Widget>[];
    var cur = minMonth;
    var guard = 0;
    while (!cur.isAfter(maxMonth) && guard < 60) {
      guard++;
      months.add(_calendarMonth(
        cur,
        all,
        key: cur == currentMonth ? _currentMonthKey : null,
      ));
      cur = DateTime(cur.year, cur.month + 1, 1);
    }

    // 进入日历视图后默认滚动到当月（数据未就绪时等下次重建再试）
    if (_scrollCalendarOnBuild) {
      _scrollCalendarOnBuild = false;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        final ctx = _currentMonthKey.currentContext;
        if (!mounted || ctx == null) {
          _scrollCalendarOnBuild = true;
          return;
        }
        Scrollable.ensureVisible(ctx, alignment: 0, duration: Duration.zero);
      });
    }

    return ListView(
      padding: const EdgeInsets.only(top: 4, bottom: 40),
      children: [
        ...months,
        // 随机语录：列表最后一项，随页面滚动
        const MyQuoteFooter(),
      ],
    );
  }

  Widget _calendarMonth(DateTime month, List<Marathon> all, {Key? key}) {
    final scheme = Theme.of(context).colorScheme;
    final accent = Theme.of(context).focusColor;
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
            SizedBox(
              width: 46,
              child: Column(
                children: [
                  Text('$day',
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.bold,
                        color: isSunday ? accent : scheme.inversePrimary,
                      )),
                  Text(weekdayLabels[weekday - 1],
                      style: TextStyle(fontSize: 9, color: scheme.tertiary)),
                ],
              ),
            ),
            const SizedBox(width: 6),
            Expanded(
              child: dayRaces.isEmpty
                  ? GestureDetector(
                      onTap: () => _openEdit(null, dateStr),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 10, vertical: 9),
                        decoration: BoxDecoration(
                          color: scheme.surface,
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(color: scheme.outline),
                        ),
                        child: Row(
                          children: [
                            Icon(Icons.add_circle_outline,
                                size: 15, color: scheme.tertiary),
                            const SizedBox(width: 5),
                            Text('无赛事，点击添加',
                                style: TextStyle(
                                    fontSize: 12, color: scheme.tertiary)),
                          ],
                        ),
                      ),
                    )
                  : Column(
                      children: dayRaces.map((m) {
                        final status = extraCtrl.statusOf(m);
                        return GestureDetector(
                          onTap: () => _openEdit(m),
                          child: Container(
                            margin: const EdgeInsets.only(bottom: 4),
                            padding: const EdgeInsets.symmetric(
                                horizontal: 10, vertical: 8),
                            decoration: BoxDecoration(
                              color: scheme.primary,
                              borderRadius: BorderRadius.circular(8),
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
                                          fontWeight: FontWeight.bold,
                                          color: scheme.inversePrimary,
                                        ),
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                      if (m.time != null)
                                        Text(
                                          '${Tools.pad2(m.time!.hour)}:${Tools.pad2(m.time!.minute)}',
                                          style: TextStyle(
                                              fontSize: 10,
                                              color: scheme.tertiary),
                                        ),
                                    ],
                                  ),
                                ),
                                _badge(status),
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

    final card = Container(
      margin: const EdgeInsets.fromLTRB(18, 10, 18, 0),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: scheme.primary.withOpacity(0.55),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text('$year年$mon月',
                  style: const TextStyle(
                      fontSize: 15, fontWeight: FontWeight.bold)),
              const Spacer(),
              Text('共 $raceCount 场',
                  style: TextStyle(fontSize: 11, color: scheme.tertiary)),
            ],
          ),
          const SizedBox(height: 4),
          ...rows,
        ],
      ),
    );
    // 当月卡片带一点顶部留白，滚动定位后不会紧贴顶部
    return key == null
        ? card
        : Padding(key: key, padding: const EdgeInsets.only(top: 10), child: card);
  }
}
