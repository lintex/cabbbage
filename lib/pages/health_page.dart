import 'package:cabbbage/controllers/health_controller.dart';
import 'package:cabbbage/pages/healthPage/calendar_tab.dart';
import 'package:cabbbage/pages/healthPage/diet_tab.dart';
import 'package:cabbbage/pages/healthPage/exercise_tab.dart';
import 'package:cabbbage/pages/healthPage/health_style.dart';
import 'package:cabbbage/pages/healthPage/weight_tab.dart';
import 'package:cabbbage/tools/tools.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:cabbbage/theme/glass.dart';

/// 健康记录：锻炼 / 饮食 / 体重 三合一页面（顺序：锻炼、饮食、体重）。
/// 顶部为今日概览，下方为胶囊分段切换 + 三个记录 Tab。
class HealthPage extends StatefulWidget {
  const HealthPage({
    super.key,
    this.embedded = false,
    this.onMenu,
    this.onTabChanged,
  });

  /// 是否嵌在主页容器内：嵌入时导航栏左侧显示菜单键而不是返回键
  final bool embedded;

  /// 嵌入时的菜单键回调（打开容器抽屉）
  final VoidCallback? onMenu;

  /// 当前选中的 Tab 变化时回调（0 锻炼 / 1 饮食 / 2 体重 / 3 日历）
  final ValueChanged<int>? onTabChanged;

  @override
  State<HealthPage> createState() => _HealthPageState();
}

class _HealthPageState extends State<HealthPage>
    with SingleTickerProviderStateMixin {
  final HealthController _c = Get.find<HealthController>();
  late final TabController _tabCtrl;
  int _index = 0;

  @override
  void initState() {
    super.initState();
    final arg = Get.arguments;
    var initial = 0;
    if (arg is int && arg >= 0 && arg < 4) {
      initial = arg;
    } else if (arg is Map && arg['tab'] is int) {
      final tab = arg['tab'] as int;
      if (tab >= 0 && tab < 4) initial = tab;
    }
    _index = initial;
    _tabCtrl = TabController(length: 4, vsync: this, initialIndex: initial);
    _tabCtrl.addListener(_onTabChanged);
    widget.onTabChanged?.call(initial);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _c.syncTodaySteps(requestPermission: true);
    });
  }

  @override
  void dispose() {
    _tabCtrl.removeListener(_onTabChanged);
    _tabCtrl.dispose();
    super.dispose();
  }

  void _onTabChanged() {
    if (_index != _tabCtrl.index && mounted) {
      setState(() => _index = _tabCtrl.index);
      widget.onTabChanged?.call(_tabCtrl.index);
    }
  }

  void _goTab(int i) => _tabCtrl.animateTo(i);

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: GlassBar(
        title: const Text('健康记录', style: TextStyle(fontSize: 18)),
        centerTitle: true,
        leading: widget.embedded
            ? GlassMenuButton(onPressed: widget.onMenu)
            : const GlassBackButton(),
      ),
      // 顶部概览与 Tab 切换条不再固定：放在 NestedScrollView 的头部 sliver 里，
      // 随下方各记录 Tab 的滚动一起滚走，滚回顶部时重新出现。
      body: NestedScrollView(
        headerSliverBuilder: (context, innerBoxIsScrolled) => [
          SliverToBoxAdapter(
            child: _HealthOverview(controller: _c, onTapTab: _goTab),
          ),
          SliverToBoxAdapter(
            child: _HealthTabBar(index: _index, onChanged: _goTab),
          ),
        ],
        body: TabBarView(
          controller: _tabCtrl,
          children: const [
            ExerciseTab(),
            DietTab(),
            WeightTab(),
            HealthCalendarTab(),
          ],
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------- 顶部概览

class _HealthOverview extends StatelessWidget {
  const _HealthOverview({required this.controller, required this.onTapTab});

  final HealthController controller;
  final ValueChanged<int> onTapTab;

  @override
  Widget build(BuildContext context) {
    final today = Tools.dateStr(0);
    return Container(
      margin: const EdgeInsets.fromLTRB(18, 2, 18, 0),
      padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 4),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            kHealthAccent.tint(context, lightAlpha: 0.16, darkAlpha: 0.24),
            kHealthAccent.tint(context, lightAlpha: 0.06, darkAlpha: 0.10),
          ],
        ),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Obx(() {
        // 体重：展示最新一条；若今天已记录则标注
        final wToday = controller.weightOf(today);
        final latestW = controller.latestWeight;
        final wValue =
            latestW == null ? '—' : latestW.value.toStringAsFixed(1);
        final wSub = wToday != null
            ? '今日已记录'
            : (latestW != null ? '最近 ${Tools.fmtMD(latestW.date)}' : '今日待记录');

        // 锻炼：今日有氧优先显示里程，否则显示力量总次数
        final ex = controller.exerciseOf(today);
        String eValue = '—';
        String eUnit = '';
        String eSub = '今日待记录';
        var eDone = false;
        if (ex != null && !ex.isEmpty) {
          eDone = true;
          final cardio = ex.run + ex.ride;
          final strength = ex.pushups + ex.situps + ex.squats + ex.curl;
          if (cardio > 0) {
            eValue = healthTrimNum(cardio);
            eUnit = 'km';
            eSub = strength > 0
                ? '力量 $strength 次'
                : (ex.steps > 0 ? '步数 ${ex.steps}' : '今日已记录');
          } else if (strength > 0) {
            eValue = '$strength';
            eUnit = '次';
            eSub = ex.steps > 0 ? '步数 ${ex.steps}' : '今日已记录';
          } else if (ex.steps > 0) {
            if (ex.steps >= 10000) {
              eValue = healthTrimNum(ex.steps / 10000);
              eUnit = '万步';
            } else {
              eValue = '${ex.steps}';
              eUnit = '步';
            }
            eSub = '来自手机步数';
          }
        }

        // 饮食：今日三餐饱腹度平均值
        final diet = controller.dietOf(today);
        String dValue = '—';
        String dUnit = '';
        String dSub = '今日待记录';
        var dDone = false;
        if (diet != null) {
          dDone = true;
          final avg = (diet.breakfast + diet.lunch + diet.dinner) / 3;
          dValue = avg.toStringAsFixed(1);
          dUnit = '/10';
          dSub = '早${diet.breakfast} 午${diet.lunch} 晚${diet.dinner}';
        }

        return Row(
          children: [
            _OverviewItem(
              icon: Icons.fitness_center_rounded,
              label: '今日锻炼',
              value: eValue,
              unit: eUnit,
              sub: eSub,
              highlightSub: eDone,
              onTap: () => onTapTab(0),
            ),
            _overviewDivider(context),
            _OverviewItem(
              icon: Icons.restaurant_rounded,
              label: '今日饱腹',
              value: dValue,
              unit: dUnit,
              sub: dSub,
              highlightSub: dDone,
              onTap: () => onTapTab(1),
            ),
            _overviewDivider(context),
            _OverviewItem(
              icon: Icons.monitor_weight_outlined,
              label: '体重',
              value: wValue,
              unit: wValue == '—' ? '' : '斤',
              sub: wSub,
              highlightSub: wToday != null,
              onTap: () => onTapTab(2),
            ),
          ],
        );
      }),
    );
  }

  Widget _overviewDivider(BuildContext context) => Container(
        width: 1,
        height: 38,
        color: healthInk(context).withValues(alpha: 0.08),
      );
}

class _OverviewItem extends StatelessWidget {
  const _OverviewItem({
    required this.icon,
    required this.label,
    required this.value,
    required this.unit,
    required this.sub,
    required this.highlightSub,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final String value;
  final String unit;
  final String sub;
  final bool highlightSub;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final subColor =
        highlightSub ? kHealthAccent.ink(context) : healthSub(context);
    return Expanded(
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 4, horizontal: 6),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(icon, size: 13, color: kHealthAccent.ink(context)),
                  const SizedBox(width: 4),
                  Text(
                    label,
                    style: TextStyle(
                      fontSize: 10.5,
                      fontWeight: FontWeight.w600,
                      color: healthSub(context),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 5),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.baseline,
                textBaseline: TextBaseline.alphabetic,
                children: [
                  Text(
                    value,
                    style: TextStyle(
                      fontSize: 21,
                      fontWeight: FontWeight.w800,
                      height: 1.0,
                      color: healthInk(context),
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                  if (unit.isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.only(left: 2),
                      child: Text(
                        unit,
                        style: TextStyle(
                          fontSize: 10,
                          color: healthSub(context),
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 4),
              Text(
                sub,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 10,
                  color: subColor,
                  fontWeight: highlightSub ? FontWeight.w600 : FontWeight.normal,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------- Tab 切换条

class _HealthTabBar extends StatelessWidget {
  const _HealthTabBar({required this.index, required this.onChanged});

  final int index;
  final ValueChanged<int> onChanged;

  static const List<({IconData icon, String label})> _tabs = [
    (icon: Icons.fitness_center_rounded, label: '锻炼'),
    (icon: Icons.restaurant_rounded, label: '饮食'),
    (icon: Icons.monitor_weight_outlined, label: '体重'),
    (icon: Icons.calendar_month_rounded, label: '日历'),
  ];

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.fromLTRB(18, 12, 18, 2),
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: glassFill(context),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: glassStroke(context)),
      ),
      child: Row(
        children: List<Widget>.generate(_tabs.length, (i) {
          final selected = i == index;
          final tab = _tabs[i];
          return Expanded(
            child: Semantics(
              button: true,
              selected: selected,
              label: '${tab.label}记录',
              excludeSemantics: true,
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () => onChanged(i),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 180),
                  padding: const EdgeInsets.symmetric(vertical: 10),
                  decoration: BoxDecoration(
                    color: selected
                        ? kHealthAccent.fill(context)
                        : Colors.transparent,
                    borderRadius: BorderRadius.circular(11),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(
                        tab.icon,
                        size: 16,
                        color: selected
                            ? kHealthAccent.on(context)
                            : healthSub(context),
                      ),
                      const SizedBox(width: 5),
                      Text(
                        tab.label,
                        style: TextStyle(
                          fontSize: 13.5,
                          fontWeight:
                              selected ? FontWeight.w700 : FontWeight.w500,
                          color: selected
                              ? kHealthAccent.on(context)
                              : healthInk(context),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          );
        }),
      ),
    );
  }
}