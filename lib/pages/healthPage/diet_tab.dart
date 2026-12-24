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

/// 饮食记录：每天一条（三餐饱腹度 0-10 + 备注）
class DietTab extends StatefulWidget {
  const DietTab({super.key});

  @override
  State<DietTab> createState() => _DietTabState();
}

class _DietTabState extends State<DietTab> {
  final HealthController c = Get.find<HealthController>();
  String _date = Tools.dateStr(0);
  int _breakfast = 0;
  int _lunch = 7;
  int _dinner = 7;
  final _note = TextEditingController();

  static const Color _cBreakfast = Color(0xFF5B8FF9);
  static const Color _cLunch = Color(0xFFF6BD16);
  static const Color _cDinner = Color(0xFFE8684A);

  @override
  void initState() {
    super.initState();
    _loadForDate(_date);
  }

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  void _loadForDate(String date) {
    final rec = c.dietOf(date);
    _breakfast = rec?.breakfast ?? 0;
    _lunch = rec?.lunch ?? 7;
    _dinner = rec?.dinner ?? 7;
    _note.text = rec?.note ?? '';
  }

  void _selectDate(String d) {
    setState(() {
      _date = d;
      _loadForDate(d);
    });
  }

  Color _satColor(int v) {
    if (v >= 9) return const Color(0xFFe8736a);
    if (v >= 7) return const Color(0xFFf0a44a);
    return const Color(0xFF08C160);
  }

  void _submit() {
    final existed = c.dietOf(_date) != null;
    c.upsertDiet(DietRecord(
      date: _date,
      breakfast: _breakfast,
      lunch: _lunch,
      dinner: _dinner,
      note: _note.text.trim(),
    ));
    Get.snackbar(
      existed ? '已更新' : '已记录',
      '${Tools.fmtMD(_date)} 的饮食数据已保存',
      duration: const Duration(seconds: 1),
      snackPosition: SnackPosition.BOTTOM,
    );
  }

  Future<void> _confirmDelete(String date) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('删除记录'),
        content: Text('确定删除 ${Tools.fmtMD(date)} 的饮食记录吗？'),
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
      c.deleteDiet(date);
      if (mounted) {
        setState(() {
          if (_date == date) _loadForDate(date);
        });
      }
    }
  }

  Widget _sliderRow(String label, int value, ValueChanged<int> onChanged) {
    final color = _satColor(value);
    return Row(
      children: [
        SizedBox(
          width: 44,
          child: Text(label,
              style: TextStyle(
                  fontSize: 13,
                  color: Theme.of(context).colorScheme.inversePrimary)),
        ),
        Expanded(
          child: Slider(
            value: value.toDouble(),
            min: 0,
            max: 10,
            divisions: 10,
            activeColor: color,
            label: '$value',
            onChanged: (v) => onChanged(v.round()),
          ),
        ),
        SizedBox(
          width: 26,
          child: Text(
            '$value',
            textAlign: TextAlign.right,
            style: TextStyle(
                fontSize: 15, fontWeight: FontWeight.bold, color: color),
          ),
        ),
      ],
    );
  }

  Widget _legend(List<Map<String, dynamic>> items) {
    return Wrap(
      spacing: 12,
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
                  Text(it['name'] as String,
                      style: TextStyle(
                          fontSize: 11,
                          color: Theme.of(context).colorScheme.tertiary)),
                ],
              ))
          .toList(),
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
              const Text('记录饮食',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
              const SizedBox(height: 4),
              Text('拖动滑块记录三餐的饱腹度（0 不饿 - 10 很撑）',
                  style: TextStyle(fontSize: 11, color: scheme.tertiary)),
              const SizedBox(height: 10),
              MyDateSelector(value: _date, onChanged: _selectDate),
              const SizedBox(height: 8),
              _sliderRow('早餐', _breakfast, (v) => setState(() => _breakfast = v)),
              _sliderRow('午餐', _lunch, (v) => setState(() => _lunch = v)),
              _sliderRow('晚餐', _dinner, (v) => setState(() => _dinner = v)),
              const SizedBox(height: 4),
              MyInputField(controller: _note, label: '备注', hint: '吃了什么、感觉如何…'),
              const SizedBox(height: 12),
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
                  child: const Text('保存当天饮食'),
                ),
              ),
            ],
          ),
        ),
        MySectionCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('近 30 天饱腹度曲线',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
              const SizedBox(height: 8),
              Obx(() {
                final cutoff = Tools.dateStr(-29);
                final list = c.diets
                    .where((e) => e.date.compareTo(cutoff) >= 0)
                    .toList();
                if (list.isEmpty) {
                  return SizedBox(
                    height: 100,
                    child: Center(
                      child: Text('暂无饮食记录，先记一条吧',
                          style:
                              TextStyle(fontSize: 12, color: scheme.tertiary)),
                    ),
                  );
                }
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _legend([
                      {'name': '早餐', 'color': _cBreakfast},
                      {'name': '午餐', 'color': _cLunch},
                      {'name': '晚餐', 'color': _cDinner},
                    ]),
                    MyLineChart(
                      height: 160,
                      labels: list.map((e) => Tools.fmtMD(e.date)).toList(),
                      minY: 0,
                      maxY: 10,
                      showDots: true,
                      series: [
                        LineSeries(
                          name: '早餐',
                          color: _cBreakfast,
                          values: list.map((e) => e.breakfast.toDouble()).toList(),
                        ),
                        LineSeries(
                          name: '午餐',
                          color: _cLunch,
                          values: list.map((e) => e.lunch.toDouble()).toList(),
                        ),
                        LineSeries(
                          name: '晚餐',
                          color: _cDinner,
                          values: list.map((e) => e.dinner.toDouble()).toList(),
                        ),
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
                    Text('${c.diets.length} 条',
                        style: TextStyle(fontSize: 12, color: scheme.tertiary)),
                  ])),
              const SizedBox(height: 6),
              Obx(() {
                final list = c.diets;
                if (list.isEmpty) {
                  return Padding(
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    child: Text('还没有饮食记录',
                        style: TextStyle(fontSize: 12, color: scheme.tertiary)),
                  );
                }
                final children = <Widget>[];
                for (var i = list.length - 1; i >= 0; i--) {
                  final rec = list[i];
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
                                  '早${rec.breakfast} · 午${rec.lunch} · 晚${rec.dinner}',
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
