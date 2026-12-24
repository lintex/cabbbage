import 'package:cabbbage/components/my_date_selector.dart';
import 'package:cabbbage/components/my_line_chart.dart';
import 'package:cabbbage/components/my_section_card.dart';
import 'package:cabbbage/components/my_quote_footer.dart';
import 'package:cabbbage/controllers/health_controller.dart';
import 'package:cabbbage/tools/tools.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';

/// 每日体重：滑块记录 + 近 30 天曲线 + 历史列表（带日增减）。
class WeightTab extends StatefulWidget {
  const WeightTab({super.key});

  @override
  State<WeightTab> createState() => _WeightTabState();
}

class _WeightTabState extends State<WeightTab> {
  final HealthController c = Get.find<HealthController>();
  String _date = Tools.dateStr(0);
  double _value = 70;
  double _min = 40;
  double _max = 400;

  @override
  void initState() {
    super.initState();
    _resetBounds();
  }

  void _resetBounds() {
    final rec = c.weightOf(_date);
    final base = rec?.value ?? c.latestWeight?.value ?? 70.0;
    _value = base.clamp(40.0, 400.0).toDouble();
    _min = (base - 5).clamp(40.0, 400.0).toDouble();
    _max = (base + 5).clamp(40.0, 400.0).toDouble();
    if (_max <= _min) _max = _min + 0.1;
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
    setState(_resetBounds);
    Get.snackbar(
      '已记录',
      '${Tools.fmtMD(_date)} 体重 ${val.toStringAsFixed(2)} 斤',
      duration: const Duration(seconds: 1),
      snackPosition: SnackPosition.BOTTOM,
    );
  }

  Future<void> _confirmDelete(String date) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('删除记录'),
        content: Text('确定删除 ${Tools.fmtMD(date)} 的体重记录吗？'),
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
    if (ok == true) {
      c.deleteWeight(date);
      if (mounted) setState(_resetBounds);
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final green = const Color(0xFF08C160);
    return ListView(
      padding: const EdgeInsets.only(bottom: 40),
      children: [
        MySectionCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                '记录体重',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 10),
              MyDateSelector(value: _date, onChanged: _selectDate),
              const SizedBox(height: 14),
              Row(
                crossAxisAlignment: CrossAxisAlignment.baseline,
                textBaseline: TextBaseline.alphabetic,
                children: [
                  Text(
                    _value.toStringAsFixed(2),
                    style: TextStyle(
                      fontSize: 36,
                      fontFamily: 'DigitalNumbers',
                      color: scheme.inversePrimary,
                    ),
                  ),
                  const SizedBox(width: 6),
                  Text(
                    '斤',
                    style: TextStyle(
                      fontSize: 14,
                      color: scheme.tertiary,
                    ),
                  ),
                  const Spacer(),
                  Text(
                    Tools.fmtMD(_date),
                    style: TextStyle(fontSize: 13, color: scheme.tertiary),
                  ),
                ],
              ),
              Slider(
                value: _value.clamp(_min, _max).toDouble(),
                min: _min,
                max: _max,
                divisions: ((_max - _min) * 10).round().clamp(1, 10000).toInt(),
                activeColor: green,
                onChanged: (v) => setState(() => _value = v),
                onChangeEnd: _save,
              ),
              Text(
                '滑动松手即保存，每天只保留一条；区间为当前记录 ±5 斤，可补录最近 3 天。',
                style: TextStyle(fontSize: 11, color: scheme.tertiary),
              ),
            ],
          ),
        ),
        MySectionCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                '近 30 天曲线',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 8),
              Obx(() {
                final cutoff = Tools.dateStr(-29);
                final list = c.weights
                    .where((e) => e.date.compareTo(cutoff) >= 0)
                    .toList();
                if (list.isEmpty) {
                  return SizedBox(
                    height: 120,
                    child: Center(
                      child: Text(
                        '记录第一条体重后，这里会出现曲线',
                        style: TextStyle(fontSize: 12, color: scheme.tertiary),
                      ),
                    ),
                  );
                }
                return MyLineChart(
                  height: 150,
                  labels: list.map((e) => Tools.fmtMD(e.date)).toList(),
                  series: [
                    LineSeries(
                      name: '体重',
                      color: green,
                      values: list.map((e) => e.value).toList(),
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
              Obx(() => Row(
                    children: [
                      const Text(
                        '历史记录',
                        style: TextStyle(
                            fontSize: 16, fontWeight: FontWeight.bold),
                      ),
                      const Spacer(),
                      Text(
                        '${c.weights.length} 条',
                        style:
                            TextStyle(fontSize: 12, color: scheme.tertiary),
                      ),
                    ],
                  )),
              const SizedBox(height: 6),
              Obx(() {
                final list = c.weights;
                if (list.isEmpty) {
                  return Padding(
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    child: Text(
                      '还没有记录，拖动上方滑块开始吧',
                      style: TextStyle(fontSize: 12, color: scheme.tertiary),
                    ),
                  );
                }
                final children = <Widget>[];
                for (var i = list.length - 1; i >= 0; i--) {
                  final rec = list[i];
                  String deltaText = '首条记录';
                  Color deltaColor = scheme.tertiary;
                  if (i > 0) {
                    final delta =
                        ((rec.value - list[i - 1].value) * 100).round() / 100;
                    if (delta > 0) {
                      deltaText = '+${delta.toStringAsFixed(2)} 斤';
                      deltaColor = const Color(0xFFe8736a);
                    } else if (delta < 0) {
                      deltaText = '${delta.toStringAsFixed(2)} 斤';
                      deltaColor = green;
                    } else {
                      deltaText = '持平';
                    }
                  }
                  children.add(Padding(
                    padding: const EdgeInsets.symmetric(vertical: 6),
                    child: Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                rec.date,
                                style: TextStyle(
                                  fontSize: 14,
                                  color: scheme.inversePrimary,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                deltaText,
                                style: TextStyle(
                                    fontSize: 11, color: deltaColor),
                              ),
                            ],
                          ),
                        ),
                        Text(
                          '${rec.value.toStringAsFixed(2)} 斤',
                          style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        IconButton(
                          visualDensity: VisualDensity.compact,
                          icon: const Icon(Icons.delete_outline, size: 20),
                          onPressed: () => _confirmDelete(rec.date),
                        ),
                      ],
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
