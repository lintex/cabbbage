import 'dart:math' as math;

import 'package:cabbbage/components/my_quote_footer.dart';
import 'package:cabbbage/controllers/race_extra_controller.dart';
import 'package:cabbbage/controllers/race_record_controller.dart';
import 'package:cabbbage/models/database.dart';
import 'package:cabbbage/models/marathon.dart';
import 'package:cabbbage/models/race_record.dart';
import 'package:cabbbage/pages/raceAssistantPage/race_style.dart';
import 'package:cabbbage/theme/app_colors.dart';
import 'package:cabbbage/theme/glass.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';

/// 比赛参赛记录列表：按「第几次比赛」（表格 ID）升序排列。
/// 数据来自用户表格的 66 场种子记录，也支持手动新增 / 编辑 / 删除；
/// 比赛助手里标记为「已完赛」的赛事会自动追加到这里。
///
/// 每张记录卡做成「参赛存根」：左侧票根是场次编号，撕票虚线右侧是
/// 赛事名称、项目/级别标签、日期地点与整合后的成绩 + 完赛比例。
class RaceRecordPage extends StatefulWidget {
  const RaceRecordPage({super.key});

  @override
  State<RaceRecordPage> createState() => _RaceRecordPageState();
}

class _RaceRecordPageState extends State<RaceRecordPage> {
  late final Database db;
  late final RaceRecordController ctrl;
  late final RaceExtraController extraCtrl;

  /// 左侧票根宽度
  static const double _stubWidth = 70;

  @override
  void initState() {
    super.initState();
    db = Get.find<Database>();
    ctrl = Get.find<RaceRecordController>();
    extraCtrl = Get.find<RaceExtraController>();
    WidgetsBinding.instance.addPostFrameCallback((_) => _syncCompletedRaces());
  }

  /// 兜底同步：比赛助手里已经是「已完赛」、但还没进入参赛记录的赛事补进来。
  Future<void> _syncCompletedRaces() async {
    try {
      await db.fetchMarathons();
      if (!mounted) return;
      final added = ctrl.syncCompletedMarathons(
        db.rawMarathons.whereType<Marathon>(),
        extraCtrl,
      );
      if (added > 0 && mounted) {
        Get.snackbar(
          '已同步完赛记录',
          '比赛助手中已完赛的 $added 场比赛已加入参赛记录',
          duration: const Duration(seconds: 2),
          snackPosition: SnackPosition.BOTTOM,
        );
      }
    } catch (_) {
      // 赛事数据读取失败不影响参赛记录列表展示
    }
  }

  Future<void> _openEdit([RaceRecord? record]) async {
    await Get.toNamed('/raceRecordEdit', arguments: record);
  }

  Future<void> _openDetail(RaceRecord record) async {
    await Get.toNamed('/raceDetail', arguments: record);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: const GlassBar(
        title: Text('参赛记录', style: TextStyle(fontSize: 18)),
        centerTitle: true,
        leading: GlassBackButton(),
      ),
      body: Column(
        children: [
          _buildTopBar(context),
          Expanded(
            child: Obx(() {
              final list = ctrl.records.toList();
              if (list.isEmpty) return _buildEmpty(context);
              return ListView.builder(
                padding: const EdgeInsets.only(bottom: 40),
                itemCount: list.length + 1,
                itemBuilder: (context, index) {
                  if (index == list.length) return const MyQuoteFooter();
                  return _recordCard(context, list[index]);
                },
              );
            }),
          ),
        ],
      ),
    );
  }

  // ---------------------------------------------------------------- 顶部操作条

  Widget _buildTopBar(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 6),
      child: Row(
        children: [
          Expanded(
            child: Align(
              alignment: Alignment.centerLeft,
              child: FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Obx(() {
                  final list = ctrl.records;
                  final n = list.length;
                  final finished =
                      list.where((r) => r.finishTime.trim().isNotEmpty).length;
                  return Container(
                    height: 44,
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    decoration: BoxDecoration(
                      color: glassFill(context),
                      borderRadius: BorderRadius.circular(22),
                      border: Border.all(color: glassStroke(context)),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.emoji_events_outlined,
                            size: 16, color: kRaceAccent.ink(context)),
                        const SizedBox(width: 6),
                        Text(
                          '共 $n 场',
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w700,
                            color: raceInk(context),
                          ),
                        ),
                        if (finished > 0) ...[
                          const SizedBox(width: 7),
                          Container(
                            width: 3,
                            height: 3,
                            decoration: BoxDecoration(
                              color: raceSub(context),
                              shape: BoxShape.circle,
                            ),
                          ),
                          const SizedBox(width: 7),
                          Text(
                            '完赛 $finished 场',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w500,
                              color: raceSub(context),
                            ),
                          ),
                        ],
                      ],
                    ),
                  );
                }),
              ),
            ),
          ),
          const SizedBox(width: 8),
          Semantics(
            button: true,
            label: '添加参赛记录',
            onTap: () => _openEdit(),
            excludeSemantics: true,
            child: Material(
              color: kRaceAccent.fill(context),
              borderRadius: BorderRadius.circular(22),
              clipBehavior: Clip.antiAlias,
              child: InkWell(
                onTap: () => _openEdit(),
                child: SizedBox(
                  height: 44,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 14),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.add_rounded,
                            size: 18, color: kRaceAccent.on(context)),
                        const SizedBox(width: 2),
                        Text(
                          '添加记录',
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w600,
                            color: kRaceAccent.on(context),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ---------------------------------------------------------------- 空状态

  Widget _buildEmpty(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 32),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              width: 76,
              height: 76,
              decoration: BoxDecoration(
                color: raceTint(context, kRaceAccent),
                shape: BoxShape.circle,
              ),
              child: Icon(Icons.emoji_events_outlined,
                  size: 36, color: kRaceAccent.ink(context)),
            ),
            const SizedBox(height: 14),
            Text(
              '还没有参赛记录',
              style: TextStyle(
                fontSize: 15.5,
                fontWeight: FontWeight.w700,
                color: raceInk(context),
              ),
            ),
            const SizedBox(height: 6),
            Text(
              '记录每一场比赛的成绩与排名',
              style: TextStyle(fontSize: 12, color: raceSub(context)),
            ),
            const SizedBox(height: 16),
            ElevatedButton.icon(
              style: ElevatedButton.styleFrom(
                backgroundColor: kRaceAccent.fill(context),
                foregroundColor: kRaceAccent.on(context),
                elevation: 0,
                padding:
                    const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(24),
                ),
              ),
              onPressed: () => _openEdit(),
              icon: const Icon(Icons.add_rounded, size: 18),
              label: const Text('添加第一场比赛'),
            ),
          ],
        ),
      ),
    );
  }

  // ---------------------------------------------------------------- 列表卡片

  AppAccent _typeAccent(int i) {
    switch (i % 4) {
      case 0:
        return kRaceBlue;
      case 1:
        return kRaceGreen;
      case 2:
        return kRaceYellow;
      default:
        return kRaceGrey;
    }
  }

  String _locationText(RaceRecord r) {
    final p = r.province.trim();
    final c = r.city.trim();
    if (p.isEmpty) return c;
    if (c.isEmpty) return p;
    if (p == c) return p;
    return '$p $c';
  }

  String _semanticsLabel(RaceRecord r) {
    final parts = <String>['第 ${r.no} 场', r.name];
    if (r.dateShortLabel.trim().isNotEmpty) parts.add(r.dateShortLabel);
    final finish = r.finishTime.trim();
    if (finish.isNotEmpty) parts.add('完赛成绩 $finish');
    if (r.finishPercent != null) parts.add('完赛比例 ${r.finishPercentText}');
    if (r.rank != null && r.finishPercent == null) parts.add('排名 ${r.rank}');
    return parts.join('，');
  }

  Widget _recordCard(BuildContext context, RaceRecord r) {
    final surface = raceTicketSurface(context);
    final stubTint = kRaceAccent.tint(
      context,
      lightAlpha: 0.10,
      darkAlpha: 0.18,
    );
    final seamColor = raceSub(context).withValues(alpha: 0.35);

    return Semantics(
      button: true,
      label: _semanticsLabel(r),
      onTap: () => _openDetail(r),
      excludeSemantics: true,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
        child: PhysicalShape(
          clipper: const _RecordStubClipper(seamX: _stubWidth),
          color: surface,
          elevation: raceDark(context) ? 1 : 2,
          shadowColor: Colors.black.withValues(alpha: 0.18),
          clipBehavior: Clip.antiAlias,
          child: Material(
            type: MaterialType.transparency,
            child: InkWell(
              onTap: () => _openDetail(r),
              splashColor: kRaceAccent.base.withValues(alpha: 0.10),
              highlightColor: kRaceAccent.base.withValues(alpha: 0.05),
              child: Stack(
                children: [
                  Positioned(
                    left: 0,
                    top: 0,
                    bottom: 0,
                    width: _stubWidth,
                    child: ColoredBox(color: stubTint),
                  ),
                  Positioned(
                    left: _stubWidth - 0.5,
                    top: 10,
                    bottom: 10,
                    width: 1,
                    child: CustomPaint(
                      painter: _VerticalDashedPainter(color: seamColor),
                    ),
                  ),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      SizedBox(
                        width: _stubWidth,
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                              vertical: 14, horizontal: 6),
                          child: _stub(context, r),
                        ),
                      ),
                      Expanded(
                        child: Padding(
                          padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
                          child: _content(context, r),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  /// 左侧票根：大号场次编号（第 / 66 / 场）。
  Widget _stub(BuildContext context, RaceRecord r) {
    final color = kRaceAccent.ink(context);
    final sideStyle = TextStyle(
      fontSize: 10.5,
      fontWeight: FontWeight.w600,
      height: 1.2,
      color: color,
    );
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text('第', style: sideStyle),
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 2),
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              '${r.no}',
              style: TextStyle(
                fontSize: 26,
                fontWeight: FontWeight.w800,
                height: 1.0,
                color: color,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ),
        ),
        Text('场', style: sideStyle),
      ],
    );
  }

  Widget _content(BuildContext context, RaceRecord r) {
    final location = _locationText(r);
    final note = r.note.trim();
    final date = r.dateShortLabel.trim();

    final pills = <Widget>[
      if (r.event.trim().isNotEmpty)
        RacePill(text: r.event.trim(), accent: kRaceAccent),
      for (var i = 0; i < r.raceTypes.length; i++)
        RacePill(text: r.raceTypes[i], accent: _typeAccent(i)),
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: pills.isEmpty
                  ? const SizedBox.shrink()
                  : Wrap(spacing: 5, runSpacing: 5, children: pills),
            ),
            if (date.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(left: 8, top: 2),
                child: Text(
                  date,
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w600,
                    color: raceSub(context),
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ),
          ],
        ),
        const SizedBox(height: 8),
        Text(
          r.name,
          style: TextStyle(
            fontSize: 15.5,
            fontWeight: FontWeight.w700,
            height: 1.25,
            color: raceInk(context),
          ),
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
        ),
        if (location.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: const EdgeInsets.only(top: 1),
                  child: Icon(Icons.place_outlined,
                      size: 13, color: raceSub(context)),
                ),
                const SizedBox(width: 4),
                Expanded(
                  child: Text(
                    location,
                    style: TextStyle(
                      fontSize: 11.5,
                      color: raceSub(context),
                      height: 1.35,
                    ),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ),
          ),
        if (note.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: const EdgeInsets.only(top: 1),
                  child: Icon(Icons.sticky_note_2_outlined,
                      size: 12, color: raceSub(context)),
                ),
                const SizedBox(width: 4),
                Expanded(
                  child: Text(
                    note,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 11.5,
                      color: raceSub(context),
                      height: 1.35,
                    ),
                  ),
                ),
              ],
            ),
          ),
        if (_hasStats(r)) ...[
          const SizedBox(height: 10),
          Container(height: 1, color: appLine(context)),
          const SizedBox(height: 9),
          _stats(context, r),
        ],
      ],
    );
  }

  bool _hasStats(RaceRecord r) {
    final hasRatio = r.finishPercent != null;
    final hasRankOnly = !hasRatio && r.rank != null;
    return r.finishTime.trim().isNotEmpty || hasRatio || hasRankOnly;
  }

  /// 成绩与比例合并展示：完赛成绩 ｜ 完赛比例 + 排名/人数。
  Widget _stats(BuildContext context, RaceRecord r) {
    final finish = r.finishTime.trim();
    final percent = r.finishPercent;
    final rank = r.rank;
    final hasRatio = percent != null;
    final hasRankOnly = !hasRatio && rank != null;

    final labelStyle = TextStyle(
      fontSize: 10.5,
      fontWeight: FontWeight.w500,
      height: 1.3,
      color: raceSub(context),
    );
    final valueStyle = TextStyle(
      fontSize: 17.5,
      fontWeight: FontWeight.w800,
      height: 1.1,
      color: raceInk(context),
      fontFeatures: const [FontFeature.tabularFigures()],
    );

    return Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        if (finish.isNotEmpty)
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('完赛成绩', style: labelStyle),
                const SizedBox(height: 3),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(finish, style: valueStyle),
                ),
              ],
            ),
          ),
        if (finish.isNotEmpty && (hasRatio || hasRankOnly))
          const SizedBox(width: 12),
        if (hasRatio)
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('完赛比例', style: labelStyle),
                const SizedBox(height: 3),
                Row(
                  children: [
                    Text(
                      '$percent%',
                      style: valueStyle.copyWith(
                        color: kRaceAccent.ink(context),
                      ),
                    ),
                    const SizedBox(width: 5),
                    Expanded(
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerLeft,
                        child: Text(
                          '排名 $rank / ${r.ratioDenominator}',
                          style: TextStyle(
                            fontSize: 10.5,
                            fontWeight: FontWeight.w500,
                            color: raceSub(context),
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          )
        else if (hasRankOnly)
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('排名', style: labelStyle),
                const SizedBox(height: 3),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text('$rank', style: valueStyle),
                ),
              ],
            ),
          ),
      ],
    );
  }
}

/// 存根卡片轮廓：圆角矩形，在票根撕票线位置上下各切出半圆缺口。
class _RecordStubClipper extends CustomClipper<Path> {
  const _RecordStubClipper({required this.seamX});

  final double seamX;

  static const double _radius = 20;
  static const double _notchRadius = 8;

  @override
  Path getClip(Size size) {
    final body = Path()
      ..addRRect(RRect.fromRectAndRadius(
        Offset.zero & size,
        const Radius.circular(_radius),
      ));
    final holes = Path()
      ..addOval(Rect.fromCircle(center: Offset(seamX, 0), radius: _notchRadius))
      ..addOval(Rect.fromCircle(
          center: Offset(seamX, size.height), radius: _notchRadius));
    return Path.combine(PathOperation.difference, body, holes);
  }

  @override
  bool shouldReclip(covariant _RecordStubClipper oldClipper) =>
      oldClipper.seamX != seamX;
}

/// 竖向虚线（票根撕票线）。
class _VerticalDashedPainter extends CustomPainter {
  const _VerticalDashedPainter({required this.color});

  final Color color;

  static const double _dash = 4;
  static const double _gap = 4;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = 1
      ..strokeCap = StrokeCap.round;
    final x = size.width / 2;
    const step = _dash + _gap;
    for (double y = 0; y < size.height; y += step) {
      final end = math.min(y + _dash, size.height);
      canvas.drawLine(Offset(x, y), Offset(x, end), paint);
    }
  }

  @override
  bool shouldRepaint(covariant _VerticalDashedPainter oldDelegate) =>
      oldDelegate.color != color;
}
