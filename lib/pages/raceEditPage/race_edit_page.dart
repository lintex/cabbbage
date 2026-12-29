import 'package:cabbbage/components/my_quote_footer.dart';
import 'package:cabbbage/components/my_choice_chip.dart';
import 'package:cabbbage/components/my_input_field.dart';
import 'package:cabbbage/components/my_section_card.dart';
import 'package:cabbbage/controllers/race_extra_controller.dart';
import 'package:cabbbage/controllers/race_record_controller.dart';
import 'package:cabbbage/models/database.dart';
import 'package:cabbbage/models/marathon.dart';
import 'package:cabbbage/models/race_extra.dart';
import 'package:cabbbage/tools/tools.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:cabbbage/theme/app_colors.dart';
import 'package:cabbbage/theme/glass.dart';

/// 马拉松赛事新建 / 编辑页（全字段）。
class RaceEditPage extends StatefulWidget {
  const RaceEditPage({super.key});

  @override
  State<RaceEditPage> createState() => _RaceEditPageState();
}

class _RaceEditPageState extends State<RaceEditPage> {
  late final Database db;
  final RaceExtraController extraCtrl = Get.find<RaceExtraController>();

  final _name = TextEditingController();
  final _start = TextEditingController();
  final _finish = TextEditingController();
  final _hotel = TextEditingController();
  final _pickup = TextEditingController();
  final _bib = TextEditingController();

  Marathon? _editing;
  String _events = '马拉松';
  String _status = '未开始';
  String _lotteryDate = '';
  String _lotteryTime = '';
  String _signupDate = '';
  String _signupTime = '';
  late DateTime _raceDateTime;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    db = Get.find<Database>();
    final now = DateTime.now();
    _raceDateTime = DateTime(now.year, now.month, now.day, 7, 30);

    final args = Get.arguments;
    if (args is Map) {
      final m = args['marathon'];
      if (m is Marathon) {
        _editing = m;
        _name.text = m.name;
        _raceDateTime = m.time ?? _raceDateTime;
        _start.text = m.start ?? '';
        _finish.text = m.finish ?? '';
        _hotel.text = m.hotel ?? '';
        _pickup.text = m.packet ?? '';
        _bib.text = m.bibNumber ?? '';
        final ex = extraCtrl.effectiveExtra(m);
        _events = ex.events.isEmpty
            ? '马拉松'
            : (raceEventTypes.contains(ex.events) ? ex.events : '其他');
        _status = raceStatusOptions.contains(ex.raceStatus)
            ? ex.raceStatus
            : '未开始';
        _lotteryDate = ex.lotteryDate;
        _lotteryTime = ex.lotteryTime;
        _signupDate = ex.signupDeadlineDate;
        _signupTime = ex.signupDeadlineTime;
      }
      final dateArg = args['date'];
      if (m == null && dateArg is String && dateArg.isNotEmpty) {
        final d = DateTime.tryParse(dateArg);
        if (d != null) {
          _raceDateTime =
              DateTime(d.year, d.month, d.day, 7, 30);
        }
      }
    }
  }

  @override
  void dispose() {
    _name.dispose();
    _start.dispose();
    _finish.dispose();
    _hotel.dispose();
    _pickup.dispose();
    _bib.dispose();
    super.dispose();
  }

  String _fmtDate(DateTime d) =>
      '${d.year}-${Tools.pad2(d.month)}-${Tools.pad2(d.day)}';

  String _fmtTime(DateTime d) =>
      '${Tools.pad2(d.hour)}:${Tools.pad2(d.minute)}';

  Future<void> _pickRaceDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _raceDateTime,
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
    );
    if (picked != null && mounted) {
      setState(() {
        _raceDateTime = DateTime(picked.year, picked.month, picked.day,
            _raceDateTime.hour, _raceDateTime.minute);
      });
    }
  }

  Future<void> _pickRaceTime() async {
    final picked = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(
          hour: _raceDateTime.hour, minute: _raceDateTime.minute),
    );
    if (picked != null && mounted) {
      setState(() {
        _raceDateTime = DateTime(_raceDateTime.year, _raceDateTime.month,
            _raceDateTime.day, picked.hour, picked.minute);
      });
    }
  }

  Future<void> _pickLotteryDate() async {
    final initial = DateTime.tryParse(_lotteryDate) ?? _raceDateTime;
    final picked = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
    );
    if (picked != null && mounted) {
      setState(() => _lotteryDate = _fmtDate(picked));
    }
  }

  Future<void> _pickLotteryTime() async {
    var initial = const TimeOfDay(hour: 10, minute: 0);
    if (_lotteryTime.isNotEmpty) {
      final p = _lotteryTime.split(':');
      if (p.length == 2) {
        final h = int.tryParse(p[0]);
        final m = int.tryParse(p[1]);
        if (h != null && m != null) initial = TimeOfDay(hour: h, minute: m);
      }
    }
    final picked = await showTimePicker(context: context, initialTime: initial);
    if (picked != null && mounted) {
      setState(() => _lotteryTime =
          '${Tools.pad2(picked.hour)}:${Tools.pad2(picked.minute)}');
    }
  }

  Future<void> _pickSignupDate() async {
    final initial = DateTime.tryParse(_signupDate) ?? _raceDateTime;
    final picked = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
    );
    if (picked != null && mounted) {
      setState(() => _signupDate = _fmtDate(picked));
    }
  }

  Future<void> _pickSignupTime() async {
    var initial = const TimeOfDay(hour: 23, minute: 59);
    if (_signupTime.isNotEmpty) {
      final p = _signupTime.split(':');
      if (p.length == 2) {
        final h = int.tryParse(p[0]);
        final m = int.tryParse(p[1]);
        if (h != null && m != null) initial = TimeOfDay(hour: h, minute: m);
      }
    }
    final picked = await showTimePicker(context: context, initialTime: initial);
    if (picked != null && mounted) {
      setState(() => _signupTime =
          '${Tools.pad2(picked.hour)}:${Tools.pad2(picked.minute)}');
    }
  }

  void _snack(String title, String msg) {
    Get.snackbar(title, msg,
        duration: const Duration(seconds: 1), snackPosition: SnackPosition.BOTTOM);
  }

  Future<void> _save() async {
    if (_saving) return;
    final name = _name.text.trim();
    if (name.isEmpty) {
      _snack('提示', '请填写赛事名称');
      return;
    }
    setState(() => _saving = true);
    final wasCompleted =
        _editing != null && extraCtrl.statusOf(_editing!) == '已完赛';
    final chosen = chosenFromStatus(_status);
    final extra = RaceExtra(
      events: _events,
      raceStatus: _status,
      lotteryDate: _lotteryDate,
      lotteryTime: _lotteryTime,
      signupDeadlineDate: _signupDate,
      signupDeadlineTime: _signupTime,
    );
    try {
      int id;
      if (_editing != null) {
        id = _editing!.id;
        await db.updateMarathon(
          id,
          name,
          _raceDateTime,
          _start.text.trim(),
          _finish.text.trim(),
          _hotel.text.trim(),
          _pickup.text.trim(),
          _bib.text.trim(),
          chosen,
        );
      } else {
        id = await db.addMarathon(
          name,
          _raceDateTime,
          _start.text.trim(),
          _finish.text.trim(),
          _hotel.text.trim(),
          _pickup.text.trim(),
          _bib.text.trim(),
          chosen,
        );
      }
      extraCtrl.saveExtra(id, extra);
      // 比赛助手标记为「已完赛」时，自动添加到「参赛记录」（按赛事名称 + 日期去重）
      var addedToRecords = false;
      if (_status == '已完赛' &&
          !wasCompleted &&
          Get.isRegistered<RaceRecordController>()) {
        final saved = Marathon()
          ..id = id
          ..name = name
          ..time = _raceDateTime
          ..start = _start.text.trim()
          ..finish = _finish.text.trim()
          ..hotel = _hotel.text.trim()
          ..packet = _pickup.text.trim()
          ..bibNumber = _bib.text.trim()
          ..isChosen = chosen;
        addedToRecords =
            Get.find<RaceRecordController>().addFromMarathon(saved, extra) !=
                null;
      }
      if (!mounted) return;
      _snack(
        _editing != null ? '修改成功' : '添加成功',
        addedToRecords ? '赛事信息已保存，已添加到参赛记录' : '赛事信息已保存',
      );
      Navigator.of(context).pop(true);
    } catch (e) {
      if (mounted) setState(() => _saving = false);
      _snack('保存失败', '$e');
    }
  }

  Widget _label(String text) {
    return Text(
      text,
      style: TextStyle(
        fontSize: 12,
        color: Theme.of(context).colorScheme.tertiary,
      ),
    );
  }

  Widget _chip(String label, bool selected, VoidCallback onTap) =>
      MyChoiceChip(
        label: label,
        selected: selected,
        onTap: onTap,
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        fontSize: 12,
      );

  Widget _pickerBox({
    String label = '',
    required String value,
    required IconData icon,
    required VoidCallback onTap,
  }) {
    final scheme = Theme.of(context).colorScheme;
    return GestureDetector(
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
                    value.isEmpty ? '请选择' : value,
                    style: TextStyle(fontSize: 14, color: scheme.inversePrimary),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final accent = kAccentGreen.ink(context);
    return Scaffold(
      appBar: GlassBar(
        title: Text(_editing != null ? '编辑比赛' : '添加比赛',
            style: const TextStyle(fontSize: 18)),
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
              icon: Icon(Icons.done_rounded, size: 28, color: accent),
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
                _label('赛事名称'),
                const SizedBox(height: 6),
                MyInputField(
                  controller: _name,
                ),
                const SizedBox(height: 14),
                _label('比赛时间'),
                const SizedBox(height: 6),
                Row(
                  children: [
                    Expanded(
                      child: _pickerBox(
                        value: _fmtDate(_raceDateTime),
                        icon: Icons.calendar_today_outlined,
                        onTap: _pickRaceDate,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: _pickerBox(
                        value: _fmtTime(_raceDateTime),
                        icon: Icons.schedule_rounded,
                        onTap: _pickRaceTime,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                _label('比赛类型'),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: raceEventTypes
                      .map((e) => _chip(
                          e, _events == e, () => setState(() => _events = e)))
                      .toList(),
                ),
                const SizedBox(height: 14),
                _label('比赛状态'),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: raceStatusOptions
                      .map((s) => _chip(
                          s, _status == s, () => setState(() => _status = s)))
                      .toList(),
                ),
                const SizedBox(height: 14),
                _label('报名截止时间'),
                const SizedBox(height: 6),
                Row(
                  children: [
                    Expanded(
                      child: _pickerBox(
                        label: '截止日期',
                        value: _signupDate,
                        icon: Icons.event_available_rounded,
                        onTap: _pickSignupDate,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: _pickerBox(
                        label: '截止时间',
                        value: _signupTime,
                        icon: Icons.access_time_rounded,
                        onTap: _pickSignupTime,
                      ),
                    ),
                  ],
                ),
                if (_signupDate.isNotEmpty || _signupTime.isNotEmpty)
                  Align(
                    alignment: Alignment.centerRight,
                    child: TextButton(
                      onPressed: () => setState(() {
                        _signupDate = '';
                        _signupTime = '';
                      }),
                      child: const Text('清除报名截止时间'),
                    ),
                  ),
              ],
            ),
          ),
          MySectionCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Text('抽签信息',
                        style: TextStyle(
                            fontSize: 15, fontWeight: FontWeight.bold)),
                    const Spacer(),
                    Text(
                      _status == '待抽签'
                          ? '状态为待抽签，将在列表显示距抽签提示'
                          : '仅「待抽签」状态使用',
                      style: TextStyle(fontSize: 10, color: scheme.tertiary),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: _pickerBox(
                        label: '抽签日期',
                        value: _lotteryDate,
                        icon: Icons.event_outlined,
                        onTap: _pickLotteryDate,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: _pickerBox(
                        label: '抽签时间',
                        value: _lotteryTime,
                        icon: Icons.access_time_rounded,
                        onTap: _pickLotteryTime,
                      ),
                    ),
                  ],
                ),
                if (_lotteryDate.isNotEmpty || _lotteryTime.isNotEmpty)
                  Align(
                    alignment: Alignment.centerRight,
                    child: TextButton(
                      onPressed: () => setState(() {
                        _lotteryDate = '';
                        _lotteryTime = '';
                      }),
                      child: const Text('清除抽签时间'),
                    ),
                  ),
              ],
            ),
          ),
          MySectionCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('更多比赛信息',
                    style:
                        TextStyle(fontSize: 15, fontWeight: FontWeight.bold)),
                const SizedBox(height: 10),
                MyInputField(controller: _start, label: '比赛起点'),
                const SizedBox(height: 10),
                MyInputField(controller: _finish, label: '比赛终点'),
                const SizedBox(height: 10),
                MyInputField(controller: _hotel, label: '酒店'),
                const SizedBox(height: 10),
                MyInputField(controller: _pickup, label: '领物点'),
                const SizedBox(height: 10),
                MyInputField(
                  controller: _bib,
                  label: '参赛号',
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
                  backgroundColor: kAccentGreen.fill(context),
                  foregroundColor: kAccentGreen.on(context),
                  elevation: 0,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
                onPressed: _saving ? null : _save,
                child: Text(_saving ? '保存中…' : '保存赛事',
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
