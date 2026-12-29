import 'dart:async';

import 'package:cabbbage/components/my_input_field.dart';
import 'package:cabbbage/components/my_line_chart.dart';
import 'package:cabbbage/components/my_quote_footer.dart';
import 'package:cabbbage/components/my_section_card.dart';
import 'package:cabbbage/controllers/health_controller.dart';
import 'package:cabbbage/models/health_models.dart';
import 'package:cabbbage/pages/healthPage/health_style.dart';
import 'package:cabbbage/services/ai_calories_service.dart';
import 'package:cabbbage/services/cloud/cloud_api.dart';
import 'package:cabbbage/theme/app_colors.dart';
import 'package:cabbbage/tools/tools.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';

/// 饮食记录：每天一条（三餐饱腹度 0-10 + 每餐食物内容 + 备注 + AI 热量分析）
class DietTab extends StatefulWidget {
  const DietTab({super.key});

  @override
  State<DietTab> createState() => _DietTabState();
}

class _DietTabState extends State<DietTab> {
  final HealthController c = Get.find<HealthController>();
  late final AiCaloriesService _aiService = Get.isRegistered<AiCaloriesService>()
      ? Get.find<AiCaloriesService>()
      : Get.put(AiCaloriesService());

  String _date = Tools.dateStr(0);
  int _breakfast = 0;
  int _lunch = 7;
  int _dinner = 7;
  int _breakfastKcal = 0;
  int _lunchKcal = 0;
  int _dinnerKcal = 0;
  bool _aiLoading = false;
  int _aiSeq = 0;
  final _note = TextEditingController();
  final _breakfastFood = TextEditingController();
  final _lunchFood = TextEditingController();
  final _dinnerFood = TextEditingController();
  Timer? _saveTimer;

  int get _totalKcal => _breakfastKcal + _lunchKcal + _dinnerKcal;

  @override
  void initState() {
    super.initState();
    _loadForDate(_date);
  }

  @override
  void dispose() {
    _saveTimer?.cancel();
    _autoSave(rebuild: false);
    _note.dispose();
    _breakfastFood.dispose();
    _lunchFood.dispose();
    _dinnerFood.dispose();
    super.dispose();
  }

  void _loadForDate(String date) {
    final rec = c.dietOf(date);
    _breakfast = rec?.breakfast ?? 0;
    _lunch = rec?.lunch ?? 7;
    _dinner = rec?.dinner ?? 7;
    _note.text = rec?.note ?? '';
    _breakfastFood.text = rec?.breakfastFood ?? '';
    _lunchFood.text = rec?.lunchFood ?? '';
    _dinnerFood.text = rec?.dinnerFood ?? '';
    _breakfastKcal = rec?.breakfastKcal ?? 0;
    _lunchKcal = rec?.lunchKcal ?? 0;
    _dinnerKcal = rec?.dinnerKcal ?? 0;
    _aiLoading = false;
    _aiSeq++;
  }

  void _selectDate(String d) {
    _flushAutoSave();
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

  DietRecord _currentDiet({
    int? breakfastKcal,
    int? lunchKcal,
    int? dinnerKcal,
  }) {
    return DietRecord(
      date: _date,
      breakfast: _breakfast,
      lunch: _lunch,
      dinner: _dinner,
      note: _note.text.trim(),
      breakfastFood: _breakfastFood.text.trim(),
      lunchFood: _lunchFood.text.trim(),
      dinnerFood: _dinnerFood.text.trim(),
      breakfastKcal: breakfastKcal ?? _breakfastKcal,
      lunchKcal: lunchKcal ?? _lunchKcal,
      dinnerKcal: dinnerKcal ?? _dinnerKcal,
    );
  }

  /// 输入 / 滑块变化后延迟自动保存，避免连续操作时频繁写存储与同步
  void _scheduleAutoSave() {
    _saveTimer?.cancel();
    _saveTimer = Timer(const Duration(milliseconds: 450), () {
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

  /// 页面数据变化时自动保存当天饮食记录（内容没变则跳过）
  void _autoSave({bool rebuild = true}) {
    final record = _currentDiet();
    final old = c.dietOf(_date);
    if (old != null &&
        old.breakfast == record.breakfast &&
        old.lunch == record.lunch &&
        old.dinner == record.dinner &&
        old.note == record.note &&
        old.breakfastFood == record.breakfastFood &&
        old.lunchFood == record.lunchFood &&
        old.dinnerFood == record.dinnerFood &&
        old.breakfastKcal == record.breakfastKcal &&
        old.lunchKcal == record.lunchKcal &&
        old.dinnerKcal == record.dinnerKcal) {
      return;
    }
    c.upsertDiet(record);
    if (rebuild && mounted) setState(() {});
  }

  /// 调用云端 AI 分析三餐及全天热量；成功后连同食物内容一起保存（可随饮食记录云同步）
  Future<void> _analyzeCalories() async {
    if (_aiLoading) return;
    final date = _date;
    final b = _breakfastFood.text.trim();
    final l = _lunchFood.text.trim();
    final d = _dinnerFood.text.trim();
    if (b.isEmpty && l.isEmpty && d.isEmpty) return;
    final seq = ++_aiSeq;
    setState(() => _aiLoading = true);
    try {
      final res = await _aiService.analyze(
        date: date,
        breakfast: b,
        lunch: l,
        dinner: d,
      );
      if (!mounted || seq != _aiSeq) return;
      // 分析期间食物内容被改过：丢弃这次结果，避免热量和文字对不上
      if (_breakfastFood.text.trim() != b ||
          _lunchFood.text.trim() != l ||
          _dinnerFood.text.trim() != d) {
        setState(() => _aiLoading = false);
        return;
      }
      c.upsertDiet(_currentDiet(
        breakfastKcal: res.breakfast,
        lunchKcal: res.lunch,
        dinnerKcal: res.dinner,
      ));
      setState(() {
        _breakfastKcal = res.breakfast;
        _lunchKcal = res.lunch;
        _dinnerKcal = res.dinner;
        _aiLoading = false;
      });
      Get.snackbar(
        '热量分析完成',
        '当日合计 ${res.total} 千卡',
        duration: const Duration(seconds: 1),
        snackPosition: SnackPosition.BOTTOM,
      );
    } on CloudApiException catch (e) {
      if (!mounted || seq != _aiSeq) return;
      setState(() => _aiLoading = false);
      Get.snackbar(
        'AI 分析失败',
        e.message,
        duration: const Duration(seconds: 2),
        snackPosition: SnackPosition.BOTTOM,
      );
    } catch (_) {
      if (!mounted || seq != _aiSeq) return;
      setState(() => _aiLoading = false);
      Get.snackbar(
        'AI 分析失败',
        '请稍后重试',
        duration: const Duration(seconds: 2),
        snackPosition: SnackPosition.BOTTOM,
      );
    }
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
    required TextEditingController foodController,
    required int kcal,
    required VoidCallback onFoodEdited,
  }) {
    final satAccent = _satAccent(value);
    final satColor = satAccent.ink(context);
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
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
              if (kcal > 0) ...[
                const SizedBox(width: 5),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                  decoration: BoxDecoration(
                    color: kAccentOrange.tint(context),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    '$kcal kcal',
                    style: TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.w700,
                      color: kAccentOrange.ink(context),
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ),
              ],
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
              onChanged: (v) {
                onChanged(v.round());
                _scheduleAutoSave();
              },
            ),
          ),
          MyInputField(
            controller: foodController,
            label: '$label食物',
            onChanged: (_) {
              setState(onFoodEdited);
              _scheduleAutoSave();
            },
          ),
        ],
      ),
    );
  }

  /// 当日热量合计 + AI 分析按钮
  Widget _caloriePanel(BuildContext context) {
    final hasFood = _breakfastFood.text.trim().isNotEmpty ||
        _lunchFood.text.trim().isNotEmpty ||
        _dinnerFood.text.trim().isNotEmpty;
    final enabled = hasFood && !_aiLoading;
    const accent = kHealthAccent;
    final fg = accent.ink(context);
    final orange = kAccentOrange.ink(context);
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 11),
      decoration: BoxDecoration(
        color: healthSurface(context),
        borderRadius: BorderRadius.circular(13),
      ),
      child: Column(
        children: [
          Row(
            children: [
              Icon(Icons.local_fire_department_rounded, size: 18, color: orange),
              const SizedBox(width: 6),
              Text(
                '当日热量',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: healthInk(context),
                ),
              ),
              const Spacer(),
              if (_totalKcal > 0) ...[
                Text(
                  '$_totalKcal',
                  style: TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w800,
                    height: 1.0,
                    color: orange,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
                Text(
                  ' kcal',
                  style: TextStyle(fontSize: 10, color: healthSub(context)),
                ),
              ] else
                Text(
                  '--',
                  style: TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w800,
                    height: 1.0,
                    color: healthSub(context),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 10),
          Material(
            color: accent.tint(context),
            borderRadius: BorderRadius.circular(12),
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: enabled ? _analyzeCalories : null,
              child: SizedBox(
                height: 44,
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    if (_aiLoading)
                      SizedBox(
                        width: 15,
                        height: 15,
                        child: CircularProgressIndicator(
                          strokeWidth: 1.8,
                          color: fg,
                        ),
                      )
                    else
                      Icon(
                        Icons.auto_awesome_rounded,
                        size: 16,
                        color: fg.withValues(alpha: hasFood ? 1 : 0.4),
                      ),
                    const SizedBox(width: 6),
                    Text(
                      _aiLoading ? '分析中' : 'AI 分析热量',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: fg.withValues(alpha: enabled ? 1 : 0.45),
                      ),
                    ),
                  ],
                ),
              ),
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
                foodController: _breakfastFood,
                kcal: _breakfastKcal,
                onFoodEdited: () => _breakfastKcal = 0,
              ),
              _mealTile(
                context: context,
                label: '午餐',
                icon: Icons.lunch_dining_rounded,
                mealAccent: kDietLunch,
                value: _lunch,
                onChanged: (v) => setState(() => _lunch = v),
                foodController: _lunchFood,
                kcal: _lunchKcal,
                onFoodEdited: () => _lunchKcal = 0,
              ),
              _mealTile(
                context: context,
                label: '晚餐',
                icon: Icons.dinner_dining_rounded,
                mealAccent: kDietDinner,
                value: _dinner,
                onChanged: (v) => setState(() => _dinner = v),
                foodController: _dinnerFood,
                kcal: _dinnerKcal,
                onFoodEdited: () => _dinnerKcal = 0,
              ),
              _caloriePanel(context),
              const SizedBox(height: 2),
              MyInputField(
                controller: _note,
                label: '备注',
                onChanged: (_) => _scheduleAutoSave(),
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
                                    if (rec.totalKcal > 0)
                                      HealthLegendChip(
                                        label: '合计 ${rec.totalKcal} kcal',
                                        accent: kAccentOrange,
                                      ),
                                  ],
                                ),
                                if (rec.hasFood) ...[
                                  const SizedBox(height: 5),
                                  Text(
                                    rec.foodSummary,
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontSize: 11,
                                      color: healthSub(context),
                                    ),
                                  ),
                                ],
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