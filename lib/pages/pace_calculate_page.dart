import 'package:cabbbage/components/my_app_bar.dart';
import 'package:cabbbage/components/my_quote_footer.dart';
import 'package:cabbbage/components/my_input_field.dart';
import 'package:cabbbage/components/my_section_card.dart';
import 'package:cabbbage/components/my_segmented_tabs.dart';
import 'package:cabbbage/tools/pace_math.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:cabbbage/theme/app_colors.dart';
import 'package:cabbbage/theme/glass.dart';

/// 配速工具：Tab1 配速计算器（时间 ↔ 配速 ↔ 时速），Tab2 配速员分段表。
class PaceCalculatePage extends StatefulWidget {
  const PaceCalculatePage({super.key});

  @override
  State<PaceCalculatePage> createState() => _PaceCalculatePageState();
}

class _PaceCalculatePageState extends State<PaceCalculatePage> {
  int _tab = 0;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: const MyAppBar(title: '配速工具'),
      body: Column(
        children: [
          MySegmentedTabs(
            labels: const ['配速计算', '配速员分段'],
            index: _tab,
            onChanged: (i) => setState(() => _tab = i),
          ),
          Expanded(
            child: IndexedStack(
              index: _tab,
              children: const [
                _PaceCalculatorTab(),
                _PacerTab(),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// ============================================================
// Tab 1：配速计算器
// ============================================================
class _PaceCalculatorTab extends StatefulWidget {
  const _PaceCalculatorTab();

  @override
  State<_PaceCalculatorTab> createState() => _PaceCalculatorTabState();
}

class _PaceCalculatorTabState extends State<_PaceCalculatorTab> {
  double _distance = 42.195;
  final _h = TextEditingController(text: '3');
  final _m = TextEditingController(text: '30');
  final _s = TextEditingController(text: '0');
  final _paceMin = TextEditingController();
  final _paceSec = TextEditingController();
  final _speed = TextEditingController();

  @override
  void initState() {
    super.initState();
    _calcFromTime(silent: true);
  }

  @override
  void dispose() {
    _h.dispose();
    _m.dispose();
    _s.dispose();
    _paceMin.dispose();
    _paceSec.dispose();
    _speed.dispose();
    super.dispose();
  }

  String _fmtDistance(double d) {
    if (d == d.roundToDouble()) return d.toStringAsFixed(1);
    return d.toString();
  }

  void _setTimeFields(PaceInfo info) {
    final total = info.totalSeconds.round();
    _h.text = '${total ~/ 3600}';
    _m.text = '${(total % 3600) ~/ 60}';
    _s.text = '${total % 60}';
  }

  void _setPaceFields(PaceInfo info) {
    final paceRounded = info.paceSecondsPerKm.round();
    _paceMin.text = '${paceRounded ~/ 60}';
    _paceSec.text = '${paceRounded % 60}';
  }

  void _setSpeedField(PaceInfo info) {
    _speed.text = info.speedKmh.toStringAsFixed(2);
  }

  void _snack(String msg) {
    Get.snackbar('提示', msg,
        duration: const Duration(seconds: 1),
        snackPosition: SnackPosition.BOTTOM);
  }

  void _calcFromTime({bool silent = false}) {
    final h = int.tryParse(_h.text.trim()) ?? 0;
    final m = int.tryParse(_m.text.trim()) ?? 0;
    final s = int.tryParse(_s.text.trim()) ?? 0;
    if (m > 59 || s > 59) {
      if (!silent) _snack('分钟和秒需小于 60');
      return;
    }
    final total = totalSecondsFromHms(h, m, s);
    if (total <= 0) return;
    final info = paceFromTotalSeconds(_distance, total.toDouble());
    if (info == null) return;
    _setPaceFields(info);
    _setSpeedField(info);
  }

  void _calcFromPace() {
    final pm = int.tryParse(_paceMin.text.trim()) ?? 0;
    final ps = int.tryParse(_paceSec.text.trim()) ?? 0;
    if (pm < 0 || ps < 0 || ps > 59) {
      _snack('配速秒数需小于 60');
      return;
    }
    final paceSec = pm * 60 + ps;
    if (paceSec <= 0) return;
    final info = paceFromPaceSeconds(_distance, paceSec.toDouble());
    if (info == null) return;
    _setTimeFields(info);
    _setSpeedField(info);
  }

  void _calcFromSpeed() {
    final speed = double.tryParse(_speed.text.trim()) ?? 0;
    if (speed <= 0) return;
    final info = paceFromSpeedKmh(_distance, speed);
    if (info == null) return;
    _setTimeFields(info);
    _setPaceFields(info);
  }

  void _recalc() {
    final h = int.tryParse(_h.text.trim()) ?? 0;
    final m = int.tryParse(_m.text.trim()) ?? 0;
    final s = int.tryParse(_s.text.trim()) ?? 0;
    if (totalSecondsFromHms(h, m, s) > 0) {
      _calcFromTime(silent: true);
    } else {
      _calcFromPace();
    }
  }

  void _setDistance(double d) {
    setState(() => _distance = d);
    _recalc();
  }

  void _setTargetTime(int h, int m, int s) {
    _h.text = '$h';
    _m.text = '$m';
    _s.text = '$s';
    _calcFromTime(silent: true);
    setState(() {});
  }

  Future<void> _showCustomDistance() async {
    final ctl = TextEditingController(text: _fmtDistance(_distance));
    await showDialog<void>(
      context: context,
      builder: (ctx) => GlassAlertDialog(
        title: const Text('自定义距离'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            MyInputField(
              controller: ctl,
              hint: '输入公里数，如 30',
              keyboardType:
                  const TextInputType.numberWithOptions(decimal: true),
              autofocus: true,
            ),
            const SizedBox(height: 8),
            Text(
              '支持小数，范围 0.1 ~ 1000 km',
              style: TextStyle(
                  fontSize: 11, color: Theme.of(ctx).colorScheme.tertiary),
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
              final d = double.tryParse(ctl.text.trim());
              if (d == null || d <= 0 || d > 1000) {
                Get.snackbar('提示', '请输入有效的距离（0.1 ~ 1000 km）',
                    duration: const Duration(seconds: 1),
                    snackPosition: SnackPosition.BOTTOM);
                return;
              }
              Navigator.pop(ctx);
              _setDistance(d);
            },
            child: const Text('确定'),
          ),
        ],
      ),
    );
    ctl.dispose();
  }

  Widget _chip(String label, bool selected, VoidCallback onTap) {
    final scheme = Theme.of(context).colorScheme;
    final accentFill = kAccentGreen.fill(context);
    final accentOn = kAccentGreen.on(context);
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(
          color: selected ? accentFill : scheme.surface,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(
              color: selected ? kAccentGreen.base : scheme.outline),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 12,
            fontWeight: selected ? FontWeight.bold : FontWeight.normal,
            color: selected ? accentOn : scheme.inversePrimary,
          ),
        ),
      ),
    );
  }

  String _summaryText() {
    final pm = int.tryParse(_paceMin.text.trim()) ?? -1;
    final ps = int.tryParse(_paceSec.text.trim()) ?? -1;
    if (pm < 0 || ps < 0) return '输入距离与时间后自动计算配速和时速';
    return '平均配速 ${formatPace((pm * 60 + ps).toDouble())} /km · 时速 ${_speed.text} km/h';
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final distances = <double>[42.195, 21.0975, 10.0, 5.0];
    final distanceLabels = <String>['全马', '半马', '10公里', '5公里'];
    return ListView(
      padding: const EdgeInsets.only(bottom: 40),
      children: [
        MySectionCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Text('跑步距离',
                      style: TextStyle(
                          fontSize: 16, fontWeight: FontWeight.bold)),
                  const Spacer(),
                  Text('${_fmtDistance(_distance)} km',
                      style: TextStyle(
                          fontSize: 13,
                          color: scheme.tertiary)),
                ],
              ),
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (var i = 0; i < distances.length; i++)
                    _chip(distanceLabels[i],
                        (_distance - distances[i]).abs() < 1e-6, () {
                      _setDistance(distances[i]);
                    }),
                  _chip(
                    '自定义',
                    !distances
                        .any((d) => (_distance - d).abs() < 1e-6),
                    _showCustomDistance,
                  ),
                ],
              ),
            ],
          ),
        ),
        MySectionCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('完赛时间 ↔ 配速',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
              const SizedBox(height: 4),
              Text('修改任意一栏，其余自动联动计算',
                  style: TextStyle(fontSize: 11, color: scheme.tertiary)),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: MyInputField(
                      controller: _h,
                      label: '小时',
                      keyboardType: TextInputType.number,
                      textAlign: TextAlign.center,
                      onChanged: (_) {
                        _calcFromTime();
                        setState(() {});
                      },
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: MyInputField(
                      controller: _m,
                      label: '分钟',
                      keyboardType: TextInputType.number,
                      textAlign: TextAlign.center,
                      onChanged: (_) {
                        _calcFromTime();
                        setState(() {});
                      },
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: MyInputField(
                      controller: _s,
                      label: '秒',
                      keyboardType: TextInputType.number,
                      textAlign: TextAlign.center,
                      onChanged: (_) {
                        _calcFromTime();
                        setState(() {});
                      },
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Text('快捷目标时间',
                  style: TextStyle(fontSize: 12, color: scheme.tertiary)),
              const SizedBox(height: 6),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  _chip('4:00', false, () => _setTargetTime(4, 0, 0)),
                  _chip('3:30', false, () => _setTargetTime(3, 30, 0)),
                  _chip('3:00', false, () => _setTargetTime(3, 0, 0)),
                  _chip('2:30', false, () => _setTargetTime(2, 30, 0)),
                ],
              ),
              const SizedBox(height: 14),
              Divider(color: scheme.outline, height: 1),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: MyInputField(
                      controller: _paceMin,
                      label: '配速·分',
                      keyboardType: TextInputType.number,
                      textAlign: TextAlign.center,
                      onChanged: (_) {
                        _calcFromPace();
                        setState(() {});
                      },
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: MyInputField(
                      controller: _paceSec,
                      label: '配速·秒',
                      keyboardType: TextInputType.number,
                      textAlign: TextAlign.center,
                      onChanged: (_) {
                        _calcFromPace();
                        setState(() {});
                      },
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: MyInputField(
                      controller: _speed,
                      label: '时速 km/h',
                      keyboardType:
                          const TextInputType.numberWithOptions(decimal: true),
                      textAlign: TextAlign.center,
                      onChanged: (_) {
                        _calcFromSpeed();
                        setState(() {});
                      },
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              Container(
                width: double.infinity,
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                decoration: BoxDecoration(
                  color: glassFill(context),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(
                  _summaryText(),
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.bold,
                    color: scheme.inversePrimary,
                  ),
                ),
              ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(24, 12, 24, 0),
          child: Text(
            '配速 = 每公里用时；时速 = 每小时跑的公里数，两者互为倒数换算。',
            style: TextStyle(fontSize: 11, color: scheme.tertiary),
          ),
        ),
        // 随机语录：列表最后一项，随页面滚动
        const MyQuoteFooter(),
      ],
    );
  }
}

// ============================================================
// Tab 2：配速员分段表
// ============================================================
class _PacerTab extends StatefulWidget {
  const _PacerTab();

  @override
  State<_PacerTab> createState() => _PacerTabState();
}

class _PacerTabState extends State<_PacerTab> {
  String _type = 'full';
  int _finishHour = 3;
  int _finishMin = 30;
  int _startHour = 7;
  int _startMin = 30;

  double get _distance => _type == 'half' ? 21.0975 : 42.195;

  List<int> get _finishHours =>
      _type == 'half' ? const [0, 1, 2, 3] : const [0, 1, 2, 3, 4, 5, 6];

  static const List<int> _quarterMins = [0, 15, 30, 45];
  static const List<int> _startHours = [
    0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11,
    12, 13, 14, 15, 16, 17, 18, 19, 20, 21, 22, 23,
  ];

  Widget _chip(String label, bool selected, VoidCallback onTap) {
    final scheme = Theme.of(context).colorScheme;
    final accentFill = kAccentGreen.fill(context);
    final accentOn = kAccentGreen.on(context);
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
        decoration: BoxDecoration(
          color: selected ? accentFill : scheme.surface,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(
              color: selected ? kAccentGreen.base : scheme.outline),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 13,
            fontWeight: selected ? FontWeight.bold : FontWeight.normal,
            color: selected ? accentOn : scheme.inversePrimary,
          ),
        ),
      ),
    );
  }

  Widget _miniDropdown({
    required int value,
    required List<int> values,
    required ValueChanged<int> onChanged,
    required String suffix,
  }) {
    final scheme = Theme.of(context).colorScheme;
    final safeValue = values.contains(value) ? value : values.first;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10),
      decoration: BoxDecoration(
        color: glassFill(context),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: glassStroke(context)),
      ),
      child: DropdownButtonHideUnderline(
        child: DropdownButton<int>(
          value: safeValue,
          dropdownColor: scheme.surface,
          iconEnabledColor: scheme.tertiary,
          style: TextStyle(color: scheme.inversePrimary, fontSize: 14),
          items: values
              .map((v) => DropdownMenuItem<int>(
                    value: v,
                    child: Text('$v$suffix'),
                  ))
              .toList(),
          onChanged: (v) {
            if (v != null) {
              setState(() {
                onChanged(v);
              });
            }
          },
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final accent = kAccentGreen.ink(context);
    final finishSeconds = _finishHour * 3600 + _finishMin * 60;
    final startSeconds = _startHour * 3600 + _startMin * 60;
    final splits = buildPacerSplits(
      distanceKm: _distance,
      finishSeconds: finishSeconds,
      startSeconds: startSeconds,
    );
    final paceText =
        splits.isEmpty ? '--' : formatPace(finishSeconds / _distance);

    return ListView(
      padding: const EdgeInsets.only(bottom: 40),
      children: [
        MySectionCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('配速员工具',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
              const SizedBox(height: 4),
              Text('设定完赛时间与起跑时间，生成每公里累计用时与到达时刻',
                  style: TextStyle(fontSize: 11, color: scheme.tertiary)),
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                children: [
                  _chip('全马 42.195km', _type == 'full', () {
                    setState(() {
                      _type = 'full';
                    });
                  }),
                  _chip('半马 21.0975km', _type == 'half', () {
                    setState(() {
                      _type = 'half';
                      if (_finishHour > 3) _finishHour = 3;
                    });
                  }),
                ],
              ),
              const SizedBox(height: 14),
              Row(
                children: [
                  SizedBox(
                    width: 64,
                    child: Text('完赛时间',
                        style: TextStyle(
                            fontSize: 13, color: scheme.inversePrimary)),
                  ),
                  _miniDropdown(
                    value: _finishHour,
                    values: _finishHours,
                    suffix: ' 小时',
                    onChanged: (v) {
                      _finishHour = v;
                    },
                  ),
                  const SizedBox(width: 8),
                  _miniDropdown(
                    value: _finishMin,
                    values: _quarterMins,
                    suffix: ' 分',
                    onChanged: (v) {
                      _finishMin = v;
                    },
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  SizedBox(
                    width: 64,
                    child: Text('起跑时间',
                        style: TextStyle(
                            fontSize: 13, color: scheme.inversePrimary)),
                  ),
                  _miniDropdown(
                    value: _startHour,
                    values: _startHours,
                    suffix: ' 时',
                    onChanged: (v) {
                      _startHour = v;
                    },
                  ),
                  const SizedBox(width: 8),
                  _miniDropdown(
                    value: _startMin,
                    values: _quarterMins,
                    suffix: ' 分',
                    onChanged: (v) {
                      _startMin = v;
                    },
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Container(
                width: double.infinity,
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                decoration: BoxDecoration(
                  color: glassFill(context),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(
                  finishSeconds <= 0
                      ? '完赛时间需大于 0'
                      : '平均配速 $paceText /km',
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.bold,
                    color: scheme.inversePrimary,
                  ),
                ),
              ),
            ],
          ),
        ),
        if (splits.isNotEmpty)
          MySectionCard(
            padding: const EdgeInsets.fromLTRB(8, 10, 8, 12),
            child: Column(
              children: [
                const Row(
                  children: [
                    Expanded(
                        child: Text('公里',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                                fontSize: 12, fontWeight: FontWeight.bold))),
                    Expanded(
                        child: Text('累计用时',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                                fontSize: 12, fontWeight: FontWeight.bold))),
                    Expanded(
                        child: Text('到达时刻',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                                fontSize: 12, fontWeight: FontWeight.bold))),
                  ],
                ),
                const SizedBox(height: 4),
                Divider(color: scheme.outline, height: 1),
                ...splits.map((row) {
                  final bold = row.bold;
                  final color = row.isFinish ? accent : scheme.inversePrimary;
                  return Container(
                    padding: const EdgeInsets.symmetric(vertical: 6),
                    decoration: BoxDecoration(
                      color:
                          row.isFinish ? scheme.surface : Colors.transparent,
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            row.km,
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight:
                                  bold ? FontWeight.bold : FontWeight.normal,
                              color: color,
                            ),
                          ),
                        ),
                        Expanded(
                          child: Text(
                            row.cumulative,
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight:
                                  bold ? FontWeight.bold : FontWeight.normal,
                              color: color,
                            ),
                          ),
                        ),
                        Expanded(
                          child: Text(
                            row.arrival,
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight:
                                  bold ? FontWeight.bold : FontWeight.normal,
                              color: color,
                            ),
                          ),
                        ),
                      ],
                    ),
                  );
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
