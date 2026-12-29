import 'package:cabbbage/components/my_line_chart.dart';
import 'package:cabbbage/components/my_quote_footer.dart';
import 'package:cabbbage/components/my_section_card.dart';
import 'package:cabbbage/controllers/health_controller.dart';
import 'package:cabbbage/models/health_models.dart';
import 'package:cabbbage/pages/healthPage/health_style.dart';
import 'package:cabbbage/theme/app_colors.dart';
import 'package:cabbbage/tools/tools.dart';
import 'package:cabbbage/theme/glass.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';

/// 每日体重：大数字 + 微调按钮 + 滑块记录、近 30 天趋势、历史列表。
class WeightTab extends StatefulWidget {
  const WeightTab({super.key});

  @override
  State<WeightTab> createState() => _WeightTabState();
}

class _WeightTabState extends State<WeightTab> {
  final HealthController c = Get.find<HealthController>();
  static const double _kDefaultWeight = 130; // 斤
  static const double _kMinWeight = 40; // 斤
  static const double _kMaxWeight = 400; // 斤
  static const double _kRangeHalfWidth = 10; // 以上一次记录为中心 ±10 斤
  String _date = Tools.dateStr(0);
  double _value = _kDefaultWeight;
  double _min = _kDefaultWeight - _kRangeHalfWidth;
  double _max = _kDefaultWeight + _kRangeHalfWidth;

  @override
  void initState() {
    super.initState();
    _resetBounds();
  }

  void _resetBounds() {
    final rec = c.weightOf(_date);
    final base = rec?.value ?? c.latestWeight?.value ?? _kDefaultWeight;
    _min = (base - _kRangeHalfWidth).clamp(_kMinWeight, _kMaxWeight).toDouble();
    _max = (base + _kRangeHalfWidth).clamp(_kMinWeight, _kMaxWeight).toDouble();
    if (_max <= _min) _max = _min + 0.1;
    _value = base.clamp(_min, _max).toDouble();
  }

  void _selectDate(String d) {
    setState(() {
      _date = d;
      _resetBounds();
    });
  }

  void _save(double v) {
    final val = (v * 100).round() / 100;
    c.upsertWeight(_date, val);
    // 只更新数值与状态，不重置滑块区间，避免松手后滑块跳回中间
    setState(() => _value = val);
    Get.snackbar(
      '已记录',
      '${Tools.fmtMD(_date)} 体重 ${val.toStringAsFixed(2)} 斤',
      duration: const Duration(seconds: 1),
      snackPosition: SnackPosition.BOTTOM,
    );
  }

  void _step(double delta) {
    final next = ((_value + delta).clamp(_min, _max) * 100).round() / 100;
    if (next == _value) return;
    setState(() => _value = next);
    _save(next);
  }

  WeightRecord? _prevRecord() {
    WeightRecord? prev;
    for (final w in c.weights) {
      if (w.date.compareTo(_date) < 0) prev = w;
    }
    return prev;
  }

  Future<void> _confirmDelete(String date) async {
    final ok = await confirmHealthDelete(context, date, '体重');
    if (ok) {
      c.deleteWeight(date);
      if (mounted) {
        setState(() {
          if (_date == date) _resetBounds();
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final hasRecord = c.weightOf(_date) != null;
    final prev = _prevRecord();
    final delta = prev == null
        ? null
        : ((_value - prev.value) * 100).round() / 100;

    return ListView(
      padding: const EdgeInsets.only(bottom: 40),
      children: [
        MySectionCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              HealthCardHeader(
                icon: Icons.monitor_weight_outlined,
                title: '记录体重',
                trailing: HealthPill(
                  text: hasRecord ? '已记录' : '未记录',
                  accent: hasRecord ? kHealthAccent : kAccentGrey,
                  icon: hasRecord ? Icons.check_circle_rounded : null,
                ),
              ),
              const SizedBox(height: 12),
              HealthDateBar(value: _date, onChanged: _selectDate),
              const SizedBox(height: 14),
              GlassPanel(
                padding: const EdgeInsets.fromLTRB(10, 14, 10, 10),
                borderRadius: 20,
                child: Column(
                  children: [
                    Row(
                      children: [
                        _StepButton(
                          icon: Icons.remove_rounded,
                          onTap: () => _step(-0.1),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            children: [
                              FittedBox(
                                fit: BoxFit.scaleDown,
                                child: Row(
                                  crossAxisAlignment:
                                      CrossAxisAlignment.baseline,
                                  textBaseline: TextBaseline.alphabetic,
                                  children: [
                                    Text(
                                      _value.toStringAsFixed(2),
                                      style: TextStyle(
                                        fontSize: 42,
                                        fontWeight: FontWeight.w700,
                                        height: 1.0,
                                        color: healthInk(context),
                                        fontFeatures: const [
                                          FontFeature.tabularFigures()
                                        ],
                                      ),
                                    ),
                                    const SizedBox(width: 5),
                                    Text(
                                      '斤',
                                      style: TextStyle(
                                        fontSize: 14,
                                        color: healthSub(context),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(height: 5),
                              FittedBox(
                                fit: BoxFit.scaleDown,
                                child: _DeltaLine(delta: delta),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 10),
                        _StepButton(
                          icon: Icons.add_rounded,
                          onTap: () => _step(0.1),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    SliderTheme(
                      data: SliderTheme.of(context).copyWith(
                        trackHeight: 5,
                        activeTrackColor: kWeightColor.ink(context),
                        inactiveTrackColor: kWeightColor.tint(context),
                        thumbColor: kWeightColor.ink(context),
                        overlayColor: kWeightColor.tint(context, lightAlpha: 0.14, darkAlpha: 0.22),
                        thumbShape: const RoundSliderThumbShape(
                            enabledThumbRadius: 8),
                        overlayShape: const RoundSliderOverlayShape(
                            overlayRadius: 16),
                        tickMarkShape: SliderTickMarkShape.noTickMark,
                      ),
                      child: Slider(
                        value: _value.clamp(_min, _max).toDouble(),
                        min: _min,
                        max: _max,
                        divisions:
                            ((_max - _min) * 10).round().clamp(1, 10000).toInt(),
                        onChanged: (v) => setState(() => _value = v),
                        onChangeEnd: _save,
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 6),
                      child: Row(
                        children: [
                          Expanded(
                            child: Text(
                              '每天一条 · 松手自动保存',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                  fontSize: 10.5, color: healthSub(context)),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Text(
                            '${_min.toStringAsFixed(0)} ~ ${_max.toStringAsFixed(0)} 斤',
                            style: TextStyle(
                                fontSize: 10.5, color: healthSub(context)),
                          ),
                        ],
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
              const HealthCardHeader(
                icon: Icons.show_chart_rounded,
                title: '近 30 天趋势',
              ),
              const SizedBox(height: 10),
              Obx(() {
                final cutoff = Tools.dateStr(-29);
                final list = c.weights
                    .where((e) => e.date.compareTo(cutoff) >= 0)
                    .toList();
                if (list.isEmpty) {
                  return const HealthEmpty(
                    icon: Icons.show_chart_rounded,
                    text: '记录第一条体重后，这里会出现曲线',
                  );
                }
                final values = list.map((e) => e.value).toList();
                final latest = values.last;
                final avg = values.reduce((a, b) => a + b) / values.length;
                final double? change =
                    values.length >= 2 ? values.last - values.first : null;
                final changeColor = change == null
                    ? null
                    : (change < 0
                        ? kHealthDown.ink(context)
                        : (change > 0
                            ? kHealthUp.ink(context)
                            : healthSub(context)));
                final changeText = change == null
                    ? '—'
                    : '${change > 0 ? '+' : ''}${change.toStringAsFixed(2)} 斤';
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: HealthStat(
                            label: '最新',
                            value: '${latest.toStringAsFixed(2)} 斤',
                          ),
                        ),
                        Expanded(
                          child: HealthStat(
                            label: '30 天均',
                            value: '${avg.toStringAsFixed(2)} 斤',
                          ),
                        ),
                        Expanded(
                          child: HealthStat(
                            label: '30 天变化',
                            value: changeText,
                            valueColor: changeColor,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    HealthChartPanel(
                      child: MyLineChart(
                        height: 150,
                        labels: list.map((e) => Tools.fmtMD(e.date)).toList(),
                        series: [
                          LineSeries(
                            name: '体重',
                            color: kWeightColor.ink(context),
                            values: values,
                          ),
                        ],
                      ),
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
              Obx(() => HealthCardHeader(
                    icon: Icons.history_rounded,
                    title: '历史记录',
                    trailing: HealthPill(
                      text: '${c.weights.length} 条',
                      accent: kAccentGrey,
                    ),
                  )),
              const SizedBox(height: 8),
              Obx(() {
                final list = c.weights;
                if (list.isEmpty) {
                  return const HealthEmpty(
                    icon: Icons.monitor_weight_outlined,
                    text: '还没有记录，拖动上方滑块开始吧',
                  );
                }
                final children = <Widget>[];
                for (var i = list.length - 1; i >= 0; i--) {
                  final rec = list[i];
                  String deltaText = '首次记录';
                  Color deltaColor = healthSub(context);
                  if (i > 0) {
                    final delta =
                        ((rec.value - list[i - 1].value) * 100).round() / 100;
                    if (delta > 0) {
                      deltaText = '较上次 +${delta.toStringAsFixed(2)} 斤';
                      deltaColor = kHealthUp.ink(context);
                    } else if (delta < 0) {
                      deltaText = '较上次 ${delta.toStringAsFixed(2)} 斤';
                      deltaColor = kHealthDown.ink(context);
                    } else {
                      deltaText = '较上次 持平';
                    }
                  }
                  final rel = healthRelativeDay(rec.date);
                  children.add(Padding(
                    padding: const EdgeInsets.symmetric(vertical: 7),
                    child: Row(
                      children: [
                        HealthDateBadge(date: rec.date, accent: kWeightColor),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Wrap(
                                spacing: 5,
                                runSpacing: 2,
                                crossAxisAlignment: WrapCrossAlignment.center,
                                children: [
                                  Text(
                                    healthWeekday(rec.date),
                                    style: TextStyle(
                                      fontSize: 13.5,
                                      fontWeight: FontWeight.w600,
                                      color: healthInk(context),
                                    ),
                                  ),
                                  if (rel.isNotEmpty)
                                    Text(
                                      rel,
                                      style: TextStyle(
                                        fontSize: 10.5,
                                        fontWeight: FontWeight.w600,
                                        color: kHealthAccent.ink(context),
                                      ),
                                    ),
                                ],
                              ),
                              const SizedBox(height: 2),
                              Text(
                                deltaText,
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w500,
                                  color: deltaColor,
                                ),
                              ),
                            ],
                          ),
                        ),
                        Text(
                          '${rec.value.toStringAsFixed(2)} 斤',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                            color: healthInk(context),
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                        ),
                        const SizedBox(width: 2),
                        HealthDeleteButton(
                          onPressed: () => _confirmDelete(rec.date),
                        ),
                      ],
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

/// 体重微调圆钮（±0.1 斤）。
class _StepButton extends StatelessWidget {
  const _StepButton({required this.icon, required this.onTap});

  final IconData icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final isMinus = icon == Icons.remove_rounded;
    return Semantics(
      button: true,
      label: isMinus ? '体重减 0.1 斤' : '体重加 0.1 斤',
      child: Material(
        color: Theme.of(context).colorScheme.primary,
        shape: const CircleBorder(),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: SizedBox(
            width: 40,
            height: 40,
            child: Icon(icon, size: 21, color: kHealthAccent.ink(context)),
          ),
        ),
      ),
    );
  }
}

/// 当前数值与上一次记录的差值提示。
class _DeltaLine extends StatelessWidget {
  const _DeltaLine({this.delta});

  final double? delta;

  @override
  Widget build(BuildContext context) {
    if (delta == null) {
      return Text(
        '首次记录',
        style: TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w500,
          color: healthSub(context),
        ),
      );
    }
    final d = delta!;
    final color = d > 0
        ? kHealthUp.ink(context)
        : (d < 0 ? kHealthDown.ink(context) : healthSub(context));
    final text = d == 0
        ? '较上次 持平'
        : '较上次 ${d > 0 ? '+' : ''}${d.toStringAsFixed(2)} 斤';
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (d != 0)
          Icon(
            d > 0 ? Icons.arrow_upward_rounded : Icons.arrow_downward_rounded,
            size: 12,
            color: color,
          ),
        const SizedBox(width: 2),
        Text(
          text,
          style: TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w600,
            color: color,
          ),
        ),
      ],
    );
  }
}