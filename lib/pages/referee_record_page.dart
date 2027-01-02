import 'package:cabbbage/components/my_quote_footer.dart';
import 'package:cabbbage/controllers/referee_record_controller.dart';
import 'package:cabbbage/models/referee_record.dart';
import 'package:cabbbage/pages/raceAssistantPage/race_style.dart';
import 'package:cabbbage/theme/app_colors.dart';
import 'package:cabbbage/theme/glass.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';

/// 执裁记录列表：按比赛日期倒序排列，最新赛事在最上面。
///
/// 卡片结构与参赛记录一致（液态玻璃卡片 + 右侧超大号淡色场次数字），
/// 只展示赛事基本信息：项目 / 类型标签、日期、赛事名称、地点、备注。
class RefereeRecordPage extends StatefulWidget {
  const RefereeRecordPage({super.key});

  @override
  State<RefereeRecordPage> createState() => _RefereeRecordPageState();
}

class _RefereeRecordPageState extends State<RefereeRecordPage> {
  static const AppAccent _accent = kAccentPurple;

  late final RefereeRecordController ctrl;

  @override
  void initState() {
    super.initState();
    ctrl = Get.find<RefereeRecordController>();
  }

  Future<void> _openEdit([RefereeRecord? record]) async {
    await Get.toNamed('/refereeRecordEdit', arguments: record);
  }

  Future<void> _confirmDelete(RefereeRecord record) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('删除执裁记录'),
        content: Text('「${record.name}」将从执裁记录中删除'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('取消'),
          ),
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            style: TextButton.styleFrom(foregroundColor: appDanger(ctx)),
            child: const Text('删除'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    ctrl.deleteRecord(record.id);
    if (!mounted) return;
    Get.snackbar(
      '已删除',
      '「${record.name}」已从执裁记录中删除',
      duration: const Duration(seconds: 1),
      snackPosition: SnackPosition.BOTTOM,
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: const GlassBar(
        title: Text('执裁记录', style: TextStyle(fontSize: 18)),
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
                  final r = list[index];
                  final ordinal = r.no > 0 ? r.no : list.length - index;
                  return _recordCard(context, r, ordinal);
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
                  final n = ctrl.records.length;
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
                        Icon(Icons.gavel_rounded,
                            size: 16, color: _accent.ink(context)),
                        const SizedBox(width: 6),
                        Text(
                          '共 $n 场',
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w700,
                            color: raceInk(context),
                          ),
                        ),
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
            label: '添加执裁记录',
            onTap: () => _openEdit(),
            excludeSemantics: true,
            child: Material(
              color: _accent.fill(context),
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
                            size: 18, color: _accent.on(context)),
                        const SizedBox(width: 2),
                        Text(
                          '添加记录',
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w600,
                            color: _accent.on(context),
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
                color: raceTint(context, _accent),
                shape: BoxShape.circle,
              ),
              child: Icon(Icons.gavel_rounded,
                  size: 34, color: _accent.ink(context)),
            ),
            const SizedBox(height: 14),
            Text(
              '还没有执裁记录',
              style: TextStyle(
                fontSize: 15.5,
                fontWeight: FontWeight.w700,
                color: raceInk(context),
              ),
            ),
            const SizedBox(height: 16),
            ElevatedButton.icon(
              style: ElevatedButton.styleFrom(
                backgroundColor: _accent.fill(context),
                foregroundColor: _accent.on(context),
                elevation: 0,
                padding:
                    const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(24),
                ),
              ),
              onPressed: () => _openEdit(),
              icon: const Icon(Icons.add_rounded, size: 18),
              label: const Text('添加执裁记录'),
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

  String _locationText(RefereeRecord r) {
    final p = r.province.trim();
    final c = r.city.trim();
    if (p.isEmpty) return c;
    if (c.isEmpty) return p;
    if (p == c) return p;
    return '$p $c';
  }

  String _semanticsLabel(RefereeRecord r) {
    final parts = <String>[r.name];
    if (r.dateShortLabel.trim().isNotEmpty) {
      parts.add(r.dateShortLabel.trim());
    }
    final location = _locationText(r);
    if (location.isNotEmpty) parts.add(location);
    if (r.event.trim().isNotEmpty) parts.add(r.event.trim());
    parts.addAll(r.raceTypes.where((e) => e.trim().isNotEmpty));
    if (r.note.trim().isNotEmpty) parts.add(r.note.trim());
    return parts.join('，');
  }

  Widget _recordCard(BuildContext context, RefereeRecord r, int ordinal) {
    final dark = raceDark(context);
    return Semantics(
      button: true,
      label: _semanticsLabel(r),
      onTap: () => _openEdit(r),
      onLongPress: () => _confirmDelete(r),
      excludeSemantics: true,
      child: GlassPanel(
        margin: const EdgeInsets.fromLTRB(16, 10, 16, 0),
        padding: EdgeInsets.zero,
        borderRadius: 20,
        clipBehavior: Clip.antiAlias,
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: () => _openEdit(r),
            onLongPress: () => _confirmDelete(r),
            splashColor: _accent.base.withValues(alpha: 0.10),
            highlightColor: _accent.base.withValues(alpha: 0.05),
            child: Stack(
              children: [
                // 右侧超大号淡色场次数字：纯背景装饰，不拦截点击
                if (ordinal > 0)
                  Positioned(
                    right: 2,
                    top: 16,
                    child: IgnorePointer(
                      child: ExcludeSemantics(
                        child: Text(
                          '$ordinal',
                          style: TextStyle(
                            fontSize: 88,
                            fontWeight: FontWeight.w900,
                            height: 0.9,
                            letterSpacing: -3,
                            color: _accent.ink(context).withValues(
                              alpha: dark ? 0.14 : 0.09,
                            ),
                            fontFeatures: const [
                              FontFeature.tabularFigures()
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(15, 13, 15, 13),
                  child: _content(context, r),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _content(BuildContext context, RefereeRecord r) {
    final location = _locationText(r);
    final note = r.note.trim();
    final date = r.dateShortLabel.trim();

    final pills = <Widget>[
      if (r.event.trim().isNotEmpty)
        RacePill(text: r.event.trim(), accent: _accent),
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
            fontSize: 16.5,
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
                    maxLines: 2,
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
      ],
    );
  }
}
