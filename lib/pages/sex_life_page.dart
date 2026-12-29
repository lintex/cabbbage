import 'package:cabbbage/components/app_delete_button.dart';
import 'package:cabbbage/components/my_quote_footer.dart';
import 'package:cabbbage/components/my_section_card.dart';
import 'package:cabbbage/controllers/sex_life_controller.dart';
import 'package:cabbbage/models/sex_life_models.dart';
import 'package:cabbbage/theme/app_colors.dart';
import 'package:cabbbage/theme/glass.dart';
import 'package:cabbbage/tools/tools.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';

// 页面配色：统一取色调色板 —— 粉为主色，经期红，排卵期紫，评分为琥珀。
const AppAccent kSexAccent = kAccentPink;
const AppAccent kPeriodColor = kAccentRed;
const AppAccent kOvulationColor = kAccentPurple;
const AppAccent kStarColor = kAccentAmber;

Color _ink(BuildContext context) => appInk(context);

Color _sub(BuildContext context) => appSub(context);

Color _tint(BuildContext context, AppAccent accent) =>
    accent.tint(context, lightAlpha: 0.12, darkAlpha: 0.24);

/// 性生活记录：月历展示性生活记录 / 经期 / 推算排卵期。
class SexLifePage extends StatefulWidget {
  const SexLifePage({super.key});

  @override
  State<SexLifePage> createState() => _SexLifePageState();
}

class _SexLifePageState extends State<SexLifePage> {
  final SexLifeController c = Get.find<SexLifeController>();

  static const List<String> _weekdays = ['一', '二', '三', '四', '五', '六', '日'];

  late DateTime _month;
  late String _selectedDate;

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    _month = DateTime(now.year, now.month, 1);
    _selectedDate = Tools.dateStr(0);
    // 支持从全局搜索带日期进入：定位到那一天的记录
    final arg = Get.arguments;
    DateTime? target;
    if (arg is DateTime) {
      target = arg;
    } else if (arg is String) {
      target = DateTime.tryParse(arg);
    } else if (arg is Map && arg['date'] != null) {
      final v = arg['date'];
      if (v is DateTime) target = v;
      if (v is String) target = DateTime.tryParse(v);
    }
    if (target != null) {
      _selectedDate = Tools.fmtYMD(target);
      _month = DateTime(target.year, target.month, 1);
    }
  }

  void _shiftMonth(int delta) {
    setState(() {
      _month = DateTime(_month.year, _month.month + delta, 1);
      final now = DateTime.now();
      if (_month.year == now.year && _month.month == now.month) {
        _selectedDate = Tools.dateStr(0);
      } else {
        _selectedDate = Tools.fmtYMD(_month);
      }
    });
  }

  void _backToCurrentMonth() {
    final now = DateTime.now();
    setState(() {
      _month = DateTime(now.year, now.month, 1);
      _selectedDate = Tools.dateStr(0);
    });
  }

  bool _isCurrentMonth() {
    final now = DateTime.now();
    return now.year == _month.year && now.month == _month.month;
  }

  Future<void> _openRecordSheet({SexRecord? record, String? date}) async {
    final day = Tools.parseYMD(date ?? record?.dateKey ?? _selectedDate);
    final now = DateTime.now();
    final isToday = Tools.fmtYMD(day) == Tools.dateStr(0);
    final initialTime = record?.dateTime ??
        DateTime(
          day.year,
          day.month,
          day.day,
          isToday ? now.hour : 22,
          isToday ? now.minute : 0,
        );
    final result = await showGlassSheet<SexRecord>(
      context: context,
      builder: (ctx) => _RecordEditSheet(
        initial: record,
        initialTime: initialTime,
      ),
    );
    if (result == null) return;
    c.upsertRecord(result);
    if (!mounted) return;
    final d = result.dateTime;
    setState(() {
      _selectedDate = result.dateKey;
      _month = DateTime(d.year, d.month, 1);
    });
  }

  Future<void> _openPeriodSheet({PeriodRecord? period}) async {
    final result = await showGlassSheet<PeriodRecord>(
      context: context,
      builder: (ctx) => _PeriodEditSheet(initial: period),
    );
    if (result == null) return;
    c.upsertPeriod(result);
    if (!mounted) return;
    final d = Tools.parseYMD(result.startDate);
    setState(() {
      _month = DateTime(d.year, d.month, 1);
      _selectedDate = result.startDate;
    });
  }

  Future<void> _confirmDeleteRecord(SexRecord record) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => GlassAlertDialog(
        title: const Text('删除记录'),
        content: Text(
            '确定删除 ${Tools.fmtMD(record.dateKey)} ${record.timeLabel} 的性生活记录吗？'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('取消'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('删除'),
          ),
        ],
      ),
    );
    if (ok == true) c.deleteRecord(record.id);
  }

  Future<void> _confirmDeletePeriod(PeriodRecord period) async {
    final s = Tools.parseYMD(period.startDate);
    final e = Tools.parseYMD(period.endDate);
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => GlassAlertDialog(
        title: const Text('删除月经记录'),
        content: Text(
            '确定删除 ${s.year}年${s.month}月${s.day}日 - ${e.year}年${e.month}月${e.day}日 的月经记录吗？'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('取消'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('删除'),
          ),
        ],
      ),
    );
    if (ok == true) c.deletePeriod(period.id);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: const GlassBar(
        title: Text('性生活记录', style: TextStyle(fontSize: 18)),
        centerTitle: true,
        leading: GlassBackButton(),
      ),
      body: Obx(
        () => ListView(
          padding: const EdgeInsets.only(top: 4, bottom: 40),
          children: [
            _buildCalendarCard(context),
            _buildSelectedDayCard(context),
            _buildPeriodCard(context),
            const MyQuoteFooter(),
          ],
        ),
      ),
    );
  }

  // ------------------------------------------------------------ 日历卡片

  Widget _buildCalendarCard(BuildContext context) {
    final firstWeekday = DateTime(_month.year, _month.month, 1).weekday;
    final leading = firstWeekday - 1; // 周一为第一列
    final daysInMonth = DateTime(_month.year, _month.month + 1, 0).day;
    final totalCells = ((leading + daysInMonth + 6) ~/ 7) * 7;

    return MySectionCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const _SectionTitle(
                icon: Icons.calendar_month_rounded,
                title: '月度日历',
                accent: kSexAccent,
              ),
              const Spacer(),
              _MonthArrow(
                icon: Icons.chevron_left_rounded,
                tooltip: '上个月',
                size: 36,
                onTap: () => _shiftMonth(-1),
              ),
              GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: _isCurrentMonth() ? null : _backToCurrentMonth,
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 5),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        '${_month.year}年${_month.month}月',
                        style: TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w700,
                          color: _ink(context),
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                      if (!_isCurrentMonth())
                        Text(
                          '回到本月',
                          style: TextStyle(
                            fontSize: 8.5,
                            fontWeight: FontWeight.w600,
                            color: kSexAccent.ink(context),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
              _MonthArrow(
                icon: Icons.chevron_right_rounded,
                tooltip: '下个月',
                size: 36,
                onTap: () => _shiftMonth(1),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              for (final w in _weekdays)
                Expanded(
                  child: Center(
                    child: Text(
                      w,
                      style: TextStyle(
                        fontSize: 10.5,
                        fontWeight: FontWeight.w600,
                        color: _sub(context),
                      ),
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 6),
          GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            padding: EdgeInsets.zero,
            itemCount: totalCells,
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 7,
              childAspectRatio: 0.86,
              mainAxisSpacing: 5,
              crossAxisSpacing: 5,
            ),
            itemBuilder: (context, index) {
              final day = index - leading + 1;
              if (day < 1 || day > daysInMonth) {
                return const SizedBox.shrink();
              }
              final date = DateTime(_month.year, _month.month, day);
              return _buildDayCell(context, day, date);
            },
          ),
          const SizedBox(height: 10),
          const Wrap(
            spacing: 12,
            runSpacing: 6,
            children: [
              _LegendDot(accent: kPeriodColor, label: '经期'),
              _LegendDot(
                accent: kPeriodColor,
                label: '预测经期',
                badgeText: '预',
              ),
              _LegendDot(accent: kOvulationColor, label: '易孕期'),
              _LegendDot(
                accent: kOvulationColor,
                label: '排卵日',
                badgeText: '卵',
              ),
              _LegendDot(
                accent: kSexAccent,
                label: '性生活',
                heart: true,
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildDayCell(BuildContext context, int day, DateTime date) {
    final key = Tools.fmtYMD(date);
    final isToday = key == Tools.dateStr(0);
    final selected = key == _selectedDate;
    final isPeriod = c.isPeriodDay(key);
    final isPredictedPeriod = c.isPredictedPeriodDay(key);
    final isOvulation = c.isOvulationDay(key);
    final isFertile = c.isFertileDay(key);
    final sexRecords = c.recordsOn(key);
    final hasSex = sexRecords.isNotEmpty;

    Color background;
    if (isPeriod) {
      background =
          kPeriodColor.tint(context, lightAlpha: 0.20, darkAlpha: 0.30);
    } else if (isPredictedPeriod) {
      background =
          kPeriodColor.tint(context, lightAlpha: 0.10, darkAlpha: 0.18);
    } else if (isFertile) {
      background =
          kOvulationColor.tint(context, lightAlpha: 0.13, darkAlpha: 0.24);
    } else if (hasSex) {
      background = kSexAccent.tint(context, lightAlpha: 0.10, darkAlpha: 0.18);
    } else if (selected) {
      background = kSexAccent.tint(context, lightAlpha: 0.07, darkAlpha: 0.14);
    } else {
      background = glassFill(context);
    }

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () => setState(() => _selectedDate = key),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        decoration: BoxDecoration(
          color: background,
          borderRadius: BorderRadius.circular(11),
          border: Border.all(
            color: selected
                ? kSexAccent.ink(context)
                : (isToday
                    ? kSexAccent.base.withValues(alpha: 0.60)
                    : glassStroke(context).withValues(alpha: 0.55)),
            width: selected ? 1.6 : (isToday ? 1.1 : 0.7),
          ),
        ),
        child: MediaQuery(
          data:
              MediaQuery.of(context).copyWith(textScaler: TextScaler.noScaling),
          child: Stack(
            children: [
              Positioned(
                left: 6,
                top: 5,
                child: Text(
                  '$day',
                  style: TextStyle(
                    fontSize: 11,
                    height: 1.0,
                    fontWeight: (isToday || selected)
                        ? FontWeight.w800
                        : FontWeight.w500,
                    color: isPeriod || isPredictedPeriod
                        ? kPeriodColor.ink(context)
                        : (isOvulation
                            ? kOvulationColor.ink(context)
                            : ((isToday || selected)
                                ? kSexAccent.ink(context)
                                : _sub(context))),
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ),
              if (isPeriod || isPredictedPeriod || isOvulation)
                Positioned(
                  right: 4,
                  top: 4,
                  child: _CellBadge(
                    text: isPeriod ? '经' : (isPredictedPeriod ? '预' : '卵'),
                    accent: (isPeriod || isPredictedPeriod)
                        ? kPeriodColor
                        : kOvulationColor,
                  ),
                ),
              if (hasSex)
                Positioned(
                  left: 4,
                  right: 4,
                  bottom: 6,
                  child: _buildCellHearts(context, sexRecords.length),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildCellHearts(BuildContext context, int count) {
    const maxShow = 4;
    final show = count > maxShow ? maxShow : count;
    final extra = count - show;
    return Wrap(
      spacing: 1.5,
      runSpacing: 1,
      alignment: WrapAlignment.center,
      children: [
        for (var i = 0; i < show; i++)
          Icon(Icons.favorite_rounded, size: 9, color: kSexAccent.ink(context)),
        if (extra > 0)
          Text(
            '+$extra',
            style: TextStyle(
              fontSize: 7,
              height: 1.0,
              fontWeight: FontWeight.w700,
              color: kSexAccent.ink(context),
            ),
          ),
      ],
    );
  }

  // ------------------------------------------------------------ 选中日期详情

  Widget _buildSelectedDayCard(BuildContext context) {
    final date = Tools.parseYMD(_selectedDate);
    final dayRecords = c.recordsOn(_selectedDate);
    final isPeriod = c.isPeriodDay(_selectedDate);
    final isPredictedPeriod = c.isPredictedPeriodDay(_selectedDate);
    final isOvulation = c.isOvulationDay(_selectedDate);
    final isFertile = c.isFertileDay(_selectedDate);

    return MySectionCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      Tools.fmtMDWeek(date),
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                        color: _ink(context),
                      ),
                    ),
                    if (isPeriod ||
                        isPredictedPeriod ||
                        isOvulation ||
                        isFertile) ...[
                      const SizedBox(height: 5),
                      Wrap(
                        spacing: 5,
                        runSpacing: 4,
                        children: [
                          if (isPeriod)
                            const _StatusPill(text: '月经期', accent: kPeriodColor)
                          else if (isPredictedPeriod)
                            const _StatusPill(
                                text: '预测经期', accent: kPeriodColor),
                          if (isOvulation)
                            const _StatusPill(
                                text: '预测排卵日', accent: kOvulationColor)
                          else if (isFertile)
                            const _StatusPill(
                                text: '易孕期', accent: kOvulationColor),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
              _SmallActionButton(
                label: '记录一次',
                icon: Icons.add_rounded,
                accent: kSexAccent,
                onTap: () => _openRecordSheet(date: _selectedDate),
              ),
            ],
          ),
          const SizedBox(height: 8),
          if (dayRecords.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 12),
              child: Center(
                child: Text(
                  '这一天还没有记录',
                  style: TextStyle(fontSize: 12, color: _sub(context)),
                ),
              ),
            )
          else
            Column(
              children: [
                for (var i = 0; i < dayRecords.length; i++)
                  Padding(
                    padding: EdgeInsets.only(top: i == 0 ? 0 : 8),
                    child: _buildRecordTile(context, dayRecords[i]),
                  ),
              ],
            ),
        ],
      ),
    );
  }

  Widget _buildRecordTile(BuildContext context, SexRecord record) {
    return Container(
      decoration: BoxDecoration(
        color: glassFill(context),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: glassStroke(context).withValues(alpha: 0.55),
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () => _openRecordSheet(record: record),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(10, 9, 4, 9),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 8, vertical: 4),
                          decoration: BoxDecoration(
                            color: _tint(context, kSexAccent),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Text(
                            record.timeLabel,
                            style: TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w700,
                              color: kSexAccent.ink(context),
                              fontFeatures: const [
                                FontFeature.tabularFigures()
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: record.methods.isEmpty
                              ? Padding(
                                  padding: const EdgeInsets.only(top: 2),
                                  child: Text(
                                    '未选择方式',
                                    style: TextStyle(
                                        fontSize: 11.5, color: _sub(context)),
                                  ),
                                )
                              : Wrap(
                                  spacing: 5,
                                  runSpacing: 4,
                                  children: [
                                    for (final m in record.methods)
                                      Container(
                                        padding: const EdgeInsets.symmetric(
                                            horizontal: 7, vertical: 3),
                                        decoration: BoxDecoration(
                                          color: _tint(context, kSexAccent),
                                          borderRadius:
                                              BorderRadius.circular(7),
                                        ),
                                        child: Text(
                                          m,
                                          style: TextStyle(
                                            fontSize: 11,
                                            fontWeight: FontWeight.w600,
                                            color: _ink(context),
                                            height: 1.2,
                                          ),
                                        ),
                                      ),
                                  ],
                                ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 7),
                    Wrap(
                      spacing: 12,
                      runSpacing: 4,
                      children: [
                        _StarLine(label: '硬度', value: record.hardness),
                        _StarLine(label: '愉悦', value: record.pleasure),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.only(top: 1, right: 2),
            child: AppDeleteButton(
              onPressed: () => _confirmDeleteRecord(record),
              color: _sub(context),
              size: 40,
              iconSize: 18,
            ),
          ),
        ],
      ),
    );
  }

  // ------------------------------------------------------------ 月经周期卡片

  Widget _buildPeriodCard(BuildContext context) {
    final periods = c.periodsNewestFirst;
    final pred = c.prediction;

    return MySectionCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Expanded(
                child: _SectionTitle(
                  icon: Icons.water_drop_rounded,
                  title: '月经周期',
                  accent: kPeriodColor,
                ),
              ),
              _SmallActionButton(
                label: '添加',
                icon: Icons.add_rounded,
                accent: kPeriodColor,
                onTap: () => _openPeriodSheet(),
              ),
            ],
          ),
          if (pred != null) ...[
            const SizedBox(height: 10),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.fromLTRB(12, 10, 12, 11),
              decoration: BoxDecoration(
                color: _tint(context, kOvulationColor),
                borderRadius: BorderRadius.circular(13),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(
                        Icons.auto_awesome_rounded,
                        size: 14,
                        color: kOvulationColor.ink(context),
                      ),
                      const SizedBox(width: 5),
                      Flexible(
                        child: Text(
                          '按 ${pred.cycleDays} 天周期 · 经期约 ${pred.periodDays} 天估算',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 10.5,
                            fontWeight: FontWeight.w600,
                            color: _sub(context),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 9),
                  Row(
                    children: [
                      Expanded(
                        child: _CycleMetric(
                          label: '下次月经',
                          value:
                              '${pred.nextPeriodStart.month}月${pred.nextPeriodStart.day}日',
                          accent: kPeriodColor,
                        ),
                      ),
                      Container(
                        width: 1,
                        height: 28,
                        margin: const EdgeInsets.symmetric(horizontal: 10),
                        color: kOvulationColor.base.withValues(alpha: 0.22),
                      ),
                      Expanded(
                        child: _CycleMetric(
                          label: '排卵日',
                          value:
                              '${pred.ovulationDate.month}月${pred.ovulationDate.day}日',
                          accent: kOvulationColor,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Container(
                    width: double.infinity,
                    padding:
                        const EdgeInsets.symmetric(horizontal: 9, vertical: 6),
                    decoration: BoxDecoration(
                      color: glassFill(context),
                      borderRadius: BorderRadius.circular(9),
                    ),
                    child: Row(
                      children: [
                        Text(
                          '易孕期',
                          style: TextStyle(
                            fontSize: 10,
                            fontWeight: FontWeight.w600,
                            color: kOvulationColor
                                .ink(context)
                                .withValues(alpha: 0.85),
                          ),
                        ),
                        const Spacer(),
                        Text(
                          '${pred.fertileStart.month}月${pred.fertileStart.day}日 - '
                          '${pred.fertileEnd.month}月${pred.fertileEnd.day}日',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: _ink(context),
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],
          const SizedBox(height: 8),
          if (periods.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 12),
              child: Center(
                child: Text(
                  '添加月经开始与结束日期后，日历会显示经期并推算下次月经与排卵期',
                  style: TextStyle(fontSize: 11.5, color: _sub(context)),
                ),
              ),
            )
          else
            Column(
              children: [
                for (var i = 0; i < periods.length; i++)
                  Padding(
                    padding: EdgeInsets.only(top: i == 0 ? 0 : 8),
                    child: _buildPeriodTile(context, periods[i]),
                  ),
              ],
            ),
        ],
      ),
    );
  }

  Widget _buildPeriodTile(BuildContext context, PeriodRecord period) {
    final start = Tools.parseYMD(period.startDate);
    final end = Tools.parseYMD(period.endDate);
    final days = end.isBefore(start) ? 1 : end.difference(start).inDays + 1;
    final showStartYear =
        start.year != DateTime.now().year || start.year != end.year;
    final showEndYear =
        end.year != DateTime.now().year || start.year != end.year;
    final left = showStartYear
        ? '${start.year}年${start.month}月${start.day}日'
        : '${start.month}月${start.day}日';
    final right = showEndYear
        ? '${end.year}年${end.month}月${end.day}日'
        : '${end.month}月${end.day}日';

    return Container(
      decoration: BoxDecoration(
        color: glassFill(context),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: glassStroke(context).withValues(alpha: 0.55),
        ),
      ),
      child: Row(
        children: [
          Expanded(
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () => _openPeriodSheet(period: period),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(10, 9, 4, 9),
                child: Row(
                  children: [
                    Container(
                      width: 32,
                      height: 32,
                      decoration: BoxDecoration(
                        color: _tint(context, kPeriodColor),
                        borderRadius: BorderRadius.circular(9),
                      ),
                      child: Icon(
                        Icons.water_drop_rounded,
                        size: 16,
                        color: kPeriodColor.ink(context),
                      ),
                    ),
                    const SizedBox(width: 9),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '$left - $right',
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                              color: _ink(context),
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            '共 $days 天',
                            style: TextStyle(
                              fontSize: 10.5,
                              color: _sub(context),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.only(right: 2),
            child: AppDeleteButton(
              onPressed: () => _confirmDeletePeriod(period),
              color: _sub(context),
              size: 40,
              iconSize: 18,
            ),
          ),
        ],
      ),
    );
  }
}

// ------------------------------------------------------------ 记录编辑弹窗

class _RecordEditSheet extends StatefulWidget {
  const _RecordEditSheet({this.initial, required this.initialTime});

  final SexRecord? initial;
  final DateTime initialTime;

  @override
  State<_RecordEditSheet> createState() => _RecordEditSheetState();
}

class _RecordEditSheetState extends State<_RecordEditSheet> {
  late DateTime _time;
  late Set<String> _selectedMethods;
  late int _hardness;
  late int _pleasure;

  @override
  void initState() {
    super.initState();
    final t = widget.initial?.dateTime ?? widget.initialTime;
    _time = DateTime(t.year, t.month, t.day, t.hour, t.minute);
    _selectedMethods = {...?widget.initial?.methods};
    _hardness = widget.initial?.hardness ?? 3;
    _pleasure = widget.initial?.pleasure ?? 3;
  }

  List<String> get _allOptions {
    final extra =
        _selectedMethods.where((m) => !kSexMethodOptions.contains(m)).toList();
    return [...kSexMethodOptions, ...extra];
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _time,
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
    );
    if (picked != null && mounted) {
      setState(() {
        _time = DateTime(
            picked.year, picked.month, picked.day, _time.hour, _time.minute);
      });
    }
  }

  Future<void> _pickTime() async {
    final picked = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(hour: _time.hour, minute: _time.minute),
    );
    if (picked != null && mounted) {
      setState(() {
        _time = DateTime(
            _time.year, _time.month, _time.day, picked.hour, picked.minute);
      });
    }
  }

  void _save() {
    final timeStr = '${Tools.fmtYMD(_time)}T${Tools.fmtTime(_time)}';
    final methods =
        _allOptions.where((m) => _selectedMethods.contains(m)).toList();
    Navigator.pop(
      context,
      SexRecord(
        id: widget.initial?.id ?? Tools.newId(),
        time: timeStr,
        methods: methods,
        hardness: _hardness,
        pleasure: _pleasure,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ConstrainedBox(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.sizeOf(context).height * 0.84,
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    widget.initial == null ? '记录一次' : '编辑记录',
                    style: TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w700,
                      color: _ink(context),
                    ),
                  ),
                ),
                IconButton(
                  visualDensity: VisualDensity.compact,
                  onPressed: () => Navigator.pop(context),
                  icon: Icon(Icons.close_rounded, color: _sub(context)),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Row(
              children: [
                Expanded(
                  child: _SheetField(
                    label: '日期',
                    value: '${_time.year}年${_time.month}月${_time.day}日',
                    icon: Icons.calendar_today_rounded,
                    onTap: _pickDate,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _SheetField(
                    label: '时间',
                    value: Tools.fmtTime(_time),
                    icon: Icons.schedule_rounded,
                    onTap: _pickTime,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            Text(
              '方式（可多选）',
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: _sub(context),
              ),
            ),
            const SizedBox(height: 7),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final m in _allOptions)
                  _OptionChip(
                    label: m,
                    selected: _selectedMethods.contains(m),
                    accent: kSexAccent,
                    onTap: () {
                      setState(() {
                        if (_selectedMethods.contains(m)) {
                          _selectedMethods.remove(m);
                        } else {
                          _selectedMethods.add(m);
                        }
                      });
                    },
                  ),
              ],
            ),
            const SizedBox(height: 12),
            _StarRatingRow(
              label: '硬度',
              value: _hardness,
              onChanged: (v) => setState(() => _hardness = v),
            ),
            const SizedBox(height: 2),
            _StarRatingRow(
              label: '愉悦度',
              value: _pleasure,
              onChanged: (v) => setState(() => _pleasure = v),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: TextButton(
                    onPressed: () => Navigator.pop(context),
                    child: Text(
                      '取消',
                      style: TextStyle(color: _sub(context)),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  flex: 2,
                  child: _AccentButton(
                    label: '保存记录',
                    accent: kSexAccent,
                    onTap: _save,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

// ------------------------------------------------------------ 月经编辑弹窗

class _PeriodEditSheet extends StatefulWidget {
  const _PeriodEditSheet({this.initial});

  final PeriodRecord? initial;

  @override
  State<_PeriodEditSheet> createState() => _PeriodEditSheetState();
}

class _PeriodEditSheetState extends State<_PeriodEditSheet> {
  late DateTime _start;
  late DateTime _end;

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    if (widget.initial != null) {
      _start = Tools.parseYMD(widget.initial!.startDate);
      _end = Tools.parseYMD(widget.initial!.endDate);
      if (_end.isBefore(_start)) _end = _start;
    } else {
      _start = today;
      _end = today.add(const Duration(days: 4));
    }
  }

  Future<void> _pickStart() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _start,
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
    );
    if (picked != null && mounted) {
      setState(() {
        _start = DateTime(picked.year, picked.month, picked.day);
        if (_end.isBefore(_start)) {
          _end = _start.add(const Duration(days: 4));
        }
      });
    }
  }

  Future<void> _pickEnd() async {
    final initial = _end.isBefore(_start) ? _start : _end;
    final picked = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: _start,
      lastDate: DateTime(2100),
    );
    if (picked != null && mounted) {
      setState(() {
        _end = DateTime(picked.year, picked.month, picked.day);
      });
    }
  }

  void _save() {
    final end = _end.isBefore(_start) ? _start : _end;
    Navigator.pop(
      context,
      PeriodRecord(
        id: widget.initial?.id ?? Tools.newId(),
        startDate: Tools.fmtYMD(_start),
        endDate: Tools.fmtYMD(end),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final days = _end.isBefore(_start) ? 1 : _end.difference(_start).inDays + 1;
    return SingleChildScrollView(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  widget.initial == null ? '添加月经记录' : '编辑月经记录',
                  style: TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w700,
                    color: _ink(context),
                  ),
                ),
              ),
              IconButton(
                visualDensity: VisualDensity.compact,
                onPressed: () => Navigator.pop(context),
                icon: Icon(Icons.close_rounded, color: _sub(context)),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Row(
            children: [
              Expanded(
                child: _SheetField(
                  label: '开始日期',
                  value: '${_start.year}年${_start.month}月${_start.day}日',
                  icon: Icons.water_drop_rounded,
                  onTap: _pickStart,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _SheetField(
                  label: '结束日期',
                  value: '${_end.year}年${_end.month}月${_end.day}日',
                  icon: Icons.event_available_rounded,
                  onTap: _pickEnd,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            '本次经期共 $days 天',
            style: TextStyle(fontSize: 11, color: _sub(context)),
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: TextButton(
                  onPressed: () => Navigator.pop(context),
                  child: Text(
                    '取消',
                    style: TextStyle(color: _sub(context)),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                flex: 2,
                child: _AccentButton(
                  label: '保存',
                  accent: kPeriodColor,
                  onTap: _save,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

// ------------------------------------------------------------ 通用小组件

class _SectionTitle extends StatelessWidget {
  const _SectionTitle({
    required this.icon,
    required this.title,
    required this.accent,
  });

  final IconData icon;
  final String title;
  final AppAccent accent;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Container(
          width: 30,
          height: 30,
          decoration: BoxDecoration(
            color: _tint(context, accent),
            borderRadius: BorderRadius.circular(10),
          ),
          child: Icon(icon, size: 17, color: accent.ink(context)),
        ),
        const SizedBox(width: 9),
        Text(
          title,
          style: TextStyle(
            fontSize: 15,
            fontWeight: FontWeight.w700,
            color: _ink(context),
          ),
        ),
      ],
    );
  }
}

class _MonthArrow extends StatelessWidget {
  const _MonthArrow({
    required this.icon,
    required this.tooltip,
    required this.onTap,
    this.size = 36,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback onTap;
  final double size;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: tooltip,
      child: Tooltip(
        message: tooltip,
        child: Material(
          color: glassFill(context),
          shape: CircleBorder(side: BorderSide(color: glassStroke(context))),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onTap,
            child: SizedBox(
              width: size,
              height: size,
              child: Icon(icon, size: size * 0.58, color: _ink(context)),
            ),
          ),
        ),
      ),
    );
  }
}

class _CellBadge extends StatelessWidget {
  const _CellBadge({required this.text, required this.accent});

  final String text;
  final AppAccent accent;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 2.5, vertical: 1),
      decoration: BoxDecoration(
        color: accent.tint(context, lightAlpha: 0.18, darkAlpha: 0.22),
        borderRadius: BorderRadius.circular(4),
      ),
      child: Text(
        text,
        style: TextStyle(
          fontSize: 7.5,
          height: 1.0,
          fontWeight: FontWeight.w700,
          color: accent.ink(context),
        ),
      ),
    );
  }
}

class _LegendDot extends StatelessWidget {
  const _LegendDot({
    required this.accent,
    required this.label,
    this.badgeText,
    this.heart = false,
  });

  final AppAccent accent;
  final String label;
  final String? badgeText;
  final bool heart;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (heart)
          Icon(Icons.favorite_rounded, size: 10, color: accent.ink(context))
        else if (badgeText != null)
          _CellBadge(text: badgeText!, accent: accent)
        else
          Container(
            width: 8,
            height: 8,
            decoration: BoxDecoration(
                color: accent.ink(context), shape: BoxShape.circle),
          ),
        const SizedBox(width: 4),
        Text(
          label,
          style: TextStyle(
            fontSize: 10.5,
            fontWeight: FontWeight.w600,
            color: _sub(context),
          ),
        ),
      ],
    );
  }
}

class _StatusPill extends StatelessWidget {
  const _StatusPill({required this.text, required this.accent});

  final String text;
  final AppAccent accent;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2.5),
      decoration: BoxDecoration(
        color: _tint(context, accent),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        text,
        style: TextStyle(
          fontSize: 10,
          fontWeight: FontWeight.w600,
          color: accent.ink(context),
          height: 1.2,
        ),
      ),
    );
  }
}

class _SmallActionButton extends StatelessWidget {
  const _SmallActionButton({
    required this.label,
    required this.icon,
    required this.accent,
    required this.onTap,
  });

  final String label;
  final IconData icon;
  final AppAccent accent;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final fg = accent.ink(context);
    return Semantics(
      button: true,
      label: label,
      excludeSemantics: true,
      child: Material(
        color: _tint(context, accent),
        shape: const StadiumBorder(),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 36),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 8),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(icon, size: 15, color: fg),
                  const SizedBox(width: 3),
                  Text(
                    label,
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: fg,
                      height: 1.1,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _CycleMetric extends StatelessWidget {
  const _CycleMetric({
    required this.label,
    required this.value,
    required this.accent,
  });

  final String label;
  final String value;
  final AppAccent accent;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: TextStyle(
            fontSize: 10,
            fontWeight: FontWeight.w600,
            color: accent.ink(context).withValues(alpha: 0.85),
          ),
        ),
        const SizedBox(height: 2),
        Text(
          value,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            fontSize: 12.5,
            fontWeight: FontWeight.w700,
            color: _ink(context),
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        ),
      ],
    );
  }
}

class _StarLine extends StatelessWidget {
  const _StarLine({required this.label, required this.value});

  final String label;
  final int value;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          label,
          style: TextStyle(fontSize: 10.5, color: _sub(context)),
        ),
        const SizedBox(width: 3),
        for (var i = 1; i <= 5; i++)
          Icon(
            i <= value ? Icons.star_rounded : Icons.star_outline_rounded,
            size: 12,
            color: i <= value
                ? kStarColor.ink(context)
                : _sub(context).withValues(alpha: 0.35),
          ),
      ],
    );
  }
}

class _StarRatingRow extends StatelessWidget {
  const _StarRatingRow({
    required this.label,
    required this.value,
    required this.onChanged,
  });

  final String label;
  final int value;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        SizedBox(
          width: 52,
          child: Text(
            label,
            style: TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w600,
              color: _ink(context),
            ),
          ),
        ),
        for (var i = 1; i <= 5; i++)
          GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () => onChanged(i),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 6),
              child: Icon(
                i <= value ? Icons.star_rounded : Icons.star_outline_rounded,
                size: 30,
                color: i <= value
                    ? kStarColor.ink(context)
                    : _sub(context).withValues(alpha: 0.35),
              ),
            ),
          ),
      ],
    );
  }
}

class _SheetField extends StatelessWidget {
  const _SheetField({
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
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 8),
        decoration: BoxDecoration(
          color: glassFill(context),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: glassStroke(context)),
        ),
        child: Row(
          children: [
            Icon(icon, size: 16, color: kSexAccent.ink(context)),
            const SizedBox(width: 7),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    label,
                    style: TextStyle(fontSize: 9.5, color: _sub(context)),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    value,
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: _ink(context),
                      fontFeatures: const [FontFeature.tabularFigures()],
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

class _OptionChip extends StatelessWidget {
  const _OptionChip({
    required this.label,
    required this.selected,
    required this.accent,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final AppAccent accent;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: selected,
      label: label,
      excludeSemantics: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 150),
          // 不设 alignment：Container 一旦带 alignment 在 Wrap 的宽松约束下会撑满整行，
          // 每个胶囊被迫独占一行；去掉后按文字宽度自适应，一行排多个。
          constraints: const BoxConstraints(minHeight: 36),
          padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
          decoration: BoxDecoration(
            color: selected ? accent.fill(context) : glassFill(context),
            borderRadius: BorderRadius.circular(18),
            border: Border.all(
              color: selected
                  ? accent.base
                  : glassStroke(context).withValues(alpha: 0.8),
            ),
          ),
          child: Text(
            label,
            style: TextStyle(
              fontSize: 12.5,
              fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
              color: selected ? accent.on(context) : _ink(context),
              height: 1.2,
            ),
          ),
        ),
      ),
    );
  }
}

class _AccentButton extends StatelessWidget {
  const _AccentButton({
    required this.label,
    required this.accent,
    required this.onTap,
  });

  final String label;
  final AppAccent accent;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 44,
      child: ElevatedButton(
        onPressed: onTap,
        style: ElevatedButton.styleFrom(
          backgroundColor: accent.fill(context),
          foregroundColor: accent.on(context),
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(13),
          ),
        ),
        child: Text(
          label,
          style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
        ),
      ),
    );
  }
}
