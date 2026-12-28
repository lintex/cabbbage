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
class RaceRecordPage extends StatefulWidget {
  const RaceRecordPage({super.key});

  @override
  State<RaceRecordPage> createState() => _RaceRecordPageState();
}

class _RaceRecordPageState extends State<RaceRecordPage> {
  late final Database db;
  late final RaceRecordController ctrl;
  late final RaceExtraController extraCtrl;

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
      padding: const EdgeInsets.fromLTRB(18, 4, 18, 4),
      child: Row(
        children: [
          Obx(() {
            final n = ctrl.records.length;
            return Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
              decoration: BoxDecoration(
                color: glassFill(context),
                borderRadius: BorderRadius.circular(11),
                border: Border.all(color: glassStroke(context)),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.emoji_events_outlined,
                      size: 16, color: kRaceAccent.ink(context)),
                  const SizedBox(width: 5),
                  Text(
                    '共 $n 场',
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                      color: raceInk(context),
                    ),
                  ),
                ],
              ),
            );
          }),
          const Spacer(),
          Semantics(
            button: true,
            label: '添加参赛记录',
            excludeSemantics: true,
            child: Material(
              color: kRaceAccent.fill(context),
              borderRadius: BorderRadius.circular(11),
              clipBehavior: Clip.antiAlias,
              child: InkWell(
                onTap: () => _openEdit(),
                child: Padding(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.add_rounded,
                          size: 17, color: kRaceAccent.on(context)),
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
                    const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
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

  Widget _recordCard(BuildContext context, RaceRecord r) {
    final location = _locationText(r);
    final finish = r.finishTime.trim();
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () => _openDetail(r),
      child: GlassPanel(
        margin: const EdgeInsets.fromLTRB(18, 8, 18, 0),
        padding: const EdgeInsets.fromLTRB(14, 12, 12, 12),
        borderRadius: 16,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(
                    color: kRaceAccent.tint(context,
                        lightAlpha: 0.14, darkAlpha: 0.22),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(
                    '第 ${r.no} 场',
                    style: TextStyle(
                      fontSize: 10.5,
                      fontWeight: FontWeight.w700,
                      color: kRaceAccent.ink(context),
                    ),
                  ),
                ),
                if (r.event.trim().isNotEmpty) ...[
                  const SizedBox(width: 5),
                  RacePill(text: r.event, accent: kRaceAccent),
                ],
                const Spacer(),
                Text(
                  r.dateShortLabel,
                  style: TextStyle(fontSize: 11.5, color: raceSub(context)),
                ),
              ],
            ),
            const SizedBox(height: 7),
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
            if (r.raceTypes.isNotEmpty) ...[
              const SizedBox(height: 7),
              Wrap(
                spacing: 5,
                runSpacing: 5,
                children: [
                  for (var i = 0; i < r.raceTypes.length; i++)
                    RacePill(text: r.raceTypes[i], accent: _typeAccent(i)),
                ],
              ),
            ],
            if (location.isNotEmpty) ...[
              const SizedBox(height: 7),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Padding(
                    padding: const EdgeInsets.only(top: 1.5),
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
                    ),
                  ),
                ],
              ),
            ],
            const SizedBox(height: 9),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
              decoration: BoxDecoration(
                color: raceSurface(context),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Row(
                children: [
                  _stat(context, '完赛成绩', finish.isEmpty ? '--' : finish),
                  _stat(context, '排名', r.rank == null ? '--' : '${r.rank}'),
                  _stat(context, '完赛比例', r.finishPercentText,
                      accent: kRaceGreen),
                ],
              ),
            ),
            if (r.note.trim().isNotEmpty) ...[
              const SizedBox(height: 7),
              Text(
                r.note.trim(),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontSize: 11, color: raceSub(context)),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _stat(BuildContext context, String label, String value,
      {AppAccent? accent}) {
    return Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: TextStyle(fontSize: 10, color: raceSub(context)),
          ),
          const SizedBox(height: 2),
          Text(
            value,
            style: TextStyle(
              fontSize: 14.5,
              fontWeight: FontWeight.w700,
              color: accent?.ink(context) ?? raceInk(context),
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ],
      ),
    );
  }
}