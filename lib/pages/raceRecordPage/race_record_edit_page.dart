import 'package:cabbbage/components/my_choice_chip.dart';
import 'package:cabbbage/components/my_input_field.dart';
import 'package:cabbbage/components/my_quote_footer.dart';
import 'package:cabbbage/components/my_section_card.dart';
import 'package:cabbbage/controllers/race_record_controller.dart';
import 'package:cabbbage/models/race_record.dart';
import 'package:cabbbage/pages/raceAssistantPage/race_style.dart';
import 'package:cabbbage/theme/app_colors.dart';
import 'package:cabbbage/theme/glass.dart';
import 'package:cabbbage/tools/tools.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';

/// 参赛记录新建 / 编辑页：
/// 比赛项目、省份、城市为单选；赛事类型（原赛事级别）为多选；
/// 完赛比例根据 排名 ÷ 完赛人数（缺失时依次退回项目人数、总人数）自动计算。
class RaceRecordEditPage extends StatefulWidget {
  const RaceRecordEditPage({super.key});

  @override
  State<RaceRecordEditPage> createState() => _RaceRecordEditPageState();
}

class _RaceRecordEditPageState extends State<RaceRecordEditPage> {
  late final RaceRecordController ctrl;
  RaceRecord? _editing;

  final _no = TextEditingController();
  final _name = TextEditingController();
  final _bib = TextEditingController();
  final _finishTime = TextEditingController();
  final _rank = TextEditingController();
  final _finishers = TextEditingController();
  final _eventTotal = TextEditingController();
  final _total = TextEditingController();
  final _fullCount = TextEditingController();
  final _note = TextEditingController();
  final _startPoint = TextEditingController();
  final _endPoint = TextEditingController();
  final _hotel = TextEditingController();
  final _pickup = TextEditingController();

  late DateTime _date;
  String _startTime = '';
  String _project = '';
  String _province = '';
  String _city = '';
  String _shoes = '';
  late List<String> _projectOptions;
  late List<String> _provinceOptions;
  late List<String> _typeOptions;
  final Set<String> _raceTypes = <String>{};
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    ctrl = Get.find<RaceRecordController>();
    _projectOptions = List<String>.from(raceProjectOptions);
    _provinceOptions = List<String>.from(raceProvinceOptions);
    _typeOptions = List<String>.from(raceTypeOptions);

    final now = DateTime.now();
    _date = DateTime(now.year, now.month, now.day);

    final args = Get.arguments;
    if (args is RaceRecord) {
      final r = args;
      _editing = r;
      _no.text = '${r.no}';
      _name.text = r.name;
      _bib.text = r.bib;
      _finishTime.text = r.finishTime;
      _rank.text = r.rank == null ? '' : '${r.rank}';
      _finishers.text = r.finishers == null ? '' : '${r.finishers}';
      _eventTotal.text = r.eventTotal == null ? '' : '${r.eventTotal}';
      _total.text = r.total == null ? '' : '${r.total}';
      _fullCount.text = r.fullCount == null ? '' : '${r.fullCount}';
      _shoes = r.shoes;
      _note.text = r.note;
      _startPoint.text = r.start;
      _endPoint.text = r.finish;
      _hotel.text = r.hotel;
      _pickup.text = r.packet;
      final d = DateTime.tryParse(r.date);
      if (d != null) _date = DateTime(d.year, d.month, d.day);
      _startTime = r.startTime;
      _project = r.event;
      if (_project.isNotEmpty && !_projectOptions.contains(_project)) {
        _projectOptions.add(_project);
      }
      _province = r.province;
      if (_province.isNotEmpty && !_provinceOptions.contains(_province)) {
        _provinceOptions.add(_province);
      }
      _city = r.city;
      for (final t in r.raceTypes) {
        _raceTypes.add(t);
        if (!_typeOptions.contains(t)) _typeOptions.add(t);
      }
    } else {
      _no.text = '${ctrl.nextNo}';
    }
  }

  @override
  void dispose() {
    _no.dispose();
    _name.dispose();
    _bib.dispose();
    _finishTime.dispose();
    _rank.dispose();
    _finishers.dispose();
    _eventTotal.dispose();
    _total.dispose();
    _fullCount.dispose();
    _note.dispose();
    _startPoint.dispose();
    _endPoint.dispose();
    _hotel.dispose();
    _pickup.dispose();
    super.dispose();
  }

  // ---------------------------------------------------------------- 工具方法

  String _fmtDate(DateTime d) =>
      '${d.year}-${Tools.pad2(d.month)}-${Tools.pad2(d.day)}';

  int? _tryInt(TextEditingController c) {
    final s = c.text.trim().replaceAll(',', '').replaceAll('，', '');
    if (s.isEmpty) return null;
    return int.tryParse(s);
  }

  int? _positiveInt(TextEditingController c) {
    final v = _tryInt(c);
    return (v != null && v > 0) ? v : null;
  }

  /// 完赛比例预览：排名 ÷ 完赛人数；无完赛人数时 ÷ 项目人数；再无则 ÷ 总人数。
  (String, String) get _ratioPreview {
    final rank = _tryInt(_rank);
    final finishers = _positiveInt(_finishers);
    final eventTotal = _positiveInt(_eventTotal);
    final total = _positiveInt(_total);
    int? denom;
    var basis = '';
    if (finishers != null) {
      denom = finishers;
      basis = '完赛人数';
    } else if (eventTotal != null) {
      denom = eventTotal;
      basis = '项目人数';
    } else if (total != null) {
      denom = total;
      basis = '总人数';
    }
    if (rank == null || rank < 0 || denom == null) {
      return ('--', '填写排名与人数后自动计算');
    }
    final pct = (rank / denom * 100).round();
    return ('$pct%', '排名 $rank ÷ $basis $denom');
  }

  void _snack(String title, String msg) {
    Get.snackbar(title, msg,
        duration: const Duration(seconds: 1),
        snackPosition: SnackPosition.BOTTOM);
  }

  // ---------------------------------------------------------------- 选择器

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _date,
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
    );
    if (picked != null && mounted) {
      setState(() => _date = DateTime(picked.year, picked.month, picked.day));
    }
  }

  Future<void> _pickTime() async {
    var initial = const TimeOfDay(hour: 7, minute: 30);
    final parts = _startTime.split(':');
    if (parts.length == 2) {
      final h = int.tryParse(parts[0]);
      final m = int.tryParse(parts[1]);
      if (h != null && m != null) initial = TimeOfDay(hour: h, minute: m);
    }
    final picked = await showTimePicker(context: context, initialTime: initial);
    if (picked != null && mounted) {
      setState(() {
        _startTime = '${Tools.pad2(picked.hour)}:${Tools.pad2(picked.minute)}';
      });
    }
  }

  Future<void> _pickProvince() async {
    final res = await showGlassSheet<String>(
      context: context,
      builder: (ctx) => _SingleSelectSheet(
        title: '省份',
        options: _provinceOptions,
        selected: _province,
      ),
    );
    if (res == null || !mounted) return;
    setState(() {
      _province = res;
      if (_city.isNotEmpty && res.isNotEmpty) {
        final cities = raceProvinceCities[res];
        if (cities != null && !cities.contains(_city)) _city = '';
      }
    });
  }

  List<String> _cityOptions() {
    final list = <String>[];
    void add(String c) {
      final s = c.trim();
      if (s.isNotEmpty && !list.contains(s)) list.add(s);
    }

    final cities = raceProvinceCities[_province];
    if (cities != null) {
      for (final c in cities) {
        add(c);
      }
    } else {
      // 未选省份：先列已用过的城市，再补全全部城市（可搜索）
      for (final r in ctrl.records) {
        add(r.city);
      }
      for (final list in raceProvinceCities.values) {
        for (final c in list) {
          add(c);
        }
      }
    }
    add(_city);
    return list;
  }

  Future<void> _pickCity() async {
    final res = await showGlassSheet<String>(
      context: context,
      builder: (ctx) => _SingleSelectSheet(
        title: _province.isEmpty ? '城市' : '城市 · $_province',
        options: _cityOptions(),
        selected: _city,
        allowCustom: true,
      ),
    );
    if (res == null || !mounted) return;
    setState(() => _city = res);
  }

  /// 跑鞋可选项：当前已选的排最前，其次是记住的跑鞋 + 历史记录用过的跑鞋。
  List<String> _shoeOptions() {
    final list = <String>[];
    void add(String s) {
      final v = s.trim();
      if (v.isNotEmpty && !list.contains(v)) list.add(v);
    }

    add(_shoes);
    for (final s in ctrl.allShoeOptions) {
      add(s);
    }
    return list;
  }

  Future<void> _pickShoes() async {
    final res = await showGlassSheet<String>(
      context: context,
      builder: (ctx) => _ShoeSelectSheet(
        options: _shoeOptions(),
        selected: _shoes,
      ),
    );
    if (res == null || !mounted) return;
    if (res.isNotEmpty) ctrl.rememberShoe(res);
    setState(() => _shoes = res);
  }

  // ---------------------------------------------------------------- 保存

  Future<void> _save() async {
    if (_saving) return;
    final no = int.tryParse(_no.text.trim());
    if (no == null || no <= 0) {
      _snack('提示', '请填写有效的第几次比赛');
      return;
    }
    final name = _name.text.trim();
    if (name.isEmpty) {
      _snack('提示', '请填写赛事名称');
      return;
    }
    final duplicated = ctrl.records.any(
      (r) => r.no == no && r.id != _editing?.id,
    );
    if (duplicated) {
      _snack('提示', '第 $no 场已存在，请修改第几次比赛');
      return;
    }

    var invalid = false;
    int? readInt(TextEditingController c) {
      final s = c.text.trim().replaceAll(',', '').replaceAll('，', '');
      if (s.isEmpty) return null;
      final v = int.tryParse(s);
      if (v == null || v < 0) {
        invalid = true;
        return null;
      }
      return v;
    }

    final rank = readInt(_rank);
    final finishers = readInt(_finishers);
    final eventTotal = readInt(_eventTotal);
    final total = readInt(_total);
    final fullCount = readInt(_fullCount);
    if (invalid) {
      _snack('提示', '排名、人数、全马个数请填写非负整数');
      return;
    }

    setState(() => _saving = true);
    final record = RaceRecord(
      id: _editing?.id ?? Tools.newId(),
      no: no,
      name: name,
      date: _fmtDate(_date),
      startTime: _startTime,
      event: _project,
      bib: _bib.text.trim(),
      finishTime: _finishTime.text.trim(),
      rank: rank,
      finishers: finishers,
      eventTotal: eventTotal,
      total: total,
      fullCount: fullCount,
      note: _note.text.trim(),
      shoes: _shoes.trim(),
      province: _province,
      city: _city,
      start: _startPoint.text.trim(),
      finish: _endPoint.text.trim(),
      hotel: _hotel.text.trim(),
      packet: _pickup.text.trim(),
      raceTypes: _typeOptions.where(_raceTypes.contains).toList(),
    );
    try {
      ctrl.upsertRecord(record);
      if (!mounted) return;
      _snack(_editing != null ? '修改成功' : '添加成功', '参赛记录已保存');
      Navigator.of(context).pop(true);
    } catch (e) {
      if (mounted) setState(() => _saving = false);
      _snack('保存失败', '$e');
    }
  }

  // ---------------------------------------------------------------- 组件

  Widget _fieldLabel(String text) {
    return Text(
      text,
      style: TextStyle(
        fontSize: 12,
        color: Theme.of(context).colorScheme.tertiary,
      ),
    );
  }

  Widget _sectionTitle(BuildContext context, IconData icon, String title) {
    return Row(
      children: [
        Container(
          width: 30,
          height: 30,
          decoration: BoxDecoration(
            color: kRaceAccent.tint(context, lightAlpha: 0.12, darkAlpha: 0.20),
            borderRadius: BorderRadius.circular(10),
          ),
          child: Icon(icon, size: 17, color: kRaceAccent.ink(context)),
        ),
        const SizedBox(width: 9),
        Text(
          title,
          style: TextStyle(
            fontSize: 15,
            fontWeight: FontWeight.w700,
            color: raceInk(context),
          ),
        ),
      ],
    );
  }

  Widget _chip(String label, bool selected, VoidCallback onTap) => MyChoiceChip(
        label: label,
        selected: selected,
        onTap: onTap,
        accent: kRaceAccent,
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        fontSize: 12,
      );

  Widget _pickerBox({
    String label = '',
    required String value,
    required IconData icon,
    required VoidCallback onTap,
    VoidCallback? onClear,
  }) {
    final scheme = Theme.of(context).colorScheme;
    final empty = value.trim().isEmpty;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: BoxDecoration(
          color: glassFill(context),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: glassStroke(context)),
        ),
        child: Row(
          children: [
            Icon(icon, size: 16, color: scheme.tertiary),
            const SizedBox(width: 6),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (label.isNotEmpty)
                    Text(label,
                        style: TextStyle(fontSize: 10, color: scheme.tertiary)),
                  Text(
                    empty ? '请选择' : value,
                    style: TextStyle(
                      fontSize: 14,
                      color: empty ? scheme.tertiary : scheme.inversePrimary,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
            if (onClear != null)
              GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: onClear,
                child: Padding(
                  padding: const EdgeInsets.only(left: 6),
                  child: Icon(Icons.close_rounded,
                      size: 16, color: scheme.tertiary),
                ),
              ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final ratio = _ratioPreview;
    return Scaffold(
      appBar: GlassBar(
        title: Text(
          _editing != null ? '编辑参赛记录' : '添加参赛记录',
          style: const TextStyle(fontSize: 18),
        ),
        centerTitle: true,
        leading: const GlassBackButton(),
        actions: [
          if (_saving)
            const Padding(
              padding: EdgeInsets.only(right: 14),
              child: Center(
                child: SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(strokeWidth: 2),
                ),
              ),
            )
          else
            IconButton(
              tooltip: '保存',
              icon: Icon(Icons.done_rounded,
                  size: 28, color: kRaceAccent.ink(context)),
              onPressed: _save,
            ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.only(bottom: 40),
        children: [
          MySectionCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _sectionTitle(context, Icons.event_note_rounded, '赛事信息'),
                const SizedBox(height: 12),
                MyInputField(
                  controller: _no,
                  label: '第几次比赛',
                  keyboardType: TextInputType.number,
                ),
                const SizedBox(height: 10),
                MyInputField(
                  controller: _name,
                  label: '赛事名称',
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      flex: 5,
                      child: _pickerBox(
                        label: '比赛日期',
                        value: _fmtDate(_date),
                        icon: Icons.calendar_today_outlined,
                        onTap: _pickDate,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      flex: 4,
                      child: _pickerBox(
                        label: '起跑时间',
                        value: _startTime,
                        icon: Icons.schedule_rounded,
                        onTap: _pickTime,
                        onClear: _startTime.isEmpty
                            ? null
                            : () => setState(() => _startTime = ''),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                _fieldLabel('比赛项目'),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: _projectOptions
                      .map((e) => _chip(
                          e, _project == e, () => setState(() => _project = e)))
                      .toList(),
                ),
              ],
            ),
          ),
          MySectionCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _sectionTitle(context, Icons.timer_outlined, '成绩与排名'),
                const SizedBox(height: 12),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      flex: 5,
                      child: MyInputField(
                        controller: _finishTime,
                        label: '完赛成绩',
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      flex: 5,
                      child: MyInputField(
                        controller: _rank,
                        label: '排名',
                        keyboardType: TextInputType.number,
                        onChanged: (_) => setState(() {}),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: MyInputField(
                        controller: _finishers,
                        label: '完赛人数',
                        keyboardType: TextInputType.number,
                        onChanged: (_) => setState(() {}),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: MyInputField(
                        controller: _eventTotal,
                        label: '项目人数',
                        keyboardType: TextInputType.number,
                        onChanged: (_) => setState(() {}),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: MyInputField(
                        controller: _total,
                        label: '总人数',
                        keyboardType: TextInputType.number,
                        onChanged: (_) => setState(() {}),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: MyInputField(
                        controller: _fullCount,
                        label: '全马个数',
                        keyboardType: TextInputType.number,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Container(
                  width: double.infinity,
                  padding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                  decoration: BoxDecoration(
                    color: glassFill(context),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: glassStroke(context)),
                  ),
                  child: Row(
                    children: [
                      Icon(Icons.percent_rounded,
                          size: 16, color: kRaceAccent.ink(context)),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              '完赛比例',
                              style: TextStyle(
                                fontSize: 11,
                                color: Theme.of(context).colorScheme.tertiary,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              ratio.$2,
                              style: TextStyle(
                                fontSize: 11.5,
                                color: Theme.of(context).colorScheme.tertiary,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        ratio.$1,
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w800,
                          color: ratio.$1 == '--'
                              ? Theme.of(context).colorScheme.tertiary
                              : kRaceGreen.ink(context),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          MySectionCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _sectionTitle(context, Icons.place_outlined, '地点与安排'),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: _pickerBox(
                        label: '省份',
                        value: _province,
                        icon: Icons.map_outlined,
                        onTap: _pickProvince,
                        onClear: _province.isEmpty
                            ? null
                            : () => setState(() => _province = ''),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: _pickerBox(
                        label: '城市',
                        value: _city,
                        icon: Icons.location_city_rounded,
                        onTap: _pickCity,
                        onClear: _city.isEmpty
                            ? null
                            : () => setState(() => _city = ''),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                MyInputField(
                  controller: _startPoint,
                  label: '起点',
                ),
                const SizedBox(height: 10),
                MyInputField(
                  controller: _endPoint,
                  label: '终点',
                ),
                const SizedBox(height: 10),
                MyInputField(
                  controller: _hotel,
                  label: '酒店',
                ),
                const SizedBox(height: 10),
                MyInputField(
                  controller: _pickup,
                  label: '领物点',
                ),
              ],
            ),
          ),
          MySectionCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _sectionTitle(context, Icons.style_outlined, '其他'),
                const SizedBox(height: 12),
                MyInputField(
                  controller: _bib,
                  label: '参赛号',
                ),
                const SizedBox(height: 10),
                _pickerBox(
                  label: '跑鞋',
                  value: _shoes,
                  icon: Icons.directions_run_rounded,
                  onTap: _pickShoes,
                  onClear: _shoes.isEmpty
                      ? null
                      : () => setState(() => _shoes = ''),
                ),
                const SizedBox(height: 14),
                _fieldLabel('赛事类型（可多选）'),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: _typeOptions.map((t) {
                    final selected = _raceTypes.contains(t);
                    return _chip(t, selected, () {
                      setState(() {
                        if (selected) {
                          _raceTypes.remove(t);
                        } else {
                          _raceTypes.add(t);
                        }
                      });
                    });
                  }).toList(),
                ),
                const SizedBox(height: 12),
                MyInputField(
                  controller: _note,
                  label: '备注',
                  maxLines: 3,
                  keyboardType: TextInputType.multiline,
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(18, 16, 18, 0),
            child: SizedBox(
              height: 50,
              child: ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: kRaceAccent.fill(context),
                  foregroundColor: kRaceAccent.on(context),
                  elevation: 0,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
                onPressed: _saving ? null : _save,
                child: Text(_saving ? '保存中…' : '保存记录',
                    style: const TextStyle(fontSize: 16)),
              ),
            ),
          ),
          // 随机语录：列表最后一项，随页面滚动
          const MyQuoteFooter(),
        ],
      ),
    );
  }
}

/// 底部弹窗里的单选列表（省份 / 城市）：
/// 支持搜索；城市还允许直接输入候选项之外的名称，仍只保存一个值。
class _SingleSelectSheet extends StatefulWidget {
  const _SingleSelectSheet({
    required this.title,
    required this.options,
    required this.selected,
    this.allowCustom = false,
  });

  final String title;
  final List<String> options;
  final String selected;
  final bool allowCustom;

  @override
  State<_SingleSelectSheet> createState() => _SingleSelectSheetState();
}

class _SingleSelectSheetState extends State<_SingleSelectSheet> {
  final TextEditingController _search = TextEditingController();
  String _query = '';

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final ink = appInk(context);
    final sub = appSub(context);
    final q = _query.trim();
    final filtered = q.isEmpty
        ? widget.options
        : widget.options.where((o) => o.contains(q)).toList();
    final showCustom =
        widget.allowCustom && q.isNotEmpty && !widget.options.contains(q);
    final border = OutlineInputBorder(
      borderRadius: BorderRadius.circular(10),
      borderSide: BorderSide(color: glassStroke(context)),
    );
    return ConstrainedBox(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.sizeOf(context).height * 0.72,
      ),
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
                    color: ink,
                  ),
                ),
              ),
              IconButton(
                visualDensity: VisualDensity.compact,
                onPressed: () => Navigator.pop(context),
                icon: Icon(Icons.close_rounded, color: sub),
              ),
            ],
          ),
          if (widget.options.length > 12 || widget.allowCustom) ...[
            const SizedBox(height: 4),
            TextField(
              controller: _search,
              onChanged: (v) => setState(() => _query = v),
              style: TextStyle(fontSize: 14, color: ink),
              decoration: InputDecoration(
                isDense: true,
                filled: true,
                fillColor: glassFill(context),
                prefixIcon: Icon(Icons.search_rounded, size: 18, color: sub),
                prefixIconConstraints:
                    const BoxConstraints(minWidth: 36, minHeight: 36),
                contentPadding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
                border: border,
                enabledBorder: border,
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(10),
                  borderSide: BorderSide(color: kRaceAccent.base, width: 1.6),
                ),
              ),
            ),
          ],
          const SizedBox(height: 8),
          Flexible(
            child: ListView(
              shrinkWrap: true,
              children: [
                if (widget.selected.isNotEmpty)
                  ListTile(
                    dense: true,
                    visualDensity: VisualDensity.compact,
                    leading: Icon(Icons.clear_rounded, size: 18, color: sub),
                    title: Text('清除选择',
                        style: TextStyle(fontSize: 14, color: sub)),
                    onTap: () => Navigator.pop(context, ''),
                  ),
                if (showCustom)
                  ListTile(
                    dense: true,
                    visualDensity: VisualDensity.compact,
                    leading: Icon(Icons.add_rounded,
                        size: 18, color: kRaceAccent.ink(context)),
                    title: Text(
                      '使用「$q」',
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        color: kRaceAccent.ink(context),
                      ),
                    ),
                    onTap: () => Navigator.pop(context, q),
                  ),
                ...filtered.map((o) {
                  final selected = o == widget.selected;
                  return ListTile(
                    dense: true,
                    visualDensity: VisualDensity.compact,
                    selected: selected,
                    leading: Icon(
                      selected
                          ? Icons.radio_button_checked_rounded
                          : Icons.radio_button_unchecked_rounded,
                      size: 18,
                      color: selected ? kRaceAccent.ink(context) : sub,
                    ),
                    title: Text(
                      o,
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight:
                            selected ? FontWeight.w700 : FontWeight.w400,
                        color: selected ? kRaceAccent.ink(context) : ink,
                      ),
                    ),
                    onTap: () => Navigator.pop(context, o),
                  );
                }),
                if (filtered.isEmpty && !showCustom)
                  Padding(
                    padding: const EdgeInsets.all(16),
                    child: Center(
                      child: Text(
                        '没有匹配的选项',
                        style: TextStyle(fontSize: 12, color: sub),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// 跑鞋单选弹窗：列出记住的跑鞋，点一下直接选中；
/// 底部可添加新跑鞋，添加一次后以后直接单选，不用再输入名字。
class _ShoeSelectSheet extends StatefulWidget {
  const _ShoeSelectSheet({required this.options, required this.selected});

  final List<String> options;
  final String selected;

  @override
  State<_ShoeSelectSheet> createState() => _ShoeSelectSheetState();
}

class _ShoeSelectSheetState extends State<_ShoeSelectSheet> {
  final TextEditingController _newShoe = TextEditingController();

  @override
  void dispose() {
    _newShoe.dispose();
    super.dispose();
  }

  void _submitNew() {
    final name = _newShoe.text.trim();
    if (name.isEmpty) return;
    Navigator.pop(context, name);
  }

  @override
  Widget build(BuildContext context) {
    final ink = appInk(context);
    final sub = appSub(context);
    final border = OutlineInputBorder(
      borderRadius: BorderRadius.circular(10),
      borderSide: BorderSide(color: glassStroke(context)),
    );
    return ConstrainedBox(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.sizeOf(context).height * 0.72,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  '跑鞋',
                  style: TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w700,
                    color: ink,
                  ),
                ),
              ),
              IconButton(
                visualDensity: VisualDensity.compact,
                onPressed: () => Navigator.pop(context),
                icon: Icon(Icons.close_rounded, color: sub),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Flexible(
            child: ListView(
              shrinkWrap: true,
              children: [
                if (widget.selected.isNotEmpty)
                  ListTile(
                    dense: true,
                    visualDensity: VisualDensity.compact,
                    leading: Icon(Icons.clear_rounded, size: 18, color: sub),
                    title: Text('清除选择',
                        style: TextStyle(fontSize: 14, color: sub)),
                    onTap: () => Navigator.pop(context, ''),
                  ),
                ...widget.options.map((o) {
                  final selected = o == widget.selected;
                  return ListTile(
                    dense: true,
                    visualDensity: VisualDensity.compact,
                    selected: selected,
                    leading: Icon(
                      selected
                          ? Icons.radio_button_checked_rounded
                          : Icons.radio_button_unchecked_rounded,
                      size: 18,
                      color: selected ? kRaceAccent.ink(context) : sub,
                    ),
                    title: Text(
                      o,
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight:
                            selected ? FontWeight.w700 : FontWeight.w400,
                        color: selected ? kRaceAccent.ink(context) : ink,
                      ),
                    ),
                    onTap: () => Navigator.pop(context, o),
                  );
                }),
                if (widget.options.isEmpty)
                  Padding(
                    padding: const EdgeInsets.all(16),
                    child: Center(
                      child: Text(
                        '还没有跑鞋，在下面添加一双吧',
                        style: TextStyle(fontSize: 12, color: sub),
                      ),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _newShoe,
                  textInputAction: TextInputAction.done,
                  onChanged: (_) => setState(() {}),
                  onSubmitted: (_) => _submitNew(),
                  style: TextStyle(fontSize: 14, color: ink),
                  decoration: InputDecoration(
                    isDense: true,
                    filled: true,
                    fillColor: glassFill(context),
                    hintText: '添加新跑鞋名称',
                    hintStyle: TextStyle(fontSize: 13, color: sub),
                    contentPadding: const EdgeInsets.symmetric(
                        horizontal: 12, vertical: 10),
                    border: border,
                    enabledBorder: border,
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(10),
                      borderSide:
                          BorderSide(color: kRaceAccent.base, width: 1.6),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              FilledButton(
                onPressed: _newShoe.text.trim().isEmpty ? null : _submitNew,
                style: FilledButton.styleFrom(
                  backgroundColor: kRaceAccent.fill(context),
                  foregroundColor: kRaceAccent.on(context),
                  disabledBackgroundColor: glassFill(context),
                  disabledForegroundColor: sub,
                  elevation: 0,
                  padding: const EdgeInsets.symmetric(
                      horizontal: 16, vertical: 12),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
                child: const Text('添加', style: TextStyle(fontSize: 14)),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
