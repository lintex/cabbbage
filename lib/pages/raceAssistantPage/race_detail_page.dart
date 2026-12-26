import 'package:cabbbage/components/my_quote_footer.dart';
import 'package:cabbbage/components/my_section_card.dart';
import 'package:cabbbage/controllers/race_extra_controller.dart';
import 'package:cabbbage/models/database.dart';
import 'package:cabbbage/models/marathon.dart';
import 'package:cabbbage/models/race_extra.dart';
import 'package:cabbbage/pages/raceAssistantPage/race_style.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:cabbbage/theme/glass.dart';

/// 赛事详情页：点击比赛助手里的赛事卡片进入，展示本赛事的完整信息。
/// 编辑与删除操作集中在详情页，避免列表卡片误触。
class RaceDetailPage extends StatefulWidget {
  const RaceDetailPage({super.key});

  @override
  State<RaceDetailPage> createState() => _RaceDetailPageState();
}

class _RaceDetailPageState extends State<RaceDetailPage> {
  late final Database db;
  final RaceExtraController extraCtrl = Get.find<RaceExtraController>();
  int? _raceId;

  @override
  void initState() {
    super.initState();
    db = Get.find<Database>();
    final args = Get.arguments;
    if (args is Marathon) {
      _raceId = args.id;
    } else if (args is int) {
      _raceId = args;
    } else if (args is Map && args['marathon'] is Marathon) {
      _raceId = (args['marathon'] as Marathon).id;
    }
  }

  Marathon? _findRace() {
    final id = _raceId;
    if (id == null) return null;
    for (final m in db.rawMarathons.whereType<Marathon>()) {
      if (m.id == id) return m;
    }
    return null;
  }

  Future<void> _openEdit(Marathon m) async {
    await Get.toNamed('/raceEdit', arguments: {
      'marathon': m,
      'extra': extraCtrl.effectiveExtra(m),
    });
  }

  Future<void> _confirmDelete(Marathon m) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => GlassAlertDialog(
        title: const Text('删除比赛'),
        content: Text('确定删除「${m.name}」吗？删除后无法恢复。'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('取消'),
          ),
          TextButton(
            style: TextButton.styleFrom(foregroundColor: kRaceRed),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('删除'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    await db.deleteMarathon(m.id);
    extraCtrl.removeExtra(m.id);
    Get.snackbar(
      '已删除',
      '「${m.name}」已删除',
      duration: const Duration(seconds: 1),
      snackPosition: SnackPosition.BOTTOM,
    );
    if (mounted) Navigator.of(context).pop(true);
  }

  @override
  Widget build(BuildContext context) {
    return Obx(() {
      final m = _findRace();
      if (m == null) {
        return Scaffold(
          appBar: GlassBar(
            title: const Text('赛事详情', style: TextStyle(fontSize: 18)),
            centerTitle: true,
            leading: IconButton(
              icon: const Icon(Icons.arrow_back_ios_new_rounded),
              onPressed: () => Navigator.of(context).maybePop(),
            ),
          ),
          body: Center(
            child: Text(
              '赛事不存在或已被删除',
              style: TextStyle(fontSize: 13, color: raceSub(context)),
            ),
          ),
        );
      }
      final status = extraCtrl.statusOf(m);
      final ex = extraCtrl.effectiveExtra(m);
      return Scaffold(
        appBar: GlassBar(
          title: const Text('赛事详情', style: TextStyle(fontSize: 18)),
          centerTitle: true,
          leading: IconButton(
            icon: const Icon(Icons.arrow_back_ios_new_rounded),
            onPressed: () => Navigator.of(context).maybePop(),
          ),
          actions: [
            IconButton(
              tooltip: '编辑赛事',
              icon: const Icon(Icons.edit_outlined),
              onPressed: () => _openEdit(m),
            ),
          ],
        ),
        body: ListView(
          padding: const EdgeInsets.only(bottom: 40),
          children: [
            _heroCard(context, m, ex, status),
            _basicCard(context, m, ex, status),
            _locationCard(context, m),
            _arrangementCard(context, m),
            _actionButtons(context, m),
            // 随机语录：列表最后一项，随页面滚动
            const MyQuoteFooter(),
          ],
        ),
      );
    });
  }

  // ---------------------------------------------------------------- 顶部总览

  Widget _heroCard(
      BuildContext context, Marathon m, RaceExtra ex, String status) {
    final dark = raceDark(context);
    final statusColor = raceStatusColor(status);
    final cd = raceCountdown(m.time);
    final lotteryText = raceLotteryDateTimeText(ex);
    final lotteryHint = status == '待抽签' ? raceLotteryHint(ex) : '';
    final hasLottery = lotteryText.isNotEmpty;
    final countdownMuted = cd.expired || m.time == null;

    return Container(
      margin: const EdgeInsets.fromLTRB(18, 6, 18, 0),
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            kRaceAccent.withOpacity(dark ? 0.24 : 0.16),
            kRaceAccent.withOpacity(dark ? 0.10 : 0.05),
          ],
        ),
        borderRadius: BorderRadius.circular(18),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              RacePill(text: status, color: statusColor),
              if (ex.events.isNotEmpty)
                RacePill(text: ex.events, color: kRaceAccent),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            m.name,
            style: TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.w800,
              height: 1.25,
              color: raceInk(context),
            ),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Icon(Icons.calendar_today_rounded,
                  size: 14, color: raceSub(context)),
              const SizedBox(width: 5),
              Expanded(
                child: Text(
                  raceDateTimeText(m.time),
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w500,
                    color: raceInk(context),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(
              color: raceSurface(context),
              borderRadius: BorderRadius.circular(13),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        m.time == null
                            ? '比赛时间'
                            : (cd.expired ? '已结束' : '距离比赛'),
                        style:
                            TextStyle(fontSize: 10.5, color: raceSub(context)),
                      ),
                      const SizedBox(height: 3),
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.baseline,
                        textBaseline: TextBaseline.alphabetic,
                        children: [
                          Text(
                            cd.value,
                            style: TextStyle(
                              fontSize: 28,
                              fontWeight: FontWeight.w800,
                              height: 1.0,
                              color: countdownMuted
                                  ? raceSub(context)
                                  : kRaceAccent,
                              fontFeatures: const [
                                FontFeature.tabularFigures()
                              ],
                            ),
                          ),
                          if (cd.unit.isNotEmpty) ...[
                            const SizedBox(width: 3),
                            Text(
                              cd.unit,
                              style: TextStyle(
                                  fontSize: 11, color: raceSub(context)),
                            ),
                          ],
                        ],
                      ),
                    ],
                  ),
                ),
                if (hasLottery) ...[
                  Container(
                    width: 1,
                    height: 36,
                    color: raceInk(context).withOpacity(0.08),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '抽签时间',
                          style: TextStyle(
                              fontSize: 10.5, color: raceSub(context)),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          lotteryText,
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w600,
                            color: raceInk(context),
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        if (lotteryHint.isNotEmpty)
                          Padding(
                            padding: const EdgeInsets.only(top: 2),
                            child: Text(
                              lotteryHint,
                              style: TextStyle(
                                fontSize: 10.5,
                                fontWeight: FontWeight.w600,
                                color: statusColor,
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  // ---------------------------------------------------------------- 信息卡片

  Widget _basicCard(
      BuildContext context, Marathon m, RaceExtra ex, String status) {
    final lotteryText = raceLotteryDateTimeText(ex);
    final lotteryHint = status == '待抽签' ? raceLotteryHint(ex) : '';
    return MySectionCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const RaceCardHeader(
            icon: Icons.event_note_rounded,
            title: '赛事信息',
          ),
          const SizedBox(height: 10),
          RaceInfoTile(
            icon: Icons.calendar_today_outlined,
            label: '比赛时间',
            value: raceDateTimeText(m.time),
          ),
          RaceInfoTile(
            icon: Icons.category_outlined,
            label: '比赛类型',
            value: ex.events,
          ),
          RaceInfoTile(
            icon: Icons.flag_outlined,
            label: '比赛状态',
            value: status,
            valueColor: raceStatusColor(status),
          ),
          if (lotteryText.isNotEmpty)
            RaceInfoTile(
              icon: Icons.hourglass_bottom_rounded,
              label: '抽签时间',
              value: lotteryHint.isEmpty
                  ? lotteryText
                  : '$lotteryText（$lotteryHint）',
            ),
        ],
      ),
    );
  }

  Widget _locationCard(BuildContext context, Marathon m) {
    return MySectionCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const RaceCardHeader(
            icon: Icons.place_outlined,
            title: '起终点',
          ),
          const SizedBox(height: 10),
          RaceInfoTile(
            icon: Icons.trip_origin_rounded,
            label: '比赛起点',
            value: m.start ?? '',
          ),
          RaceInfoTile(
            icon: Icons.sports_score_rounded,
            label: '比赛终点',
            value: m.finish ?? '',
          ),
        ],
      ),
    );
  }

  Widget _arrangementCard(BuildContext context, Marathon m) {
    return MySectionCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const RaceCardHeader(
            icon: Icons.luggage_rounded,
            title: '参赛安排',
          ),
          const SizedBox(height: 10),
          RaceInfoTile(
            icon: Icons.hotel_rounded,
            label: '酒店',
            value: m.hotel ?? '',
          ),
          RaceInfoTile(
            icon: Icons.inventory_2_outlined,
            label: '领物点',
            value: m.packet ?? '',
          ),
          RaceInfoTile(
            icon: Icons.confirmation_number_outlined,
            label: '参赛号',
            value: m.bibNumber ?? '',
          ),
        ],
      ),
    );
  }

  Widget _actionButtons(BuildContext context, Marathon m) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(18, 16, 18, 0),
      child: Row(
        children: [
          Expanded(
            child: SizedBox(
              height: 46,
              child: ElevatedButton.icon(
                onPressed: () => _openEdit(m),
                icon: const Icon(Icons.edit_rounded, size: 17),
                label: const Text(
                  '编辑赛事',
                  style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
                ),
                style: ElevatedButton.styleFrom(
                  backgroundColor: kRaceAccent,
                  foregroundColor: Colors.white,
                  elevation: 0,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(13),
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(width: 10),
          SizedBox(
            width: 96,
            height: 46,
            child: OutlinedButton.icon(
              onPressed: () => _confirmDelete(m),
              icon: const Icon(Icons.delete_outline_rounded, size: 17),
              label: const Text(
                '删除',
                style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
              ),
              style: OutlinedButton.styleFrom(
                foregroundColor: kRaceRed,
                side: BorderSide(color: kRaceRed.withOpacity(0.45)),
                padding: const EdgeInsets.symmetric(horizontal: 4),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(13),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}