import 'dart:async';

import 'package:cabbbage/components/my_input_field.dart';
import 'package:cabbbage/components/my_line_chart.dart';
import 'package:cabbbage/components/my_quote_footer.dart';
import 'package:cabbbage/components/my_section_card.dart';
import 'package:cabbbage/controllers/health_controller.dart';
import 'package:cabbbage/models/health_models.dart';
import 'package:cabbbage/pages/healthPage/health_style.dart';
import 'package:cabbbage/theme/app_colors.dart';
import 'package:cabbbage/services/step_counter_service.dart';
import 'package:cabbbage/theme/glass.dart';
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
  int _chartMode = 0; // 0 力量 / 1 有氧

  final _pushups = TextEditingController();
  final _situps = TextEditingController();
  final _squats = TextEditingController();
  final _curl = TextEditingController();
  final _run = TextEditingController();
  final _ride = TextEditingController();
  final _note = TextEditingController();
  Timer? _saveTimer;

  @override
  void initState() {
    super.initState();
    _loadForDate(_date);
  }

  @override
  void dispose() {
    _saveTimer?.cancel();
    _autoSave(rebuild: false);
    _pushups.dispose();
    _situps.dispose();
    _squats.dispose();
    _curl.dispose();
    _run.dispose();
    _ride.dispose();
    _note.dispose();
    super.dispose();
  }

  /// 输入框显示文本：整数不带小数点（0.0 显示为 0）。
  String _fieldText(num v) =>
      v == v.roundToDouble() ? v.toStringAsFixed(0) : '$v';

  void _loadForDate(String date) {
    final rec = c.exerciseOf(date);
    _pushups.text = rec != null ? _fieldText(rec.pushups) : '';
    _situps.text = rec != null ? _fieldText(rec.situps) : '';
    _squats.text = rec != null ? _fieldText(rec.squats) : '';
    _curl.text = rec != null ? _fieldText(rec.curl) : '';
    _run.text = rec != null ? _fieldText(rec.run) : '';
    _ride.text = rec != null ? _fieldText(rec.ride) : '';
    _note.text = rec?.note ?? '';
  }

  int _toInt(TextEditingController ctl) => int.tryParse(ctl.text.trim()) ?? 0;
  double _toDouble(TextEditingController ctl) =>
      double.tryParse(ctl.text.trim()) ?? 0;

  void _selectDate(String d) {
    _flushAutoSave();
    setState(() {
      _date = d;
      _loadForDate(d);
    });
  }

  /// 输入变化后延迟自动保存，避免每次按键都写存储与触发同步
  void _scheduleAutoSave() {
    _saveTimer?.cancel();
    _saveTimer = Timer(const Duration(milliseconds: 500), () {
      _saveTimer = null;
      _autoSave();
    });
  }

  /// 切换日期 / 离开页面前把未落盘的改动立即保存
  void _flushAutoSave() {
    if (_saveTimer == null) return;
    _saveTimer!.cancel();
    _saveTimer = null;
    _autoSave(rebuild: false);
  }

  /// 页面数据变化时自动保存当天锻炼记录；全部为 0 时不生成空记录
  void _autoSave({bool rebuild = true}) {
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
      return;
    }
    final old = c.exerciseOf(_date);
    final oldSteps = old?.steps ?? 0;
    if (old != null &&
        old.pushups == pushups &&
        old.situps == situps &&
        old.squats == squats &&
        old.curl == curl &&
        old.run == run &&
        old.ride == ride &&
        old.note == note &&
        old.steps == oldSteps) {
      return;
    }
    c.upsertExercise(ExerciseRecord(
      date: _date,
      pushups: pushups,
      situps: situps,
      squats: squats,
      curl: curl,
      run: run,
      ride: ride,
      note: note,
      steps: oldSteps,
    ));
    if (rebuild && mounted) setState(() {});
  }

  Future<void> _confirmDelete(String date) async {
    final ok = await confirmHealthDelete(context, date, '锻炼');
    if (ok) {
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

  List<HealthLegendChip> _metricChips(ExerciseRecord rec) {
    final chips = <HealthLegendChip>[];
    if (rec.pushups > 0) {
      chips.add(HealthLegendChip(
          label: '俯卧撑 ${rec.pushups}', accent: kExercisePush));
    }
    if (rec.situps > 0) {
      chips.add(HealthLegendChip(
          label: '仰卧起坐 ${rec.situps}', accent: kExerciseSit));
    }
    if (rec.squats > 0) {
      chips.add(HealthLegendChip(label: '深蹲 ${rec.squats}', accent: kExerciseSquat));
    }
    if (rec.curl > 0) {
      chips.add(HealthLegendChip(label: '弯举 ${rec.curl}', accent: kExerciseCurl));
    }
    if (rec.run > 0) {
      chips.add(HealthLegendChip(
          label: '跑步 ${healthTrimNum(rec.run)}km', accent: kExerciseRun));
    }
    if (rec.ride > 0) {
      chips.add(HealthLegendChip(
          label: '骑行 ${healthTrimNum(rec.ride)}km', accent: kExerciseRide));
    }
    if (rec.steps > 0) {
      chips.add(
          HealthLegendChip(label: '步数 ${rec.steps}', accent: kStepColor));
    }
    return chips;
  }

  Widget _groupTitle(BuildContext context, String text) {
    return Text(
      text,
      style: TextStyle(
        fontSize: 12,
        fontWeight: FontWeight.w600,
        color: healthSub(context),
      ),
    );
  }

  Widget _trendBody(BuildContext context, List<ExerciseRecord> list) {
    final labels = list.map((e) => Tools.fmtMD(e.date)).toList();
    if (_chartMode == 0) {
      final pushVals = list.map((e) => e.pushups.toDouble()).toList();
      final sitVals = list.map((e) => e.situps.toDouble()).toList();
      final squatVals = list.map((e) => e.squats.toDouble()).toList();
      final curlVals = list.map((e) => e.curl.toDouble()).toList();
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              HealthLegendChip(
                  label: '俯卧撑',
                  accent: kExercisePush,
                  value: '均 ${_avg(pushVals).toStringAsFixed(1)}'),
              HealthLegendChip(
                  label: '仰卧起坐',
                  accent: kExerciseSit,
                  value: '均 ${_avg(sitVals).toStringAsFixed(1)}'),
              HealthLegendChip(
                  label: '深蹲',
                  accent: kExerciseSquat,
                  value: '均 ${_avg(squatVals).toStringAsFixed(1)}'),
              HealthLegendChip(
                  label: '哑铃弯举',
                  accent: kExerciseCurl,
                  value: '均 ${_avg(curlVals).toStringAsFixed(1)}'),
            ],
          ),
          const SizedBox(height: 10),
          HealthChartPanel(
            child: MyLineChart(
              height: 150,
              labels: labels,
              normalizeEach: true,
              showAvg: true,
              showDots: false,
              showYAxis: false,
              series: [
                LineSeries(name: '俯卧撑', color: kExercisePush.ink(context), values: pushVals),
                LineSeries(name: '仰卧起坐', color: kExerciseSit.ink(context), values: sitVals),
                LineSeries(name: '深蹲', color: kExerciseSquat.ink(context), values: squatVals),
                LineSeries(name: '哑铃弯举', color: kExerciseCurl.ink(context), values: curlVals),
              ],
            ),
          ),
          const SizedBox(height: 6),
          Text(
            '四条曲线按各自峰值归一化，虚线为均值',
            style: TextStyle(fontSize: 10, color: healthSub(context)),
          ),
        ],
      );
    }
    final runVals = list.map((e) => e.run).toList();
    final rideVals = list.map((e) => e.ride).toList();
    if (_chartMode == 2) {
      final stepVals = list.map((e) => e.steps.toDouble()).toList();
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              HealthLegendChip(
                  label: '每日步数',
                  accent: kStepColor,
                  value: '均 ${_avg(stepVals).toStringAsFixed(0)} 步'),
            ],
          ),
          const SizedBox(height: 10),
          HealthChartPanel(
            child: MyLineChart(
              height: 150,
              labels: labels,
              showAvg: true,
              showDots: false,
              showYAxis: false,
              series: [
                LineSeries(name: '步数', color: kStepColor.ink(context), values: stepVals),
              ],
            ),
          ),
          const SizedBox(height: 6),
          Text(
            '手机自动读取的每日步数，虚线为均值',
            style: TextStyle(fontSize: 10, color: healthSub(context)),
          ),
        ],
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: [
            HealthLegendChip(
                label: '跑步',
                accent: kExerciseRun,
                value: '均 ${_avg(runVals).toStringAsFixed(1)} km'),
            HealthLegendChip(
                label: '骑行',
                accent: kExerciseRide,
                value: '均 ${_avg(rideVals).toStringAsFixed(1)} km'),
          ],
        ),
        const SizedBox(height: 10),
        HealthChartPanel(
          child: MyLineChart(
            height: 150,
            labels: labels,
            normalizeEach: true,
            showAvg: true,
            showDots: false,
            showYAxis: false,
            series: [
              LineSeries(name: '跑步', color: kExerciseRun.ink(context), values: runVals),
              LineSeries(name: '骑行', color: kExerciseRide.ink(context), values: rideVals),
            ],
          ),
        ),
        const SizedBox(height: 6),
        Text(
          '两条曲线按各自峰值归一化，虚线为均值',
          style: TextStyle(fontSize: 10, color: healthSub(context)),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final hasRecord = c.exerciseOf(_date) != null;
    return ListView(
      padding: const EdgeInsets.only(bottom: 40),
      children: [
        _DailyStepsCard(controller: c),
        MySectionCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              HealthCardHeader(
                icon: Icons.fitness_center_rounded,
                title: '记录锻炼',
                trailing: HealthPill(
                  text: '${Tools.fmtMD(_date)} ${hasRecord ? '已记录' : '未记录'}',
                  accent: hasRecord ? kHealthAccent : kAccentGrey,
                  icon: hasRecord ? Icons.check_circle_rounded : null,
                ),
              ),
              const SizedBox(height: 12),
              HealthDateBar(value: _date, onChanged: _selectDate),
              const SizedBox(height: 16),
              _groupTitle(context, '力量训练'),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: HealthMetricField(
                      controller: _pushups,
                      onChanged: (_) => _scheduleAutoSave(),
                      label: '俯卧撑',
                      accent: kExercisePush,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: HealthMetricField(
                      controller: _situps,
                      onChanged: (_) => _scheduleAutoSave(),
                      label: '仰卧起坐',
                      accent: kExerciseSit,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: HealthMetricField(
                      controller: _squats,
                      onChanged: (_) => _scheduleAutoSave(),
                      label: '深蹲',
                      accent: kExerciseSquat,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: HealthMetricField(
                      controller: _curl,
                      onChanged: (_) => _scheduleAutoSave(),
                      label: '哑铃弯举',
                      accent: kExerciseCurl,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              _groupTitle(context, '有氧训练'),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: HealthMetricField(
                      controller: _run,
                      onChanged: (_) => _scheduleAutoSave(),
                      label: '跑步',
                      accent: kExerciseRun,
                      unit: 'km',
                      decimal: true,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: HealthMetricField(
                      controller: _ride,
                      onChanged: (_) => _scheduleAutoSave(),
                      label: '骑行',
                      accent: kExerciseRide,
                      unit: 'km',
                      decimal: true,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              MyInputField(
                controller: _note,
                label: '备注',
                onChanged: (_) => _scheduleAutoSave(),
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
                  const Expanded(
                    child: HealthCardHeader(
                      icon: Icons.insights_rounded,
                      title: '近 30 天趋势',
                    ),
                  ),
                  HealthMiniToggle(
                    labels: const ['力量', '有氧', '步数'],
                    index: _chartMode,
                    onChanged: (i) => setState(() => _chartMode = i),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Obx(() {
                final cutoff = Tools.dateStr(-29);
                var list = c.exercises
                    .where((e) => e.date.compareTo(cutoff) >= 0)
                    .toList();
                if (_chartMode == 0) {
                  // 力量趋势只取有力量训练记录的日期，避免每日步数记录里的 0 拉低均值
                  list = list
                      .where((e) =>
                          e.pushups + e.situps + e.squats + e.curl > 0)
                      .toList();
                } else if (_chartMode == 1) {
                  // 有氧趋势只取有跑步/骑行记录的日期
                  list = list.where((e) => e.run + e.ride > 0).toList();
                } else {
                  // 步数趋势只取有步数的日期
                  list = list.where((e) => e.steps > 0).toList();
                }
                if (list.isEmpty) {
                  return const HealthEmpty(
                    icon: Icons.insights_rounded,
                    text: '暂无锻炼记录，先记一条吧',
                  );
                }
                return _trendBody(context, list);
              }),
            ],
          ),
        ),
        MySectionCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Obx(() => HealthCardHeader(
                    icon: Icons.history_rounded,
                    title: '历史记录',
                    trailing: HealthPill(
                      text: '${c.exercises.length} 条',
                      accent: kAccentGrey,
                    ),
                  )),
              const SizedBox(height: 8),
              Obx(() {
                final list = c.exercises;
                if (list.isEmpty) {
                  return const HealthEmpty(
                    icon: Icons.fitness_center_rounded,
                    text: '还没有锻炼记录',
                  );
                }
                final children = <Widget>[];
                for (var i = list.length - 1; i >= 0; i--) {
                  final rec = list[i];
                  final selected = rec.date == _date;
                  final rel = healthRelativeDay(rec.date);
                  children.add(GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: () {
                      setState(() {
                        _date = rec.date;
                        _loadForDate(rec.date);
                      });
                    },
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                          vertical: 7, horizontal: 4),
                      decoration: BoxDecoration(
                        color: selected
                            ? kHealthAccent.tint(context)
                            : Colors.transparent,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          HealthDateBadge(date: rec.date),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Text(
                                      healthWeekday(rec.date),
                                      style: TextStyle(
                                        fontSize: 13.5,
                                        fontWeight: FontWeight.w600,
                                        color: healthInk(context),
                                      ),
                                    ),
                                    if (rel.isNotEmpty) ...[
                                      const SizedBox(width: 5),
                                      Text(
                                        rel,
                                        style: TextStyle(
                                          fontSize: 10.5,
                                          fontWeight: FontWeight.w600,
                                          color: kHealthAccent.ink(context),
                                        ),
                                      ),
                                    ],
                                  ],
                                ),
                                const SizedBox(height: 5),
                                Wrap(
                                  spacing: 5,
                                  runSpacing: 4,
                                  children: _metricChips(rec),
                                ),
                                if (rec.note.isNotEmpty) ...[
                                  const SizedBox(height: 5),
                                  Row(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Padding(
                                        padding: const EdgeInsets.only(top: 1),
                                        child: Icon(
                                          Icons.notes_rounded,
                                          size: 12,
                                          color: healthSub(context),
                                        ),
                                      ),
                                      const SizedBox(width: 3),
                                      Expanded(
                                        child: Text(
                                          rec.note,
                                          style: TextStyle(
                                            fontSize: 11,
                                            color: healthSub(context),
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ],
                              ],
                            ),
                          ),
                          const SizedBox(width: 4),
                          HealthDeleteButton(
                            onPressed: () => _confirmDelete(rec.date),
                          ),
                        ],
                      ),
                    ),
                  ));
                  if (i > 0) children.add(const HealthRowDivider());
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

/// 每日步数卡片：从手机计步传感器读取今日步数并自动保存到当天锻炼记录。
class _DailyStepsCard extends StatelessWidget {
  const _DailyStepsCard({required this.controller});

  final HealthController controller;

  String _formatSteps(int n) {
    final s = n.toString();
    final b = StringBuffer();
    for (var i = 0; i < s.length; i++) {
      if (i > 0 && (s.length - i) % 3 == 0) b.write(',');
      b.write(s[i]);
    }
    return b.toString();
  }

  Future<void> _openCalibrateDialog(BuildContext context, int initialSteps) async {
    final ctl = TextEditingController(
      text: initialSteps > 0 ? '$initialSteps' : '',
    );
    await showDialog<void>(
      context: context,
      builder: (ctx) => GlassAlertDialog(
        title: const Text('校准今日步数'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            MyInputField(
              controller: ctl,
              keyboardType: TextInputType.number,
              autofocus: true,
            ),
            const SizedBox(height: 8),
            Text(
              '校准后会在该数值基础上自动累加之后的计步增量',
              style: TextStyle(fontSize: 12, color: healthSub(ctx)),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('取消'),
          ),
          TextButton(
            onPressed: () {
              final v = int.tryParse(ctl.text.trim());
              if (v == null) return;
              Navigator.pop(ctx);
              controller.calibrateTodaySteps(v);
            },
            child: const Text('确定'),
          ),
        ],
      ),
    );
    ctl.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MySectionCard(
      child: Obx(() {
        final today = Tools.dateStr(0);
        final steps = controller.exerciseOf(today)?.steps ?? 0;
        final hint = controller.stepHint.value;
        final denied = controller.stepPermissionDenied.value;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const HealthCardHeader(
              icon: Icons.directions_walk_rounded,
              title: '每日步数',
              accent: kStepColor,
              trailing: HealthPill(
                text: '手机步数',
                accent: kStepColor,
                icon: Icons.phone_android_rounded,
              ),
            ),
            const SizedBox(height: 10),
            Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(
                  _formatSteps(steps),
                  style: TextStyle(
                    fontSize: 32,
                    fontWeight: FontWeight.w800,
                    height: 1.0,
                    color: healthInk(context),
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.only(left: 4, bottom: 3),
                  child: Text(
                    '步',
                    style: TextStyle(fontSize: 12, color: healthSub(context)),
                  ),
                ),
                const Spacer(),
                if (controller.stepSyncing.value)
                  Padding(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                    child: SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: kHealthAccent.fill(context),
                      ),
                    ),
                  )
                else
                  TextButton.icon(
                    onPressed: () => controller.syncTodaySteps(
                      requestPermission: true,
                      forceRequest: true,
                    ),
                    icon: const Icon(Icons.refresh_rounded, size: 16),
                    label: const Text('刷新步数'),
                    style: TextButton.styleFrom(
                      foregroundColor: kHealthAccent.ink(context),
                      visualDensity: VisualDensity.compact,
                      padding: const EdgeInsets.symmetric(horizontal: 8),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              hint.isEmpty ? '从手机计步传感器读取，自动保存到当天锻炼数据' : hint,
              style: TextStyle(fontSize: 10.5, color: healthSub(context)),
            ),
            if (!denied)
              Align(
                alignment: Alignment.centerLeft,
                child: TextButton(
                  onPressed: controller.stepSyncing.value
                      ? null
                      : () => _openCalibrateDialog(context, steps),
                  style: TextButton.styleFrom(
                    padding: EdgeInsets.zero,
                    minimumSize: const Size(0, 28),
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  ),
                  child: Text(
                    '校准今日步数',
                    style: TextStyle(
                        fontSize: 11.5, color: kHealthAccent.ink(context)),
                  ),
                ),
              ),
            if (denied)
              Align(
                alignment: Alignment.centerLeft,
                child: TextButton(
                  onPressed: StepCounterService.openAppSettings,
                  style: TextButton.styleFrom(
                    padding: EdgeInsets.zero,
                    minimumSize: const Size(0, 28),
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  ),
                  child: Text(
                    '去系统设置开启「运动与健身」权限',
                    style: TextStyle(
                        fontSize: 11.5, color: kHealthAccent.ink(context)),
                  ),
                ),
              ),
          ],
        );
      }),
    );
  }
}