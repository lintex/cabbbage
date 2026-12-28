import 'package:cabbbage/components/my_input_field.dart';
import 'package:cabbbage/components/my_line_chart.dart';
import 'package:cabbbage/components/my_quote_footer.dart';
import 'package:cabbbage/components/my_section_card.dart';
import 'package:cabbbage/controllers/health_controller.dart';
import 'package:cabbbage/models/health_models.dart';
import 'package:cabbbage/pages/healthPage/health_style.dart';
import 'package:cabbbage/theme/app_colors.dart';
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

  AppAccent _satAccent(int v) {
    if (v >= 9) return kHealthUp;
    if (v >= 7) return kAccentAmber;
    return kHealthDown;
  }

  String _satTag(int v) {
    if (v >= 9) return '很撑';
    if (v >= 7) return '满足';
    if (v >= 4) return '适中';
    return '偏饿';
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
    setState(() {});
    Get.snackbar(
      existed ? '已更新' : '已记录',
      '${Tools.fmtMD(_date)} 的饮食数据已保存',
      duration: const Duration(seconds: 1),
      snackPosition: SnackPosition.BOTTOM,
    );
  }

  Future<void> _confirmDelete(String date) async {
    final ok = await confirmHealthDelete(context, date, '饮食');
    if (ok) {
      c.deleteDiet(date);
      if (mounted) {
        setState(() {
          if (_date == date) _loadForDate(date);
        });
      }
    }
  }

  double _avg(List<int> vals) {
    if (vals.isEmpty) return 0;
    var sum = 0;
    for (final v in vals) {
      sum += v;
    }
    return sum / vals.length;
  }

  Widget _mealTile({
    required BuildContext context,
    required String label,
    required IconData icon,
    required AppAccent mealAccent,
    required int value,
    required ValueChanged<int> onChanged,
  }) {
    final satAccent = _satAccent(value);
    final satColor = satAccent.ink(context);
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.fromLTRB(12, 10, 10, 2),
      decoration: BoxDecoration(
        color: healthSurface(context),
        borderRadius: BorderRadius.circular(13),
      ),
      child: Column(
        children: [
          Row(
            children: [
              Container(
                width: 30,
                height: 30,
                decoration: BoxDecoration(
                  color: mealAccent.tint(context),
                  borderRadius: BorderRadius.circular(9),
                ),
                child: Icon(icon, size: 17, color: mealAccent.ink(context)),
              ),
              const SizedBox(width: 9),
              Text(
                label,
                style: TextStyle(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w600,
                  color: healthInk(context),
                ),
              ),
              const SizedBox(width: 6),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                decoration: BoxDecoration(
                  color: satAccent.tint(context),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  _satTag(value),
                  style: TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.w600,
                    color: satColor,
                  ),
                ),
              ),
              const Spacer(),
              Text(
                '$value',
                style: TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w800,
                  height: 1.0,
                  color: satColor,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
              Text(
                ' /10',
                style: TextStyle(fontSize: 10, color: healthSub(context)),
              ),
            ],
          ),
          SliderTheme(
            data: SliderTheme.of(context).copyWith(
              trackHeight: 5,
              activeTrackColor: satColor,
              inactiveTrackColor: satAccent.tint(context),
              thumbColor: satColor,
              overlayColor: satAccent.tint(context, lightAlpha: 0.14, darkAlpha: 0.22),
              thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 8),
              overlayShape: const RoundSliderOverlayShape(overlayRadius: 16),
              tickMarkShape: SliderTickMarkShape.noTickMark,
              showValueIndicator: ShowValueIndicator.never,
            ),
            child: Slider(
              value: value.toDouble(),
              min: 0,
              max: 10,
              divisions: 10,
              label: '$value',
              onChanged: (v) => onChanged(v.round()),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final hasRecord = c.dietOf(_date) != null;
    return ListView(
      padding: const EdgeInsets.only(bottom: 40),
      children: [
        MySectionCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              HealthCardHeader(
                icon: Icons.restaurant_rounded,
                title: '记录饮食',
                trailing: HealthPill(
                  text: '${Tools.fmtMD(_date)} ${hasRecord ? '已记录' : '未记录'}',
                  accent: hasRecord ? kHealthAccent : kAccentGrey,
                  icon: hasRecord ? Icons.check_circle_rounded : null,
                ),
              ),
              const SizedBox(height: 5),
              Text(
                '拖动滑块记录三餐饱腹度：0 不饿 · 10 很撑',
                style: TextStyle(fontSize: 10.5, color: healthSub(context)),
              ),
              const SizedBox(height: 12),
              HealthDateBar(value: _date, onChanged: _selectDate),
              const SizedBox(height: 14),
              _mealTile(
                context: context,
                label: '早餐',
                icon: Icons.free_breakfast_rounded,
                mealAccent: kDietBreakfast,
                value: _breakfast,
                onChanged: (v) => setState(() => _breakfast = v),
              ),
              _mealTile(
                context: context,
                label: '午餐',
                icon: Icons.lunch_dining_rounded,
                mealAccent: kDietLunch,
                value: _lunch,
                onChanged: (v) => setState(() => _lunch = v),
              ),
              _mealTile(
                context: context,
                label: '晚餐',
                icon: Icons.dinner_dining_rounded,
                mealAccent: kDietDinner,
                value: _dinner,
                onChanged: (v) => setState(() => _dinner = v),
              ),
              const SizedBox(height: 2),
              MyInputField(controller: _note, label: '备注', hint: '吃了什么、感觉如何…'),
              const SizedBox(height: 14),
              HealthPrimaryButton(
                label: hasRecord ? '更新当天饮食' : '保存当天饮食',
                onPressed: _submit,
              ),
            ],
          ),
        ),
        MySectionCard(
          child: Obx(() {
            final cutoff = Tools.dateStr(-29);
            final list = c.diets
                .where((e) => e.date.compareTo(cutoff) >= 0)
                .toList();
            final bVals = list.map((e) => e.breakfast).toList();
            final lVals = list.map((e) => e.lunch).toList();
            final dVals = list.map((e) => e.dinner).toList();
            final overall = list.isEmpty
                ? 0.0
                : (bVals.fold<int>(0, (a, b) => a + b) +
                        lVals.fold<int>(0, (a, b) => a + b) +
                        dVals.fold<int>(0, (a, b) => a + b)) /
                    (list.length * 3);
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                HealthCardHeader(
                  icon: Icons.show_chart_rounded,
                  title: '近 30 天饱腹度',
                  trailing: list.isEmpty
                      ? null
                      : HealthPill(
                          text: '均值 ${overall.toStringAsFixed(1)}',
                          accent: kHealthAccent,
                        ),
                ),
                const SizedBox(height: 10),
                if (list.isEmpty)
                  const HealthEmpty(
                    icon: Icons.restaurant_menu_rounded,
                    text: '暂无饮食记录，先记一条吧',
                  )
                else ...[
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      HealthLegendChip(
                          label: '早餐',
                          accent: kDietBreakfast,
                          value: '均 ${_avg(bVals).toStringAsFixed(1)}'),
                      HealthLegendChip(
                          label: '午餐',
                          accent: kDietLunch,
                          value: '均 ${_avg(lVals).toStringAsFixed(1)}'),
                      HealthLegendChip(
                          label: '晚餐',
                          accent: kDietDinner,
                          value: '均 ${_avg(dVals).toStringAsFixed(1)}'),
                    ],
                  ),
                  const SizedBox(height: 10),
                  HealthChartPanel(
                    child: MyLineChart(
                      height: 160,
                      labels: list.map((e) => Tools.fmtMD(e.date)).toList(),
                      minY: 0,
                      maxY: 10,
                      showDots: true,
                      series: [
                        LineSeries(
                          name: '早餐',
                          color: kDietBreakfast.ink(context),
                          values: bVals.map((v) => v.toDouble()).toList(),
                        ),
                        LineSeries(
                          name: '午餐',
                          color: kDietLunch.ink(context),
                          values: lVals.map((v) => v.toDouble()).toList(),
                        ),
                        LineSeries(
                          name: '晚餐',
                          color: kDietDinner.ink(context),
                          values: dVals.map((v) => v.toDouble()).toList(),
                        ),
                      ],
                    ),
                  ),
                ],
              ],
            );
          }),
        ),
        MySectionCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Obx(() => HealthCardHeader(
                    icon: Icons.history_rounded,
                    title: '历史记录',
                    trailing: HealthPill(
                      text: '${c.diets.length} 条',
                      accent: kAccentGrey,
                    ),
                  )),
              const SizedBox(height: 8),
              Obx(() {
                final list = c.diets;
                if (list.isEmpty) {
                  return const HealthEmpty(
                    icon: Icons.restaurant_rounded,
                    text: '还没有饮食记录',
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
                                  children: [
                                    HealthLegendChip(
                                        label: '早餐 ${rec.breakfast}',
                                        accent: kDietBreakfast),
                                    HealthLegendChip(
                                        label: '午餐 ${rec.lunch}',
                                        accent: kDietLunch),
                                    HealthLegendChip(
                                        label: '晚餐 ${rec.dinner}',
                                        accent: kDietDinner),
                                  ],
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