import 'package:cabbbage/components/my_date_selector.dart';
import 'package:cabbbage/components/my_input_field.dart';
import 'package:cabbbage/components/my_line_chart.dart';
import 'package:cabbbage/components/my_section_card.dart';
import 'package:cabbbage/components/my_quote_footer.dart';
import 'package:cabbbage/controllers/health_controller.dart';
import 'package:cabbbage/models/health_models.dart';
import 'package:cabbbage/tools/tools.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';

/// 锻炼记录：每天一条（俯卧撑/仰卧起坐/深蹲/哑铃弯举/跑步/骑行 + 备注）
class ExerciseTab extends StatefulWidget {
  const ExerciseTab({super.key});

  @override
  State<ExerciseTab> createState() => _ExerciseTabState();
}

class _ExerciseTabState extends State<ExerciseTab> {
  final HealthController c = Get.find<HealthController>();
  String _date = Tools.dateStr(0);

  final _pushups = TextEditingController();
  final _situps = TextEditingController();
  final _squats = TextEditingController();
  final _curl = TextEditingController();
  final _run = TextEditingController();
  final _ride = TextEditingController();
  final _note = TextEditingController();

  static const Color _cPush = Color(0xFFe8736a);
  static const Color _cSit = Color(0xFFf0a44a);
  static const Color _cSquat = Color(0xFF4a90d9);
  static const Color _cCurl = Color(0xFF9b59b6);
  static const Color _cRun = Color(0xFFe74c3c);
  static const Color _cRide = Color(0xFF08C160);

  @override
  void initState() {
    super.initState();
    _loadForDate(_date);
  }

  @override
  void dispose() {
    _pushups.dispose();
    _situps.dispose();
    _squats.dispose();
    _curl.dispose();
    _run.dispose();
    _ride.dispose();
    _note.dispose();
    super.dispose();
  }

  void _loadForDate(String date) {
    final rec = c.exerciseOf(date);
    _pushups.text = rec != null ? '${rec.pushups}' : '';
    _situps.text = rec != null ? '${rec.situps}' : '';
    _squats.text = rec != null ? '${rec.squats}' : '';
    _curl.text = rec != null ? '${rec.curl}' : '';
    _run.text = rec != null ? '${rec.run}' : '';
    _ride.text = rec != null ? '${rec.ride}' : '';
    _note.text = rec?.note ?? '';
  }

  int _toInt(TextEditingController ctl) => int.tryParse(ctl.text.trim()) ?? 0;
  double _toDouble(TextEditingController ctl) =>
      double.tryParse(ctl.text.trim()) ?? 0;

  void _selectDate(String d) {
    setState(() {
      _date = d;
      _loadForDate(d);
    });
  }

  void _submit() {
    final pushups = _toInt(_pushups).clamp(0, 99999).toInt();
    final situps = _toInt(_situps).clamp(0, 99999).toInt();
    final squats = _toInt(_squats).clamp(0, 99999).toInt();
    final curl = _toInt(_curl).clamp(0, 99999).toInt();
    final run = _toDouble(_run).clamp(0.0, 9999.0).toDouble();
    final ride = _toDouble(_ride).clamp(0.0, 9999.0).toDouble();
    final note = _note.text.trim();
    if (pushups == 0 &&
        situps == 0 &&
        squats == 0 &&
        curl == 0 &&
        run == 0 &&
        ride == 0) {
      Get.snackbar('提示', '至少填一项锻炼数据',
          duration: const Duration(seconds: 1),
          snackPosition: SnackPosition.BOTTOM);
      return;
    }
    final existed = c.exerciseOf(_date) != null;
    c.upsertExercise(ExerciseRecord(
      date: _date,
      pushups: pushups,
      situps: situps,
      squats: squats,
      curl: curl,
      run: run,
      ride: ride,
      note: note,
    ));
    Get.snackbar(
      existed ? '已更新' : '已记录',
      '${Tools.fmtMD(_date)} 的锻炼数据已保存',
      duration: const Duration(seconds: 1),
      snackPosition: SnackPosition.BOTTOM,
    );
  }

  Future<void> _confirmDelete(String date) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('删除记录'),
        content: Text('确定删除 ${Tools.fmtMD(date)} 的锻炼记录吗？'),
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
      c.deleteExercise(date);
      if (mounted) {
        setState(() {
          if (_date == date) _loadForDate(date);
        });
      }
    }
  }

  double _avg(List<double> vals) {
    if (vals.isEmpty) return 0;
    var sum = 0.0;
    for (final v in vals) {
      sum += v;
    }
    return sum / vals.length;
  }

  Widget _legend(List<Map<String, dynamic>> items) {
    return Wrap(
      spacing: 12,
      runSpacing: 4,
      children: items
          .map((it) => Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 8,
                    height: 8,
                    decoration: BoxDecoration(
                      color: it['color'] as Color,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                  const SizedBox(width: 4),
                  Text(
                    '${it['name']} 均${(it['avg'] as double).toStringAsFixed(1)}',
                    style: TextStyle(
                      fontSize: 10,
                      color: Theme.of(context).colorScheme.tertiary,
                    ),
                  ),
                ],
              ))
          .toList(),
    );
  }

  Widget _numField(
      TextEditingController controller, String label, {bool decimal = false}) {
    return Expanded(
      child: Padding(
        padding: const EdgeInsets.only(right: 8, bottom: 10),
        child: MyInputField(
          controller: controller,
          label: label,
          keyboardType: TextInputType.numberWithOptions(decimal: decimal),
          textAlign: TextAlign.center,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return ListView(
      padding: const EdgeInsets.only(bottom: 40),
      children: [
        MySectionCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('记录锻炼',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
              const SizedBox(height: 10),
              MyDateSelector(value: _date, onChanged: _selectDate),
              const SizedBox(height: 14),
              Row(children: [
                _numField(_pushups, '俯卧撑'),
                _numField(_situps, '仰卧起坐'),
                _numField(_squats, '深蹲'),
                _numField(_curl, '哑铃弯举'),
              ]),
              Row(children: [
                _numField(_run, '跑步 km', decimal: true),
                _numField(_ride, '骑行 km', decimal: true),
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: MyInputField(
                      controller: _note,
                      label: '备注',
                      hint: '状态、感受…',
                    ),
                  ),
                ),
              ]),
              const SizedBox(height: 4),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: scheme.surface,
                    foregroundColor: scheme.inversePrimary,
                    elevation: 0,
                    padding: const EdgeInsets.symmetric(vertical: 13),
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12)),
                  ),
                  onPressed: _submit,
                  child: const Text('保存当天锻炼'),
                ),
              ),
              const SizedBox(height: 6),
              Text(
                '每天一条；切换日期会自动回填当天已有记录，再次保存即覆盖。',
                style: TextStyle(fontSize: 11, color: scheme.tertiary),
              ),
            ],
          ),
        ),
        MySectionCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('近 30 天曲线',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
              const SizedBox(height: 8),
              Obx(() {
                final cutoff = Tools.dateStr(-29);
                final list = c.exercises
                    .where((e) => e.date.compareTo(cutoff) >= 0)
                    .toList();
                if (list.isEmpty) {
                  return SizedBox(
                    height: 100,
                    child: Center(
                      child: Text('暂无锻炼记录，先记一条吧',
                          style:
                              TextStyle(fontSize: 12, color: scheme.tertiary)),
                    ),
                  );
                }
                final labels = list.map((e) => Tools.fmtMD(e.date)).toList();
                final pushVals =
                    list.map((e) => e.pushups.toDouble()).toList();
                final sitVals = list.map((e) => e.situps.toDouble()).toList();
                final squatVals = list.map((e) => e.squats.toDouble()).toList();
                final curlVals = list.map((e) => e.curl.toDouble()).toList();
                final runVals = list.map((e) => e.run).toList();
                final rideVals = list.map((e) => e.ride).toList();
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('力量训练（各线按自身峰值归一）',
                        style:
                            TextStyle(fontSize: 12, color: scheme.tertiary)),
                    const SizedBox(height: 4),
                    _legend([
                      {'name': '俯卧撑', 'color': _cPush, 'avg': _avg(pushVals)},
                      {'name': '仰卧起坐', 'color': _cSit, 'avg': _avg(sitVals)},
                      {'name': '深蹲', 'color': _cSquat, 'avg': _avg(squatVals)},
                      {'name': '哑铃弯举', 'color': _cCurl, 'avg': _avg(curlVals)},
                    ]),
                    MyLineChart(
                      height: 140,
                      labels: labels,
                      normalizeEach: true,
                      showAvg: true,
                      showDots: false,
                      showYAxis: false,
                      series: [
                        LineSeries(name: '俯卧撑', color: _cPush, values: pushVals),
                        LineSeries(name: '仰卧起坐', color: _cSit, values: sitVals),
                        LineSeries(name: '深蹲', color: _cSquat, values: squatVals),
                        LineSeries(name: '哑铃弯举', color: _cCurl, values: curlVals),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Text('有氧训练（各线按自身峰值归一）',
                        style:
                            TextStyle(fontSize: 12, color: scheme.tertiary)),
                    const SizedBox(height: 4),
                    _legend([
                      {'name': '跑步', 'color': _cRun, 'avg': _avg(runVals)},
                      {'name': '骑行', 'color': _cRide, 'avg': _avg(rideVals)},
                    ]),
                    MyLineChart(
                      height: 140,
                      labels: labels,
                      normalizeEach: true,
                      showAvg: true,
                      showDots: false,
                      showYAxis: false,
                      series: [
                        LineSeries(name: '跑步', color: _cRun, values: runVals),
                        LineSeries(name: '骑行', color: _cRide, values: rideVals),
                      ],
                    ),
                  ],
                );
              }),
            ],
          ),
        ),
        MySectionCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Obx(() => Row(children: [
                    const Text('历史记录',
                        style: TextStyle(
                            fontSize: 16, fontWeight: FontWeight.bold)),
                    const Spacer(),
                    Text('${c.exercises.length} 条',
                        style: TextStyle(fontSize: 12, color: scheme.tertiary)),
                  ])),
              const SizedBox(height: 6),
              Obx(() {
                final list = c.exercises;
                if (list.isEmpty) {
                  return Padding(
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    child: Text('还没有锻炼记录',
                        style: TextStyle(fontSize: 12, color: scheme.tertiary)),
                  );
                }
                final children = <Widget>[];
                for (var i = list.length - 1; i >= 0; i--) {
                  final rec = list[i];
                  final parts = <String>[];
                  if (rec.pushups > 0) parts.add('俯卧撑${rec.pushups}');
                  if (rec.situps > 0) parts.add('仰卧起坐${rec.situps}');
                  if (rec.squats > 0) parts.add('深蹲${rec.squats}');
                  if (rec.curl > 0) parts.add('弯举${rec.curl}');
                  if (rec.run > 0) parts.add('跑步${rec.run}km');
                  if (rec.ride > 0) parts.add('骑行${rec.ride}km');
                  children.add(InkWell(
                    onTap: () {
                      setState(() {
                        _date = rec.date;
                        _loadForDate(rec.date);
                      });
                    },
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 6),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(rec.date,
                                    style: TextStyle(
                                        fontSize: 14,
                                        color: scheme.inversePrimary)),
                                const SizedBox(height: 2),
                                Text(
                                  parts.isEmpty ? '无数据' : parts.join(' · '),
                                  style: TextStyle(
                                      fontSize: 12, color: scheme.tertiary),
                                ),
                                if (rec.note.isNotEmpty) ...[
                                  const SizedBox(height: 2),
                                  Text(rec.note,
                                      style: TextStyle(
                                          fontSize: 11,
                                          color: scheme.tertiary)),
                                ],
                              ],
                            ),
                          ),
                          IconButton(
                            visualDensity: VisualDensity.compact,
                            icon: const Icon(Icons.delete_outline, size: 20),
                            onPressed: () => _confirmDelete(rec.date),
                          ),
                        ],
                      ),
                    ),
                  ));
                }
                return Column(children: children);
              }),
            ],
          ),
        ),
        // 随机语录：列表最后一项，随页面滚动
        const MyQuoteFooter(),
      ],
    );
  }
}
