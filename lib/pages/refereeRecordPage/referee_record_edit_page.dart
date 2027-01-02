import 'package:cabbbage/components/my_choice_chip.dart';
import 'package:cabbbage/components/my_input_field.dart';
import 'package:cabbbage/components/my_quote_footer.dart';
import 'package:cabbbage/components/my_section_card.dart';
import 'package:cabbbage/components/race_select_sheet.dart';
import 'package:cabbbage/controllers/referee_record_controller.dart';
import 'package:cabbbage/models/referee_record.dart';
import 'package:cabbbage/pages/raceAssistantPage/race_style.dart';
import 'package:cabbbage/theme/app_colors.dart';
import 'package:cabbbage/theme/glass.dart';
import 'package:cabbbage/tools/tools.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';

/// 执裁记录新建 / 编辑页：
/// 只保留赛事基本信息（赛事名称、日期、起跑时间、比赛项目、省份 / 城市、
/// 赛事类型、备注），不记录成绩与参赛相关字段。
class RefereeRecordEditPage extends StatefulWidget {
  const RefereeRecordEditPage({super.key});

  @override
  State<RefereeRecordEditPage> createState() => _RefereeRecordEditPageState();
}

class _RefereeRecordEditPageState extends State<RefereeRecordEditPage> {
  static const AppAccent _accent = kAccentPurple;

  late final RefereeRecordController ctrl;
  RefereeRecord? _editing;

  final _no = TextEditingController();
  final _name = TextEditingController();
  final _note = TextEditingController();

  late DateTime _date;
  String _startTime = '';
  String _project = '';
  String _province = '';
  String _city = '';
  late List<String> _projectOptions;
  late List<String> _provinceOptions;
  late List<String> _typeOptions;
  final Set<String> _raceTypes = <String>{};
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    ctrl = Get.find<RefereeRecordController>();
    _projectOptions = List<String>.from(RefereeRecord.projectOptions);
    _provinceOptions = List<String>.from(RefereeRecord.provinceOptions);
    _typeOptions = List<String>.from(RefereeRecord.typeOptions);

    final now = DateTime.now();
    _date = DateTime(now.year, now.month, now.day);

    final args = Get.arguments;
    if (args is RefereeRecord) {
      final r = args;
      _editing = r;
      _no.text = '${r.no}';
      _name.text = r.name;
      _note.text = r.note;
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
    _note.dispose();
    super.dispose();
  }

  // ---------------------------------------------------------------- 工具方法

  String _fmtDate(DateTime d) =>
      '${d.year}-${Tools.pad2(d.month)}-${Tools.pad2(d.day)}';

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
      builder: (ctx) => RaceSelectSheet(
        title: '省份',
        options: _provinceOptions,
        selected: _province,
      ),
    );
    if (res == null || !mounted) return;
    setState(() {
      _province = res;
      if (_city.isNotEmpty && res.isNotEmpty) {
        final cities = RefereeRecord.provinceCities[res];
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

    final cities = RefereeRecord.provinceCities[_province];
    if (cities != null) {
      for (final c in cities) {
        add(c);
      }
    } else {
      for (final r in ctrl.records) {
        add(r.city);
      }
      for (final list in RefereeRecord.provinceCities.values) {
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
      builder: (ctx) => RaceSelectSheet(
        title: _province.isEmpty ? '城市' : '城市 · $_province',
        options: _cityOptions(),
        selected: _city,
        allowCustom: true,
      ),
    );
    if (res == null || !mounted) return;
    setState(() => _city = res);
  }

  // ---------------------------------------------------------------- 保存

  Future<void> _save() async {
    if (_saving) return;
    final no = int.tryParse(_no.text.trim());
    if (no == null || no <= 0) {
      _snack('提示', '请填写有效的第几次执裁');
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
      _snack('提示', '第 $no 场已存在，请修改第几次执裁');
      return;
    }

    setState(() => _saving = true);
    final record = RefereeRecord(
      id: _editing?.id ?? Tools.newId(),
      no: no,
      name: name,
      date: _fmtDate(_date),
      startTime: _startTime,
      event: _project,
      province: _province,
      city: _city,
      note: _note.text.trim(),
      raceTypes: _typeOptions.where(_raceTypes.contains).toList(),
    );
    try {
      ctrl.upsertRecord(record);
      if (!mounted) return;
      _snack(_editing != null ? '修改成功' : '添加成功', '执裁记录已保存');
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
            color: _accent.tint(context, lightAlpha: 0.12, darkAlpha: 0.20),
            borderRadius: BorderRadius.circular(10),
          ),
          child: Icon(icon, size: 17, color: _accent.ink(context)),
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
        accent: _accent,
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
    return Scaffold(
      appBar: GlassBar(
        title: Text(
          _editing != null ? '编辑执裁记录' : '添加执裁记录',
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
                  size: 28, color: _accent.ink(context)),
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
                  label: '第几次执裁',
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
                _sectionTitle(context, Icons.place_outlined, '地点与类型'),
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
                  backgroundColor: _accent.fill(context),
                  foregroundColor: _accent.on(context),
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
          const MyQuoteFooter(),
        ],
      ),
    );
  }
}
