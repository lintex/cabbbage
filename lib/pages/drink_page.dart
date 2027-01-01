import 'package:cabbbage/components/app_delete_button.dart';
import 'package:cabbbage/components/my_input_field.dart';
import 'package:cabbbage/components/my_quote_footer.dart';
import 'package:cabbbage/components/my_section_card.dart';
import 'package:cabbbage/controllers/drink_controller.dart';
import 'package:cabbbage/models/drink_models.dart';
import 'package:cabbbage/theme/app_colors.dart';
import 'package:cabbbage/theme/glass.dart';
import 'package:cabbbage/tools/tools.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';

// 页面配色：统一取色调色板 —— 琥珀为主色，评分同为琥珀。
const AppAccent kDrinkAccent = kAccentAmber;
const AppAccent kDrinkStar = kAccentAmber;

Color _ink(BuildContext context) => appInk(context);

Color _sub(BuildContext context) => appSub(context);

Color _tint(BuildContext context, AppAccent accent) =>
    accent.tint(context, lightAlpha: 0.12, darkAlpha: 0.24);

/// 白酒（两）：只允许数字，最多 3 位整数 + 2 位小数。
final TextInputFormatter _decimalInputFormatter =
    TextInputFormatter.withFunction((oldValue, newValue) {
  if (newValue.text.isEmpty) return newValue;
  return RegExp(r'^\d{0,3}(\.\d{0,2})?$').hasMatch(newValue.text)
      ? newValue
      : oldValue;
});

/// 几瓶啤酒：只允许整数，最多 3 位。
final TextInputFormatter _integerInputFormatter =
    TextInputFormatter.withFunction((oldValue, newValue) {
  if (newValue.text.isEmpty) return newValue;
  return RegExp(r'^\d{0,3}$').hasMatch(newValue.text) ? newValue : oldValue;
});

String _trimNum(double v) {
  if (v == v.roundToDouble()) return v.toStringAsFixed(0);
  return v
      .toStringAsFixed(2)
      .replaceFirst(RegExp(r'0+$'), '')
      .replaceFirst(RegExp(r'\.$'), '');
}

enum _DrinkView { list, calendar }

/// 喝酒记录：支持列表与日历两种方式展示。
class DrinkPage extends StatefulWidget {
  const DrinkPage({super.key});

  @override
  State<DrinkPage> createState() => _DrinkPageState();
}

class _DrinkPageState extends State<DrinkPage> {
  final DrinkController c = Get.find<DrinkController>();

  static const List<String> _weekdays = ['一', '二', '三', '四', '五', '六', '日'];

  _DrinkView _view = _DrinkView.list;
  late DateTime _month;
  late String _selectedDate;

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    _month = DateTime(now.year, now.month, 1);
    _selectedDate = Tools.dateStr(0);
    // 支持从全局搜索带日期进入：切到日历视图并定位到当天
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
      _view = _DrinkView.calendar;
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

  Future<void> _openRecordSheet({DrinkRecord? record, String? date}) async {
    final initialDate = record != null
        ? Tools.parseYMD(record.date)
        : Tools.parseYMD(date ?? _selectedDate);
    final result = await showGlassSheet<DrinkRecord>(
      context: context,
      builder: (ctx) => _DrinkEditSheet(
        initial: record,
        initialDate: initialDate,
      ),
    );
    if (result == null) return;
    c.upsertRecord(result);
    if (!mounted) return;
    final d = Tools.parseYMD(result.date);
    if (_view == _DrinkView.calendar) {
      setState(() {
        _selectedDate = result.date;
        _month = DateTime(d.year, d.month, 1);
      });
    }
  }

  Future<void> _confirmDeleteRecord(DrinkRecord record) async {
    final d = Tools.parseYMD(record.date);
    final slot = record.slot;
    final slotLabel = slot != null
        ? ' ${slot.label} ${slot.time}'
        : (record.time.isEmpty ? '' : ' ${record.time}');
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => GlassAlertDialog(
        title: const Text('删除记录'),
        content: Text('确定删除 ${d.month}月${d.day}日$slotLabel 的喝酒记录吗？'),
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

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: const GlassBar(
        title: Text('喝酒记录', style: TextStyle(fontSize: 18)),
        centerTitle: true,
        leading: GlassBackButton(),
      ),
      body: Column(
        children: [
          _buildTopBar(context),
          Expanded(
            child: Obx(
              () => _view == _DrinkView.list
                  ? _buildListView(context)
                  : _buildCalendarView(context),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTopBar(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(18, 8, 18, 4),
      child: Row(
        children: [
          Expanded(
            child: _ViewToggle(
              index: _view.index,
              onChanged: (i) => setState(() => _view = _DrinkView.values[i]),
            ),
          ),
          const SizedBox(width: 10),
          _AddButton(
            onTap: () {
              final date = _view == _DrinkView.calendar
                  ? _selectedDate
                  : Tools.dateStr(0);
              _openRecordSheet(date: date);
            },
          ),
        ],
      ),
    );
  }

  // ------------------------------------------------------------ 列表视图

  Widget _buildListView(BuildContext context) {
    final list = c.recordsNewestFirst;
    if (list.isEmpty) {
      return ListView(
        padding: const EdgeInsets.only(top: 4, bottom: 40),
        children: [
          _buildEmptyState(
            context,
            icon: Icons.sports_bar_rounded,
            title: '还没有喝酒记录',
          ),
          const MyQuoteFooter(),
        ],
      );
    }
    return ListView(
      padding: const EdgeInsets.only(top: 6, bottom: 40),
      children: [
        for (final r in list)
          MySectionCard(
            child: _buildRecordContent(context, r),
          ),
        const MyQuoteFooter(),
      ],
    );
  }

  // ------------------------------------------------------------ 日历视图

  Widget _buildCalendarView(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.only(top: 6, bottom: 40),
      children: [
        _buildCalendarCard(context),
        _buildSelectedDayCard(context),
        const MyQuoteFooter(),
      ],
    );
  }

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
                accent: kDrinkAccent,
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
                            color: kDrinkAccent.ink(context),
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
              _LegendItem(accent: kDrinkAccent, label: '喝酒记录'),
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
    final dayRecords = c.recordsOn(key);
    final hasRecords = dayRecords.isNotEmpty;
    final background = hasRecords
        ? kDrinkAccent.tint(context, lightAlpha: 0.13, darkAlpha: 0.26)
        : (selected
            ? kDrinkAccent.tint(context, lightAlpha: 0.07, darkAlpha: 0.14)
            : glassFill(context));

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
                ? kDrinkAccent.ink(context)
                : (isToday
                    ? kDrinkAccent.base.withValues(alpha: 0.60)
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
                    color: (isToday || selected)
                        ? kDrinkAccent.ink(context)
                        : _sub(context),
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ),
              if (hasRecords)
                Positioned(
                  left: 5,
                  right: 5,
                  bottom: 6,
                  child: _buildCellDrinks(dayRecords.length),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildCellDrinks(int count) {
    const maxShow = 3;
    final children = <Widget>[];
    if (count <= maxShow) {
      for (var i = 0; i < count; i++) {
        children.add(Icon(Icons.sports_bar_rounded,
            size: 9, color: kDrinkAccent.ink(context)));
      }
    } else {
      for (var i = 0; i < maxShow - 1; i++) {
        children.add(Icon(Icons.sports_bar_rounded,
            size: 9, color: kDrinkAccent.ink(context)));
      }
      children.add(Text(
        '+${count - (maxShow - 1)}',
        style: TextStyle(
          fontSize: 7,
          height: 1.0,
          fontWeight: FontWeight.w700,
          color: kDrinkAccent.ink(context),
        ),
      ));
    }
    return Wrap(
      spacing: 1.2,
      runSpacing: 1,
      alignment: WrapAlignment.center,
      children: children,
    );
  }

  Widget _buildSelectedDayCard(BuildContext context) {
    final date = Tools.parseYMD(_selectedDate);
    final dayRecords = c.recordsOn(_selectedDate);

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
                    if (dayRecords.isNotEmpty) ...[
                      const SizedBox(height: 3),
                      Text(
                        '共 ${dayRecords.length} 条记录',
                        style: TextStyle(fontSize: 10.5, color: _sub(context)),
                      ),
                    ],
                  ],
                ),
              ),
              _SmallActionButton(
                label: '记一笔',
                icon: Icons.add_rounded,
                accent: kDrinkAccent,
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
                  '这一天还没有喝酒记录',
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
                    child: Container(
                      padding: const EdgeInsets.fromLTRB(10, 8, 4, 8),
                      decoration: BoxDecoration(
                        color: glassFill(context),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: glassStroke(context).withValues(alpha: 0.55),
                        ),
                      ),
                      child: _buildRecordContent(context, dayRecords[i]),
                    ),
                  ),
              ],
            ),
        ],
      ),
    );
  }

  // ------------------------------------------------------------ 记录内容

  Widget _buildRecordContent(BuildContext context, DrinkRecord r) {
    final d = Tools.parseYMD(r.date);
    final now = DateTime.now();
    final dateLabel = d.year == now.year
        ? '${d.month}月${d.day}日'
        : '${d.year}年${d.month}月${d.day}日';
    final weekday = '周${_weekdays[d.weekday - 1]}';

    final info = <Widget>[];
    if (r.baijiuLiang > 0 || r.baijiuBrand.isNotEmpty) {
      final parts = <String>[
        if (r.baijiuLiang > 0) '${_trimNum(r.baijiuLiang)} 两',
        if (r.baijiuBrand.isNotEmpty) r.baijiuBrand,
      ];
      info.add(_InfoPill(label: '白酒', value: parts.join(' · ')));
    }
    if (r.beerBottles > 0 || r.beerBrand.isNotEmpty) {
      final parts = <String>[
        if (r.beerBottles > 0) '${r.beerBottles} 瓶',
        if (r.beerBrand.isNotEmpty) r.beerBrand,
      ];
      info.add(_InfoPill(label: '啤酒', value: parts.join(' · ')));
    }
    if (r.cost > 0) {
      info.add(_InfoPill(label: '花费', value: '¥${_trimNum(r.cost)}'));
    }

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () => _openRecordSheet(record: r),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Text(
                      dateLabel,
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                        color: _ink(context),
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                    const SizedBox(width: 5),
                    Text(
                      weekday,
                      style: TextStyle(fontSize: 10.5, color: _sub(context)),
                    ),
                    if (r.time.isNotEmpty) ...[
                      const SizedBox(width: 6),
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 6, vertical: 2),
                        decoration: BoxDecoration(
                          color: _tint(context, kDrinkAccent),
                          borderRadius: BorderRadius.circular(7),
                        ),
                        child: Text(
                          r.slot?.display ?? r.time,
                          style: TextStyle(
                            fontSize: 10,
                            fontWeight: FontWeight.w600,
                            color: kDrinkAccent.ink(context),
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                        ),
                      ),
                    ],
                    if (r.place.isNotEmpty) ...[
                      const SizedBox(width: 8),
                      Expanded(
                        child: Row(
                          children: [
                            Icon(Icons.location_on_outlined,
                                size: 13, color: _sub(context)),
                            const SizedBox(width: 2),
                            Flexible(
                              child: Text(
                                r.place,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 11.5,
                                  color: _sub(context),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ],
                ),
                if (info.isNotEmpty) ...[
                  const SizedBox(height: 9),
                  Wrap(
                    spacing: 6,
                    runSpacing: 5,
                    children: info,
                  ),
                ],
                if (r.hosts.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  _PeopleLine(label: '主人家', names: r.hosts),
                ],
                if (r.companions.isNotEmpty) ...[
                  const SizedBox(height: 5),
                  _PeopleLine(label: '跟谁喝', names: r.companions),
                ],
                const SizedBox(height: 8),
                Row(
                  children: [
                    Text(
                      '醉酒程度',
                      style: TextStyle(fontSize: 10.5, color: _sub(context)),
                    ),
                    const SizedBox(width: 5),
                    _ReadonlyStars(value: r.drunkenness, size: 14),
                  ],
                ),
                if (r.note.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.fromLTRB(10, 8, 10, 8),
                    decoration: BoxDecoration(
                      color: glassFill(context),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(
                        color: glassStroke(context).withValues(alpha: 0.45),
                      ),
                    ),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Container(
                          width: 2.5,
                          height: 14,
                          margin: const EdgeInsets.only(top: 2),
                          decoration: BoxDecoration(
                            color: kDrinkAccent.base.withValues(alpha: 0.6),
                            borderRadius: BorderRadius.circular(2),
                          ),
                        ),
                        const SizedBox(width: 7),
                        Expanded(
                          child: Text(
                            r.note,
                            style: TextStyle(
                              fontSize: 11.5,
                              height: 1.45,
                              color: _ink(context),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
        const SizedBox(width: 2),
        AppDeleteButton(
          onPressed: () => _confirmDeleteRecord(r),
          color: _sub(context),
          size: 40,
          iconSize: 18,
        ),
      ],
    );
  }

  Widget _buildEmptyState(
    BuildContext context, {
    required IconData icon,
    required String title,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 48, horizontal: 30),
      child: Column(
        children: [
          Container(
            width: 64,
            height: 64,
            decoration: BoxDecoration(
              color: _tint(context, kDrinkAccent),
              shape: BoxShape.circle,
            ),
            child: Icon(icon, size: 30, color: kDrinkAccent.ink(context)),
          ),
          const SizedBox(height: 12),
          Text(
            title,
            style: TextStyle(
              fontSize: 13.5,
              fontWeight: FontWeight.w600,
              color: _ink(context),
            ),
          ),
        ],
      ),
    );
  }
}

// ------------------------------------------------------------ 记录编辑弹窗

class _DrinkEditSheet extends StatefulWidget {
  const _DrinkEditSheet({this.initial, required this.initialDate});

  final DrinkRecord? initial;
  final DateTime initialDate;

  @override
  State<_DrinkEditSheet> createState() => _DrinkEditSheetState();
}

class _DrinkEditSheetState extends State<_DrinkEditSheet> {
  final DrinkController _controller = Get.find<DrinkController>();

  late DateTime _date;
  late DrinkSlot _slot;
  late List<String> _hosts;
  late List<String> _companions;
  late int _drunkenness;

  late final TextEditingController _place;
  late final TextEditingController _baijiuAmount;
  late final TextEditingController _baijiuBrand;
  late final TextEditingController _beerBottles;
  late final TextEditingController _beerBrand;
  late final TextEditingController _cost;
  late final TextEditingController _note;

  @override
  void initState() {
    super.initState();
    final r = widget.initial;
    final d = r != null ? Tools.parseYMD(r.date) : widget.initialDate;
    _date = DateTime(d.year, d.month, d.day);
    // 已有记录取原时段（旧的没记时段的记录默认晚上）；新记录按当前时刻默认
    final existingSlot = r?.slot;
    if (existingSlot != null) {
      _slot = existingSlot;
    } else if (r != null) {
      _slot = DrinkSlot.evening;
    } else {
      _slot = DrinkSlot.forNow(DateTime.now());
    }
    _hosts = [...?r?.hosts];
    _companions = [...?r?.companions];
    _drunkenness = r?.drunkenness ?? 3;
    _place = TextEditingController(text: r?.place ?? '');
    _baijiuAmount = TextEditingController(
        text: (r != null && r.baijiuLiang > 0) ? _trimNum(r.baijiuLiang) : '');
    _baijiuBrand = TextEditingController(text: r?.baijiuBrand ?? '');
    _beerBottles = TextEditingController(
        text: (r != null && r.beerBottles > 0) ? '${r.beerBottles}' : '');
    _beerBrand = TextEditingController(text: r?.beerBrand ?? '');
    _cost = TextEditingController(
        text: (r != null && r.cost > 0) ? _trimNum(r.cost) : '');
    _note = TextEditingController(text: r?.note ?? '');
  }

  @override
  void dispose() {
    _place.dispose();
    _baijiuAmount.dispose();
    _baijiuBrand.dispose();
    _beerBottles.dispose();
    _beerBrand.dispose();
    _cost.dispose();
    _note.dispose();
    super.dispose();
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _date,
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
    );
    if (picked != null && mounted) {
      setState(() {
        _date = DateTime(picked.year, picked.month, picked.day);
      });
    }
  }

  Future<void> _pickPeople({
    required String title,
    required List<String> current,
    required ValueChanged<List<String>> onDone,
  }) async {
    final result = await showGlassSheet<List<String>>(
      context: context,
      builder: (ctx) => _PeoplePickerSheet(
        title: title,
        initialSelected: current,
        knownPeople: _controller.allPeople,
        onAddPerson: _controller.addPerson,
        // 每次勾选 / 取消都实时同步回编辑表单，不依赖关闭弹窗时的返回值
        onSelectedChanged: (v) {
          if (mounted) setState(() => onDone(List<String>.from(v)));
        },
      ),
    );
    if (result != null && mounted) {
      setState(() => onDone(result));
    }
  }

  void _save() {
    double parseDouble(String text) {
      final v = double.tryParse(text.trim().replaceAll(',', '.')) ?? 0;
      return v < 0 || v.isNaN || v.isInfinite ? 0 : v;
    }

    final bottles = parseDouble(_beerBottles.text).toInt();
    final bai = parseDouble(_baijiuAmount.text);
    final cost = parseDouble(_cost.text);

    Navigator.pop(
      context,
      DrinkRecord(
        id: widget.initial?.id ?? Tools.newId(),
        date: Tools.fmtYMD(_date),
        time: _slot.time,
        hosts: List<String>.from(_hosts),
        companions: List<String>.from(_companions),
        place: _place.text.trim(),
        baijiuLiang: bai,
        baijiuBrand: _baijiuBrand.text.trim(),
        beerBottles: bottles,
        beerBrand: _beerBrand.text.trim(),
        drunkenness: _drunkenness.clamp(1, 5).toInt(),
        cost: cost,
        note: _note.text.trim(),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ConstrainedBox(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.sizeOf(context).height * 0.88,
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
                    widget.initial == null ? '记一笔喝酒记录' : '编辑喝酒记录',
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
            _DateSlotField(
              dateText: '${_date.year}年${_date.month}月${_date.day}日',
              slot: _slot,
              onTapDate: _pickDate,
              onSlotChanged: (s) => setState(() => _slot = s),
            ),
            const SizedBox(height: 10),
            _PeopleField(
              label: '主人家',
              selected: _hosts,
              onTap: () => _pickPeople(
                title: '主人家',
                current: _hosts,
                onDone: (v) => _hosts = v,
              ),
            ),
            const SizedBox(height: 10),
            _PeopleField(
              label: '跟谁喝',
              selected: _companions,
              onTap: () => _pickPeople(
                title: '跟谁喝',
                current: _companions,
                onDone: (v) => _companions = v,
              ),
            ),
            const SizedBox(height: 10),
            MyInputField(
              controller: _place,
              label: '地点',
            ),
            const SizedBox(height: 10),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  flex: 4,
                  child: MyInputField(
                    controller: _baijiuAmount,
                    label: '白酒(两)',
                    keyboardType:
                        const TextInputType.numberWithOptions(decimal: true),
                    inputFormatters: [_decimalInputFormatter],
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  flex: 6,
                  child: MyInputField(
                    controller: _baijiuBrand,
                    label: '白酒牌子',
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  flex: 4,
                  child: MyInputField(
                    controller: _beerBottles,
                    label: '几瓶啤酒',
                    keyboardType: TextInputType.number,
                    inputFormatters: [_integerInputFormatter],
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  flex: 6,
                  child: MyInputField(
                    controller: _beerBrand,
                    label: '啤酒品牌',
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 5),
              decoration: BoxDecoration(
                color: glassFill(context),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: glassStroke(context)),
              ),
              child: _StarRatingRow(
                label: '醉酒程度',
                value: _drunkenness,
                onChanged: (v) => setState(() => _drunkenness = v),
              ),
            ),
            const SizedBox(height: 10),
            MyInputField(
              controller: _cost,
              label: '花费（元）',
              keyboardType:
                  const TextInputType.numberWithOptions(decimal: true),
            ),
            const SizedBox(height: 10),
            MyInputField(
              controller: _note,
              label: '备注',
              maxLines: 3,
              keyboardType: TextInputType.multiline,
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
                    label: '保存记录',
                    accent: kDrinkAccent,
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

// ------------------------------------------------------------ 人名多选弹窗

class _PeoplePickerSheet extends StatefulWidget {
  const _PeoplePickerSheet({
    required this.title,
    required this.initialSelected,
    required this.knownPeople,
    required this.onAddPerson,
    required this.onSelectedChanged,
  });

  final String title;
  final List<String> initialSelected;
  final List<String> knownPeople;
  final ValueChanged<String> onAddPerson;
  final ValueChanged<List<String>> onSelectedChanged;

  @override
  State<_PeoplePickerSheet> createState() => _PeoplePickerSheetState();
}

class _PeoplePickerSheetState extends State<_PeoplePickerSheet> {
  late final TextEditingController _searchCtrl;
  late List<String> _selected;
  final List<String> _extraNames = [];
  String _query = '';

  @override
  void initState() {
    super.initState();
    _selected = [];
    for (final n in widget.initialSelected) {
      final name = n.trim();
      if (name.isNotEmpty && !_selected.contains(name)) _selected.add(name);
    }
    _searchCtrl = TextEditingController();
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  List<String> get _allNames {
    final names = <String>[];
    void add(String raw) {
      final s = raw.trim();
      if (s.isNotEmpty && !names.contains(s)) names.add(s);
    }

    for (final n in widget.knownPeople) {
      add(n);
    }
    for (final n in _extraNames) {
      add(n);
    }
    for (final n in _selected) {
      add(n);
    }
    return names;
  }

  void _toggle(String name) {
    setState(() {
      if (_selected.contains(name)) {
        _selected.remove(name);
      } else {
        _selected.add(name);
      }
    });
    widget.onSelectedChanged(List<String>.from(_selected));
  }

  bool _containsName(String raw) {
    final lower = raw.trim().toLowerCase();
    if (lower.isEmpty) return false;
    return _allNames.any((n) => n.toLowerCase() == lower);
  }

  void _addNewName(String raw) {
    final name = raw.trim();
    if (name.isEmpty) return;
    setState(() {
      final lower = name.toLowerCase();
      String target = name;
      for (final n in _allNames) {
        if (n.toLowerCase() == lower) {
          target = n;
          break;
        }
      }
      if (!_allNames.contains(target)) _extraNames.add(target);
      if (!_selected.contains(target)) _selected.add(target);
      // 新名字立即写入共享名单，主人家 / 跟谁喝两个选择器都能看到
      widget.onAddPerson(target);
      _query = '';
      _searchCtrl.clear();
    });
    widget.onSelectedChanged(List<String>.from(_selected));
  }

  @override
  Widget build(BuildContext context) {
    final allNames = _allNames;
    final q = _query.trim();
    final lower = q.toLowerCase();
    final filtered = q.isEmpty
        ? allNames
        : allNames.where((n) => n.toLowerCase().contains(lower)).toList();
    final hasExact = q.isNotEmpty && _containsName(q);
    final showAdd = q.isNotEmpty && !hasExact;

    final media = MediaQuery.of(context);
    final maxHeight = ((media.size.height - media.viewInsets.bottom) * 0.78)
        .clamp(240.0, 660.0);

    return ConstrainedBox(
      constraints: BoxConstraints(maxHeight: maxHeight),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  widget.title,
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
          if (_selected.isNotEmpty) ...[
            const SizedBox(height: 2),
            ConstrainedBox(
              constraints: const BoxConstraints(maxHeight: 88),
              child: SingleChildScrollView(
                child: Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    for (final n in _selected)
                      _NameChip(
                        name: n,
                        accent: kDrinkAccent,
                        onRemove: () => _toggle(n),
                      ),
                  ],
                ),
              ),
            ),
          ],
          const SizedBox(height: 10),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10),
            decoration: BoxDecoration(
              color: glassFill(context),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: glassStroke(context)),
            ),
            child: Row(
              children: [
                Icon(Icons.search_rounded, size: 18, color: _sub(context)),
                const SizedBox(width: 6),
                Expanded(
                  child: TextField(
                    controller: _searchCtrl,
                    onChanged: (v) => setState(() => _query = v),
                    textInputAction: TextInputAction.done,
                    onSubmitted: (v) {
                      if (v.trim().isNotEmpty && !_containsName(v)) {
                        _addNewName(v);
                      }
                    },
                    cursorColor: kDrinkAccent.ink(context),
                    style: TextStyle(fontSize: 13.5, color: _ink(context)),
                    decoration: InputDecoration(
                      isDense: true,
                      border: InputBorder.none,
                      hintStyle: TextStyle(fontSize: 13, color: _sub(context)),
                      contentPadding:
                          const EdgeInsets.symmetric(vertical: 11),
                    ),
                  ),
                ),
                if (_query.isNotEmpty)
                  GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: () {
                      _searchCtrl.clear();
                      setState(() => _query = '');
                    },
                    child: Padding(
                      padding: const EdgeInsets.all(4),
                      child: Icon(Icons.close_rounded,
                          size: 16, color: _sub(context)),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 8),
          // 人员名单单独滚动，底部「完成」按钮固定不随名单滚动
          Flexible(
            child: SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (showAdd)
                    GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: () => _addNewName(q),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 8),
                        child: Row(
                          children: [
                            Container(
                              width: 22,
                              height: 22,
                              decoration: BoxDecoration(
                                color: _tint(context, kDrinkAccent),
                                borderRadius: BorderRadius.circular(7),
                              ),
                              child: Icon(Icons.add_rounded,
                                  size: 15, color: kDrinkAccent.ink(context)),
                            ),
                            const SizedBox(width: 9),
                            Expanded(
                              child: Text(
                                '添加“$q”',
                                style: TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w600,
                                  color: kDrinkAccent.ink(context),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  Column(
                    children: [
                      for (var i = 0; i < filtered.length; i++) ...[
                        if (i > 0 || showAdd)
                          Divider(
                            height: 1,
                            color: _ink(context).withValues(alpha: 0.07),
                          ),
                        _buildPersonRow(context, filtered[i]),
                      ],
                    ],
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          _AccentButton(
            label: _selected.isEmpty ? '完成' : '完成 · 已选 ${_selected.length} 人',
            accent: kDrinkAccent,
            onTap: () => Navigator.pop(context, List<String>.from(_selected)),
          ),
        ],
      ),
    );
  }

  Widget _buildPersonRow(BuildContext context, String name) {
    final selected = _selected.contains(name);
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () => _toggle(name),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 10),
        child: Row(
          children: [
            Icon(
              selected
                  ? Icons.check_circle_rounded
                  : Icons.radio_button_unchecked_rounded,
              size: 19,
              color: selected
                  ? kDrinkAccent.ink(context)
                  : _sub(context).withValues(alpha: 0.55),
            ),
            const SizedBox(width: 9),
            Expanded(
              child: Text(
                name,
                style: TextStyle(
                  fontSize: 13.5,
                  fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
                  color: _ink(context),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ------------------------------------------------------------ 通用小组件

class _ViewToggle extends StatelessWidget {
  const _ViewToggle({required this.index, required this.onChanged});

  final int index;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 40,
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: glassFill(context),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: glassStroke(context)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _buildTab(context, 0, Icons.view_list_rounded, '列表'),
          _buildTab(context, 1, Icons.calendar_month_rounded, '日历'),
        ],
      ),
    );
  }

  Widget _buildTab(BuildContext context, int i, IconData icon, String label) {
    final selected = index == i;
    return Expanded(
      child: Semantics(
        button: true,
        selected: selected,
        label: '$label视图',
        excludeSemantics: true,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () => onChanged(i),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 160),
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: selected ? kDrinkAccent.fill(context) : Colors.transparent,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(
                  icon,
                  size: 16,
                  color: selected ? kDrinkAccent.on(context) : _sub(context),
                ),
                const SizedBox(width: 5),
                Text(
                  label,
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                    color: selected ? kDrinkAccent.on(context) : _ink(context),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _AddButton extends StatelessWidget {
  const _AddButton({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Container(
        height: 40,
        padding: const EdgeInsets.symmetric(horizontal: 13),
        decoration: BoxDecoration(
          color: kDrinkAccent.fill(context),
          borderRadius: BorderRadius.circular(13),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.add_rounded, size: 17, color: kDrinkAccent.on(context)),
            const SizedBox(width: 2),
            Text(
              '记一笔',
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w700,
                color: kDrinkAccent.on(context),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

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

class _LegendItem extends StatelessWidget {
  const _LegendItem({required this.accent, required this.label});

  final AppAccent accent;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(Icons.sports_bar_rounded, size: 11, color: accent.ink(context)),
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

class _InfoPill extends StatelessWidget {
  const _InfoPill({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final maxWidth = MediaQuery.sizeOf(context).width - 100;
    return Container(
      constraints: BoxConstraints(maxWidth: maxWidth),
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
      decoration: BoxDecoration(
        color: _tint(context, kDrinkAccent),
        borderRadius: BorderRadius.circular(9),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            label,
            style: TextStyle(
              fontSize: 10,
              fontWeight: FontWeight.w500,
              color: _sub(context),
            ),
          ),
          const SizedBox(width: 4),
          Flexible(
            child: Text(
              value,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: _ink(context),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _PeopleLine extends StatelessWidget {
  const _PeopleLine({required this.label, required this.names});

  final String label;
  final List<String> names;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: 46,
          child: Text(
            label,
            style:
                TextStyle(fontSize: 10.5, color: _sub(context), height: 1.35),
          ),
        ),
        Expanded(
          child: Text(
            names.join('、'),
            style: TextStyle(
              fontSize: 12.5,
              height: 1.35,
              color: _ink(context),
            ),
          ),
        ),
      ],
    );
  }
}

class _ReadonlyStars extends StatelessWidget {
  const _ReadonlyStars({required this.value, required this.size});

  final int value;
  final double size;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (var i = 1; i <= 5; i++)
          Icon(
            i <= value ? Icons.star_rounded : Icons.star_outline_rounded,
            size: size,
            color: i <= value
                ? kDrinkStar.ink(context)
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
          width: 58,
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
                size: 28,
                color: i <= value
                    ? kDrinkStar.ink(context)
                    : _sub(context).withValues(alpha: 0.35),
              ),
            ),
          ),
      ],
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

class _DateSlotField extends StatelessWidget {
  const _DateSlotField({
    required this.dateText,
    required this.slot,
    required this.onTapDate,
    required this.onSlotChanged,
  });

  final String dateText;
  final DrinkSlot slot;
  final VoidCallback onTapDate;
  final ValueChanged<DrinkSlot> onSlotChanged;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(11, 8, 11, 10),
      decoration: BoxDecoration(
        color: glassFill(context),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: glassStroke(context)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: onTapDate,
            child: Row(
              children: [
                Icon(Icons.calendar_today_rounded,
                    size: 16, color: kDrinkAccent.ink(context)),
                const SizedBox(width: 7),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '日期',
                        style: TextStyle(fontSize: 9.5, color: _sub(context)),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        dateText,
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
                Icon(Icons.expand_more_rounded,
                    size: 18, color: _sub(context)),
              ],
            ),
          ),
          const SizedBox(height: 9),
          Row(
            children: [
              for (var i = 0; i < DrinkSlot.values.length; i++) ...[
                if (i > 0) const SizedBox(width: 6),
                Expanded(
                  child: _SlotChip(
                    slot: DrinkSlot.values[i],
                    selected: slot == DrinkSlot.values[i],
                    onTap: () => onSlotChanged(DrinkSlot.values[i]),
                  ),
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }
}

class _SlotChip extends StatelessWidget {
  const _SlotChip({
    required this.slot,
    required this.selected,
    required this.onTap,
  });

  final DrinkSlot slot;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final fg = selected ? kDrinkAccent.on(context) : _ink(context);
    return Semantics(
      button: true,
      selected: selected,
      label: slot.display,
      excludeSemantics: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 160),
          padding: const EdgeInsets.symmetric(vertical: 7, horizontal: 4),
          decoration: BoxDecoration(
            color: selected
                ? kDrinkAccent.fill(context)
                : _tint(context, kDrinkAccent),
            borderRadius: BorderRadius.circular(10),
          ),
          child: Column(
            children: [
              Text(
                slot.label,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: fg,
                ),
              ),
              const SizedBox(height: 1),
              Text(
                '${slot.hour}:00',
                style: TextStyle(
                  fontSize: 10,
                  fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
                  color: selected ? fg : _sub(context),
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _PeopleField extends StatelessWidget {
  const _PeopleField({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final List<String> selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.fromLTRB(12, 9, 10, 10),
        decoration: BoxDecoration(
          color: glassFill(context),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: glassStroke(context)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Text(
                  label,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: _ink(context),
                  ),
                ),
                const Spacer(),
                Icon(Icons.expand_more_rounded, size: 18, color: _sub(context)),
              ],
            ),
            if (selected.isNotEmpty) ...[
              const SizedBox(height: 6),
              Wrap(
                spacing: 5,
                runSpacing: 5,
                children: [
                  for (final n in selected)
                    _NameChip(name: n, accent: kDrinkAccent),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _NameChip extends StatelessWidget {
  const _NameChip({
    required this.name,
    required this.accent,
    this.onRemove,
  });

  final String name;
  final AppAccent accent;
  final VoidCallback? onRemove;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.fromLTRB(9, 4, onRemove == null ? 9 : 5, 4),
      decoration: BoxDecoration(
        color: _tint(context, accent),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: accent.base.withValues(alpha: 0.35)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Flexible(
            child: Text(
              name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w600,
                color: _ink(context),
                height: 1.2,
              ),
            ),
          ),
          if (onRemove != null) ...[
            const SizedBox(width: 3),
            Semantics(
              button: true,
              label: '移除 $name',
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: onRemove,
                child: Padding(
                  padding: const EdgeInsets.all(3),
                  child: Icon(Icons.close_rounded,
                      size: 14, color: accent.ink(context)),
                ),
              ),
            ),
          ],
        ],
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
