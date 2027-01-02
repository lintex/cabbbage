import 'dart:math' as math;

import 'package:cabbbage/components/my_quote_footer.dart';
import 'package:cabbbage/controllers/race_extra_controller.dart';
import 'package:cabbbage/controllers/race_record_controller.dart';
import 'package:cabbbage/controllers/referee_record_controller.dart';
import 'package:cabbbage/models/database.dart';
import 'package:cabbbage/models/marathon.dart';
import 'package:cabbbage/models/race_extra.dart';
import 'package:cabbbage/models/race_record.dart';
import 'package:cabbbage/pages/raceAssistantPage/race_style.dart';
import 'package:cabbbage/theme/app_colors.dart';
import 'package:cabbbage/theme/glass.dart';
import 'package:cabbbage/tools/tools.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';

/// 比赛详情页（比赛助手 + 参赛记录共用）：
/// 参考机票 / 登机牌样式，把同一场比赛在两边的数据合并成一张「参赛凭证」。
///
/// - 从「马拉松比赛助手」进入：优先展示比赛日程信息（状态、抽签、倒计时），
///   若能按「赛事名称 + 日期」匹配到参赛记录，则把成绩、排名、人数一并合并展示；
/// - 从「参赛记录」进入：优先展示成绩与排名，若能匹配到比赛日程，则合并显示状态与抽签。
/// - 空字段不展示；排名与人数合成「完赛比例」，参赛号、地点、跑鞋等成对排布。
class RaceDetailPage extends StatefulWidget {
  const RaceDetailPage({super.key});

  @override
  State<RaceDetailPage> createState() => _RaceDetailPageState();
}

const double _kBandHeight = 300;
const double _kNoRouteBandHeight = 256;
const double _kTickerBottomHeight = 114;
const double _kPerforationHeight = 24;

class _RaceDetailPageState extends State<RaceDetailPage> {
  late final Database db;
  late final RaceExtraController extraCtrl;
  late final RaceRecordController recordCtrl;
  late final RefereeRecordController refereeCtrl;

  int? _sourceMarathonId;
  String? _sourceRecordId;
  bool _openedFromMarathon = false;
  int? _cachedMarathonId;
  String? _cachedRecordId;

  @override
  void initState() {
    super.initState();
    db = Get.find<Database>();
    extraCtrl = Get.find<RaceExtraController>();
    recordCtrl = Get.find<RaceRecordController>();
    refereeCtrl = Get.isRegistered<RefereeRecordController>()
        ? Get.find<RefereeRecordController>()
        : Get.put(RefereeRecordController());
    _parseArgs(Get.arguments);
  }

  void _parseArgs(dynamic args) {
    if (args is Marathon) {
      _sourceMarathonId = args.id;
      _openedFromMarathon = true;
    } else if (args is RaceRecord) {
      _sourceRecordId = args.id;
    } else if (args is int) {
      _sourceMarathonId = args;
      _openedFromMarathon = true;
    } else if (args is String) {
      _sourceRecordId = args;
    } else if (args is Map) {
      final m = args['marathon'];
      final r = args['record'];
      if (m is Marathon) {
        _sourceMarathonId = m.id;
        _openedFromMarathon = true;
      } else if (args['marathonId'] is int) {
        _sourceMarathonId = args['marathonId'] as int;
        _openedFromMarathon = true;
      }
      if (r is RaceRecord) {
        _sourceRecordId = r.id;
      } else if (args['recordId'] is String) {
        _sourceRecordId = args['recordId'] as String;
      }
      if (_sourceMarathonId == null && _sourceRecordId == null) {
        final id = args['id'];
        if (id is int) {
          _sourceMarathonId = id;
          _openedFromMarathon = true;
        } else if (id is String) {
          _sourceRecordId = id;
        }
      }
    }
  }

  // ------------------------------------------------------------ 比赛助手 / 参赛记录

  Marathon? _findMarathonById(int? id) {
    if (id == null) return null;
    for (final m in db.rawMarathons.whereType<Marathon>()) {
      if (m.id == id) return m;
    }
    return null;
  }

  RaceRecord? _findRecordById(String? id) {
    if (id == null) return null;
    return recordCtrl.byId(id);
  }

  bool _sameRace(Marathon m, RaceRecord r) {
    if (m.name.trim() != r.name.trim()) return false;
    final t = m.time;
    if (t != null) return r.date.trim() == Tools.fmtYMD(t);
    return true;
  }

  /// 比赛助手的赛事 → 参赛记录：有日期按名称 + 日期匹配；
  /// 没有日期时仅在同名记录唯一时合并，避免误配到其它年份。
  RaceRecord? _matchRecordFor(Marathon m) {
    final candidates =
        recordCtrl.records.where((r) => _sameRace(m, r)).toList();
    if (candidates.isEmpty) return null;
    if (m.time != null) return candidates.first;
    return candidates.length == 1 ? candidates.first : null;
  }

  /// 比赛助手的赛事是否已在执裁记录中（同上：名称 + 日期匹配）。
  bool _hasRefereeRecord(Marathon m, int refereeCount) {
    if (refereeCount == 0) return false;
    final name = m.name.trim();
    final time = m.time;
    return refereeCtrl.records.any((r) {
      if (r.name.trim() != name) return false;
      if (time == null) return true;
      return r.date.trim() == Tools.fmtYMD(time);
    });
  }

  /// 添加到参赛记录：复用比赛助手里的赛事名称、日期、起跑时间、比赛项目、
  /// 号码、起终点、酒店、领物点等数据。
  void _addToRaceRecords(Marathon m) {
    final added = recordCtrl.addFromMarathon(m, extraCtrl.effectiveExtra(m));
    Get.snackbar(
      added != null ? '已添加' : '已在参赛记录中',
      added != null
          ? '「${m.name.trim()}」已添加到参赛记录'
          : '「${m.name.trim()}」已在参赛记录中',
      duration: const Duration(seconds: 1),
      snackPosition: SnackPosition.BOTTOM,
    );
  }

  /// 添加到执裁记录：复用赛事名称、日期、起跑时间、比赛项目、赛事类型。
  void _addToRefereeRecords(Marathon m) {
    final added = refereeCtrl.addFromMarathon(m, extraCtrl.effectiveExtra(m));
    Get.snackbar(
      added != null ? '已添加' : '已在执裁记录中',
      added != null
          ? '「${m.name.trim()}」已添加到执裁记录'
          : '「${m.name.trim()}」已在执裁记录中',
      duration: const Duration(seconds: 1),
      snackPosition: SnackPosition.BOTTOM,
    );
  }

  /// 参赛记录 → 比赛助手的赛事：优先日期完全一致的，其次唯一的同名无日期赛事。
  Marathon? _matchMarathonFor(RaceRecord r) {
    final all = db.rawMarathons
        .whereType<Marathon>()
        .where((m) => _sameRace(m, r))
        .toList();
    if (all.isEmpty) return null;
    final exact = all.where((m) => m.time != null).toList();
    if (exact.isNotEmpty) return exact.first;
    return all.length == 1 ? all.first : null;
  }

  // ------------------------------------------------------------ 编辑 / 删除

  Future<void> _openEditMarathon(Marathon m) async {
    await Get.toNamed('/raceEdit', arguments: {
      'marathon': m,
      'extra': extraCtrl.effectiveExtra(m),
    });
  }

  Future<void> _openEditRecord(RaceRecord r) async {
    await Get.toNamed('/raceRecordEdit', arguments: r);
  }

  Future<void> _confirmDeleteMarathon(Marathon m,
      {required bool keepOpen}) async {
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
            style: TextButton.styleFrom(foregroundColor: kRaceRed.ink(ctx)),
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
      '「${m.name}」已从比赛日程中删除',
      duration: const Duration(seconds: 1),
      snackPosition: SnackPosition.BOTTOM,
    );
    if (!keepOpen && mounted) Navigator.of(context).pop(true);
  }

  Future<void> _confirmDeleteRecord(RaceRecord r,
      {required bool keepOpen}) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => GlassAlertDialog(
        title: const Text('删除参赛记录'),
        content: Text('确定删除「第 ${r.no} 场 · ${r.name}」吗？删除后无法恢复。'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('取消'),
          ),
          TextButton(
            style: TextButton.styleFrom(foregroundColor: kRaceRed.ink(ctx)),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('删除'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    recordCtrl.deleteRecord(r.id);
    Get.snackbar(
      '已删除',
      '「${r.name}」已从参赛记录中删除',
      duration: const Duration(seconds: 1),
      snackPosition: SnackPosition.BOTTOM,
    );
    if (!keepOpen && mounted) Navigator.of(context).pop(true);
  }

  // ------------------------------------------------------------ 页面

  @override
  Widget build(BuildContext context) {
    return Obx(() {
      // 同时读取两个数据源与扩展信息，任一被编辑 / 删除都会重建
      final m = _findMarathonById(_sourceMarathonId) ??
          _findMarathonById(_cachedMarathonId);
      var r =
          _findRecordById(_sourceRecordId) ?? _findRecordById(_cachedRecordId);
      var marathon = m;
      if (marathon == null && r != null) {
        marathon = _matchMarathonFor(r);
        if (marathon != null) _cachedMarathonId = marathon.id;
      }
      if (r == null && marathon != null) {
        r = _matchRecordFor(marathon);
        if (r != null) _cachedRecordId = r.id;
      }

      if (marathon == null && r == null) {
        return Scaffold(
          appBar: GlassBar(
            title: const Text('赛事详情', style: TextStyle(fontSize: 18)),
            centerTitle: true,
            leading: const GlassBackButton(),
          ),
          body: Center(
            child: Text(
              '比赛不存在或已被删除',
              style: TextStyle(fontSize: 13, color: raceSub(context)),
            ),
          ),
        );
      }

      final extra =
          marathon == null ? null : extraCtrl.effectiveExtra(marathon);
      final status = marathon == null ? '' : extraCtrl.statusOf(marathon);
      // 显式读取执裁记录数量，新增后按钮即时隐藏
      final refereeCount = refereeCtrl.records.length;

      final ex = extra;
      final startText = _firstNonEmpty([r?.start, marathon?.start]);
      final finishText = _firstNonEmpty([r?.finish, marathon?.finish]);
      final showRoute = startText != null && finishText != null;
      final name = _firstNonEmpty([r?.name, marathon?.name]) ?? '比赛';

      return Scaffold(
        body: Stack(
          fit: StackFit.expand,
          children: [
            Positioned(
              top: 0,
              left: 0,
              right: 0,
              height: showRoute ? _kBandHeight : _kNoRouteBandHeight,
              child: IgnorePointer(child: _bandBackground(context)),
            ),
            ListView(
              padding: const EdgeInsets.only(bottom: 32),
              children: [
                _bandHeader(
                  context,
                  name: name,
                  startText: startText,
                  finishText: finishText,
                ),
                _ticket(context, marathon, r, ex, status),
                _actions(context, marathon, r, refereeCount),
                const MyQuoteFooter(),
              ],
            ),
          ],
        ),
      );
    });
  }

  // ------------------------------------------------------------ 顶部色带

  Widget _bandBackground(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: raceBandColors(context),
        ),
      ),
      child: Align(
        alignment: const Alignment(0.95, -0.1),
        child: Transform.rotate(
          angle: -0.22,
          child: Icon(
            Icons.sports_score_rounded,
            size: 168,
            color: Colors.white.withValues(alpha: 0.08),
          ),
        ),
      ),
    );
  }

  Widget _bandHeader(
    BuildContext context, {
    required String name,
    required String? startText,
    required String? finishText,
  }) {
    final topInset = MediaQuery.paddingOf(context).top;
    final showRoute = startText != null && finishText != null;
    return Padding(
      padding: EdgeInsets.fromLTRB(6, topInset + 4, 16, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              IconButton(
                tooltip: '返回',
                onPressed: () => Navigator.of(context).maybePop(),
                style: IconButton.styleFrom(
                  minimumSize: const Size(44, 44),
                  foregroundColor: Colors.white,
                ),
                icon: const Icon(Icons.arrow_back_ios_new_rounded, size: 20),
              ),
              const Text(
                '比赛凭证',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                  color: Colors.white,
                  letterSpacing: 0.3,
                ),
              ),
            ],
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 2, 2, 0),
            child: Text(
              name,
              style: const TextStyle(
                fontSize: 22,
                fontWeight: FontWeight.w800,
                height: 1.25,
                color: Colors.white,
              ),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
          ),
          if (showRoute)
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 14, 2, 0),
              child: _bandRoute(context, startText, finishText),
            ),
          const SizedBox(height: 18),
        ],
      ),
    );
  }

  Widget _bandRoute(BuildContext context, String start, String finish) {
    const white = Colors.white;
    Widget end(String label, String value, {required bool alignEnd}) {
      return Column(
        crossAxisAlignment:
            alignEnd ? CrossAxisAlignment.end : CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: const TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w500,
              color: white,
              height: 1.2,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            value,
            textAlign: alignEnd ? TextAlign.right : TextAlign.left,
            style: const TextStyle(
              fontSize: 17,
              fontWeight: FontWeight.w800,
              height: 1.2,
              color: white,
            ),
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
          ),
        ],
      );
    }

    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Expanded(child: end('起点', start, alignEnd: false)),
        const SizedBox(width: 8),
        SizedBox(
          width: 76,
          height: 32,
          child: Stack(
            alignment: Alignment.center,
            children: [
              Positioned.fill(
                child: CustomPaint(
                  painter: _DashedLinePainter(
                    color: Colors.white.withValues(alpha: 0.65),
                    dash: 3,
                    gap: 3,
                    strokeWidth: 1.2,
                  ),
                ),
              ),
              Container(
                width: 32,
                height: 32,
                decoration: const BoxDecoration(
                  color: Colors.white,
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  Icons.sports_score_rounded,
                  size: 17,
                  color: kRaceAccent.light,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(width: 8),
        Expanded(child: end('终点', finish, alignEnd: true)),
      ],
    );
  }

  // ------------------------------------------------------------ 票面

  Widget _ticket(
    BuildContext context,
    Marathon? m,
    RaceRecord? r,
    RaceExtra? ex,
    String status,
  ) {
    final pills = _pills(context, m, r, ex, status);
    final summary = _summary(context, m, r);
    final fields = _fields(context, m, r, ex, status);
    final note = r?.note.trim() ?? '';
    final result = _resultBlock(context, r);
    final hasMiddle = result != null || fields.isNotEmpty || note.isNotEmpty;
    final bib = _firstNonEmpty([r?.bib, m?.bibNumber]);
    final date = _dateOf(m, r);
    final seed = bib ??
        (r != null
            ? '${r.id}-${r.no}-${r.date}'
            : '${m?.id}-${m?.name}-${m?.time?.millisecondsSinceEpoch ?? 0}');
    final code = _barcodeCode(r, m, bib, date);

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: PhysicalShape(
        clipper: const _TicketClipper(
          notchCenterFromBottom: _kTickerBottomHeight - _kPerforationHeight / 2,
        ),
        color: raceTicketSurface(context),
        elevation: raceDark(context) ? 2 : 4,
        shadowColor: Colors.black.withValues(alpha: 0.25),
        clipBehavior: Clip.antiAlias,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 18, 20, 0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (pills.isNotEmpty) ...[
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: pills,
                    ),
                    const SizedBox(height: 14),
                  ],
                  if (summary != null) summary,
                  if (hasMiddle) ...[
                    _dashedDivider(context, height: 26),
                    if (result != null) ...[
                      result,
                      const SizedBox(height: 18),
                    ],
                    if (fields.isNotEmpty) _fieldGrid(context, fields),
                    if (note.isNotEmpty) ...[
                      if (fields.isNotEmpty) const SizedBox(height: 16),
                      _noteBlock(context, note),
                    ],
                    const SizedBox(height: 4),
                  ] else
                    const SizedBox(height: 18),
                ],
              ),
            ),
            SizedBox(
              height: _kTickerBottomHeight,
              child: Column(
                children: [
                  SizedBox(
                    width: double.infinity,
                    height: _kPerforationHeight,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 20),
                      child: CustomPaint(
                        size: Size.infinite,
                        painter: _DashedLinePainter(
                          color: raceSub(context).withValues(alpha: 0.38),
                        ),
                      ),
                    ),
                  ),
                  Expanded(
                    child: Center(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          ExcludeSemantics(
                            child: SizedBox(
                              width: 236,
                              height: 40,
                              child: CustomPaint(
                                painter: _BarcodePainter(
                                  seed: seed,
                                  color: raceInk(context),
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(height: 7),
                          Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 20),
                            child: FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Text(
                                code,
                                style: TextStyle(
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w600,
                                  letterSpacing: 1.0,
                                  color: raceSub(context),
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _dashedDivider(BuildContext context, {double height = 26}) {
    return SizedBox(
      width: double.infinity,
      height: height,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 2),
        child: CustomPaint(
          size: Size.infinite,
          painter: _DashedLinePainter(
            color: raceSub(context).withValues(alpha: 0.38),
          ),
        ),
      ),
    );
  }

  // ------------------------------------------------------------ 标签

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

  List<Widget> _pills(
    BuildContext context,
    Marathon? m,
    RaceRecord? r,
    RaceExtra? ex,
    String status,
  ) {
    final pills = <Widget>[];
    if (m != null) {
      final statusAccent = raceStatusAccent(status);
      pills.add(RacePill(text: status, accent: statusAccent));
      if (status == '待抽签') {
        final hint = raceLotteryHint(ex ?? extraCtrl.effectiveExtra(m));
        if (hint.isNotEmpty) {
          pills.add(RacePill(
            text: hint,
            accent: statusAccent,
            icon: Icons.hourglass_top_rounded,
          ));
        }
      }
      final exDeadline = ex ?? extraCtrl.effectiveExtra(m);
      final signupHint = raceSignupDeadlineHint(exDeadline);
      if (signupHint.isNotEmpty) {
        pills.add(RacePill(
          text: signupHint,
          accent: raceSignupClosed(exDeadline) ? kRaceGrey : kRaceYellow,
          icon: Icons.event_available_rounded,
        ));
      }
    }
    if (r != null) {
      pills.add(RacePill(text: '第 ${r.no} 场', accent: kRaceAccent));
    }
    String project = r?.event.trim() ?? '';
    if (project.isEmpty && m != null && ex != null) {
      project = RaceRecordController.projectForMarathon(m, ex);
    }
    if (project.isNotEmpty) {
      pills.add(RacePill(text: project, accent: kRaceGreen));
    }
    final types = r?.raceTypes ?? const <String>[];
    for (var i = 0; i < types.length; i++) {
      pills.add(RacePill(text: types[i], accent: _typeAccent(i)));
    }
    return pills;
  }

  // ------------------------------------------------------------ 日期 / 起跑 / 成绩

  DateTime? _dateOf(Marathon? m, RaceRecord? r) {
    if (m?.time != null) return m!.time;
    final raw = r?.date.trim() ?? '';
    if (raw.isEmpty) return null;
    return DateTime.tryParse(raw);
  }

  String? _startTimeOf(Marathon? m, RaceRecord? r) {
    final rt = r?.startTime.trim() ?? '';
    if (rt.isNotEmpty) return rt;
    final t = m?.time;
    if (t != null && (t.hour != 0 || t.minute != 0)) {
      return '${Tools.pad2(t.hour)}:${Tools.pad2(t.minute)}';
    }
    return null;
  }

  String _dateValue(DateTime d) =>
      '${d.year}.${Tools.pad2(d.month)}.${Tools.pad2(d.day)}';

  String _fullDateText(Marathon? m, RaceRecord? r) {
    final t = m?.time;
    if (t != null) {
      return '${t.year}年${t.month}月${t.day}日 ${raceWeekday(t)}';
    }
    final raw = r?.date.trim() ?? '';
    if (raw.isEmpty) return '';
    final d = DateTime.tryParse(raw);
    if (d == null) return raw;
    return '${d.year}年${d.month}月${d.day}日 ${raceWeekday(d)}';
  }

  String _weekdayText(Marathon? m, RaceRecord? r) {
    final t = m?.time;
    if (t != null) return raceWeekday(t);
    final raw = r?.date.trim() ?? '';
    final d = DateTime.tryParse(raw);
    return d == null ? '' : raceWeekday(d);
  }

  Widget? _summary(BuildContext context, Marathon? m, RaceRecord? r) {
    final startTime = _startTimeOf(m, r);
    final date = _dateOf(m, r);
    final fullDate = _fullDateText(m, r);
    final finish = r?.finishTime.trim() ?? '';

    Widget? left;
    if (startTime == null && fullDate.isEmpty) {
      left = null;
    } else if (startTime != null) {
      left = _summaryBlock(
        context,
        label: '起跑时间',
        value: startTime,
        sub: fullDate,
        alignEnd: false,
      );
    } else {
      left = _summaryBlock(
        context,
        label: '比赛日期',
        value: date != null ? _dateValue(date) : fullDate,
        sub: _weekdayText(m, r),
        alignEnd: false,
      );
    }

    Widget? right;
    if (finish.isNotEmpty) {
      right = _summaryBlock(
        context,
        label: '完赛成绩',
        value: finish,
        sub: '',
        alignEnd: true,
      );
    } else if (m?.time != null) {
      final cd = raceCountdown(m!.time);
      right = _summaryBlock(
        context,
        label: cd.expired ? '比赛已结束' : '距离比赛',
        value: '${cd.value} ${cd.unit}'.trim(),
        sub: '',
        alignEnd: true,
      );
    }

    if (left == null && right == null) return null;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(child: left ?? const SizedBox.shrink()),
        if (left != null && right != null) const SizedBox(width: 16),
        if (right != null) Expanded(child: right),
      ],
    );
  }

  Widget _summaryBlock(
    BuildContext context, {
    required String label,
    required String value,
    required String sub,
    required bool alignEnd,
  }) {
    return Column(
      crossAxisAlignment:
          alignEnd ? CrossAxisAlignment.end : CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w500,
            color: raceSub(context),
            height: 1.3,
          ),
        ),
        const SizedBox(height: 5),
        Align(
          alignment: alignEnd ? Alignment.centerRight : Alignment.centerLeft,
          child: FittedBox(
            fit: BoxFit.scaleDown,
            alignment: alignEnd ? Alignment.centerRight : Alignment.centerLeft,
            child: Text(
              value,
              style: TextStyle(
                fontSize: 26,
                fontWeight: FontWeight.w800,
                height: 1.05,
                letterSpacing: -0.3,
                color: raceInk(context),
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ),
        ),
        if (sub.isNotEmpty) ...[
          const SizedBox(height: 5),
          Text(
            sub,
            textAlign: alignEnd ? TextAlign.right : TextAlign.left,
            style: TextStyle(
              fontSize: 12,
              color: raceSub(context),
              height: 1.3,
            ),
          ),
        ],
      ],
    );
  }

  // ------------------------------------------------------------ 完赛比例（排名 + 人数整合）

  String _percentText(double ratio) {
    final p = ratio * 100;
    if (p >= 10) return '${p.round()}%';
    if (p >= 1) {
      final s = p.toStringAsFixed(1);
      return '${s.endsWith('.0') ? p.round() : s}%';
    }
    if (p > 0) return '<1%';
    return '0%';
  }

  Widget? _resultBlock(BuildContext context, RaceRecord? r) {
    if (r == null) return null;
    final rank = r.rank;
    final denom = r.ratioDenominator;
    if (rank == null || denom == null || denom <= 0) return null;
    final ratio = (rank / denom).clamp(0.0, 1.0);
    final percent = _percentText(ratio);
    final formula = '排名 $rank ÷ ${r.ratioBasisLabel} $denom';
    return Semantics(
      label: '完赛比例 $percent，$formula',
      child: ExcludeSemantics(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(
                  '完赛比例',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: raceSub(context),
                  ),
                ),
                const Spacer(),
                Text(
                  percent,
                  style: TextStyle(
                    fontSize: 26,
                    fontWeight: FontWeight.w800,
                    height: 1.0,
                    letterSpacing: -0.3,
                    color: kRaceAccent.ink(context),
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            ClipRRect(
              borderRadius: BorderRadius.circular(5),
              child: Container(
                height: 9,
                color: appInset(context),
                alignment: Alignment.centerLeft,
                child: FractionallySizedBox(
                  widthFactor: ratio < 0.03 ? 0.03 : ratio,
                  child: Container(
                    decoration: BoxDecoration(
                      color: kRaceAccent.fill(context),
                      borderRadius: BorderRadius.circular(5),
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 8),
            Text(
              formula,
              style: TextStyle(
                fontSize: 12,
                color: raceSub(context),
                height: 1.3,
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ------------------------------------------------------------ 字段网格

  List<_TicketField> _fields(
    BuildContext context,
    Marathon? m,
    RaceRecord? r,
    RaceExtra? ex,
    String status,
  ) {
    final fields = <_TicketField>[];
    void add(String label, String? value, {int maxLines = 2}) {
      final v = value?.trim() ?? '';
      if (v.isEmpty) return;
      fields.add(_TicketField(label, v, maxLines: maxLines));
    }

    final bib = _firstNonEmpty([r?.bib, m?.bibNumber]);
    add('参赛号', bib);

    if (r != null) {
      final p = r.province.trim();
      final c = r.city.trim();
      final loc = p.isEmpty ? c : (c.isEmpty || p == c ? p : '$p $c');
      add('比赛地点', loc);
    }

    final startText = _firstNonEmpty([r?.start, m?.start]);
    final finishText = _firstNonEmpty([r?.finish, m?.finish]);
    // 起终点同时存在时已在顶部色带以航线展示；只剩一个时放进字段里
    if (!(startText != null && finishText != null)) {
      add('起点', startText);
      add('终点', finishText);
    }

    add('全马个数', r?.fullCount?.toString());
    add('跑鞋', r?.shoes);
    add('酒店', _firstNonEmpty([r?.hotel, m?.hotel]));
    add('领物点', _firstNonEmpty([r?.packet, m?.packet]));

    if (m != null && ex != null) {
      final signup = raceSignupDeadlineText(ex);
      if (signup.isNotEmpty) {
        final hint = raceSignupDeadlineHint(ex);
        add('报名截止', hint.isEmpty ? signup : '$signup · $hint');
      }
      final lottery = raceLotteryDateTimeText(ex);
      if (lottery.isNotEmpty) {
        final hint = status == '待抽签' ? raceLotteryHint(ex) : '';
        add('抽签时间', hint.isEmpty ? lottery : '$lottery · $hint');
      }
    }

    if (r != null) {
      final ratioShown = r.rank != null &&
          r.ratioDenominator != null &&
          r.ratioDenominator! > 0;
      if (ratioShown) {
        // 排名与作为分母的人数已经合并到「完赛比例」里，其余人数照常展示
        final basis = r.ratioBasisLabel;
        if (r.finishers != null && basis != '完赛人数') {
          add('完赛人数', '${r.finishers}');
        }
        if (r.eventTotal != null && basis != '项目人数') {
          add('项目人数', '${r.eventTotal}');
        }
        if (r.total != null && basis != '总人数') {
          add('比赛总人数', '${r.total}');
        }
      } else {
        add('排名', r.rank?.toString());
        add('完赛人数', r.finishers?.toString());
        add('项目人数', r.eventTotal?.toString());
        add('比赛总人数', r.total?.toString());
      }
    }
    return fields;
  }

  Widget _fieldGrid(BuildContext context, List<_TicketField> fields) {
    final rows = <Widget>[];
    for (var i = 0; i < fields.length; i += 2) {
      final left = fields[i];
      final right = i + 1 < fields.length ? fields[i + 1] : null;
      if (rows.isNotEmpty) rows.add(const SizedBox(height: 16));
      rows.add(Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(child: _field(context, left)),
          const SizedBox(width: 16),
          Expanded(
            child: right == null
                ? const SizedBox.shrink()
                : _field(context, right),
          ),
        ],
      ));
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: rows,
    );
  }

  Widget _field(BuildContext context, _TicketField field) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          field.label,
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w500,
            color: raceSub(context),
            height: 1.3,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          field.value,
          style: TextStyle(
            fontSize: 14.5,
            fontWeight: FontWeight.w700,
            color: raceInk(context),
            height: 1.3,
          ),
          maxLines: field.maxLines,
          overflow: TextOverflow.ellipsis,
        ),
      ],
    );
  }

  Widget _noteBlock(BuildContext context, String note) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          '备注',
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w500,
            color: raceSub(context),
            height: 1.3,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          note,
          style: TextStyle(
            fontSize: 14.5,
            fontWeight: FontWeight.w600,
            color: raceInk(context),
            height: 1.45,
          ),
        ),
      ],
    );
  }

  // ------------------------------------------------------------ 底部操作

  Widget _actions(
      BuildContext context, Marathon? m, RaceRecord? r, int refereeCount) {
    final fromMarathon = m != null && (_openedFromMarathon || r == null);
    final primaryLabel = fromMarathon ? '编辑赛事' : '编辑参赛记录';
    final deleteLabel = fromMarathon ? '删除赛事' : '删除记录';
    final secondaryLabel = fromMarathon
        ? (r != null ? '编辑参赛记录' : null)
        : (m != null ? '编辑赛事' : null);

    return Padding(
      padding: const EdgeInsets.fromLTRB(18, 18, 18, 0),
      child: Column(
        children: [
          SizedBox(
            width: double.infinity,
            height: 52,
            child: ElevatedButton(
              onPressed: () {
                if (fromMarathon) {
                  _openEditMarathon(m);
                } else if (r != null) {
                  _openEditRecord(r);
                }
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: kRaceAccent.fill(context),
                foregroundColor: kRaceAccent.on(context),
                elevation: 0,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(26),
                ),
              ),
              child: Text(
                primaryLabel,
                style: const TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ),
          const SizedBox(height: 4),
          Wrap(
            alignment: WrapAlignment.center,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 6,
            children: [
              if (secondaryLabel != null)
                TextButton(
                  style: TextButton.styleFrom(
                    minimumSize: const Size(44, 44),
                    foregroundColor: kRaceAccent.ink(context),
                  ),
                  onPressed: () {
                    if (fromMarathon) {
                      _openEditRecord(r!);
                    } else if (m != null) {
                      _openEditMarathon(m);
                    }
                  },
                  child: Text(
                    secondaryLabel,
                    style: const TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w600,
                      decoration: TextDecoration.underline,
                    ),
                  ),
                ),
              if (m != null && r == null)
                TextButton(
                  style: TextButton.styleFrom(
                    minimumSize: const Size(44, 44),
                    foregroundColor: kRaceAccent.ink(context),
                  ),
                  onPressed: () => _addToRaceRecords(m),
                  child: const Text(
                    '添加到参赛记录',
                    style: TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w600,
                      decoration: TextDecoration.underline,
                    ),
                  ),
                ),
              if (m != null && !_hasRefereeRecord(m, refereeCount))
                TextButton(
                  style: TextButton.styleFrom(
                    minimumSize: const Size(44, 44),
                    foregroundColor: kAccentPurple.ink(context),
                  ),
                  onPressed: () => _addToRefereeRecords(m),
                  child: const Text(
                    '添加到执裁记录',
                    style: TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w600,
                      decoration: TextDecoration.underline,
                    ),
                  ),
                ),
              TextButton(
                style: TextButton.styleFrom(
                  minimumSize: const Size(44, 44),
                  foregroundColor: kRaceRed.ink(context),
                ),
                onPressed: () {
                  if (fromMarathon) {
                    _confirmDeleteMarathon(m, keepOpen: r != null);
                  } else if (r != null) {
                    _confirmDeleteRecord(r, keepOpen: m != null);
                  }
                },
                child: Text(
                  deleteLabel,
                  style: const TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w600,
                    decoration: TextDecoration.underline,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  // ------------------------------------------------------------ 工具

  String? _firstNonEmpty(List<String?> values) {
    for (final v in values) {
      final s = v?.trim() ?? '';
      if (s.isNotEmpty) return s;
    }
    return null;
  }

  String _barcodeCode(RaceRecord? r, Marathon? m, String? bib, DateTime? date) {
    final parts = <String>[];
    if (bib != null) parts.add(bib);
    if (r != null) parts.add('NO.${r.no}');
    if (date != null) {
      parts.add(_dateValue(date));
    } else if (r != null && r.date.trim().isNotEmpty) {
      parts.add(r.date.trim());
    }
    if (parts.isEmpty) parts.add('RACE ${m?.id ?? ''}'.trim());
    return parts.join(' · ');
  }
}

/// 票面字段（标签 + 内容）。
class _TicketField {
  const _TicketField(this.label, this.value, {this.maxLines = 2});

  final String label;
  final String value;
  final int maxLines;
}

/// 机票式票面轮廓：圆角矩形，左右两侧在条码上方各切出一个半圆缺口。
class _TicketClipper extends CustomClipper<Path> {
  const _TicketClipper({required this.notchCenterFromBottom});

  final double notchCenterFromBottom;

  static const double _notchRadius = 11;
  static const double _radius = 24;

  @override
  Path getClip(Size size) {
    final body = Path()
      ..addRRect(RRect.fromRectAndRadius(
        Offset.zero & size,
        const Radius.circular(_radius),
      ));
    final y = size.height - notchCenterFromBottom;
    if (y <= 0 || y >= size.height) return body;
    final holes = Path()
      ..addOval(Rect.fromCircle(center: Offset(0, y), radius: _notchRadius))
      ..addOval(
          Rect.fromCircle(center: Offset(size.width, y), radius: _notchRadius));
    return Path.combine(PathOperation.difference, body, holes);
  }

  @override
  bool shouldReclip(covariant _TicketClipper oldClipper) =>
      oldClipper.notchCenterFromBottom != notchCenterFromBottom;
}

/// 横向虚线（撕票线 / 航线）。
class _DashedLinePainter extends CustomPainter {
  const _DashedLinePainter({
    required this.color,
    this.dash = 5,
    this.gap = 4,
    this.strokeWidth = 1.2,
  });

  final Color color;
  final double dash;
  final double gap;
  final double strokeWidth;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.round;
    final y = size.height / 2;
    final step = dash + gap;
    for (double x = 0; x < size.width; x += step) {
      final end = math.min(x + dash, size.width);
      canvas.drawLine(Offset(x, y), Offset(end, y), paint);
    }
  }

  @override
  bool shouldRepaint(covariant _DashedLinePainter oldDelegate) =>
      oldDelegate.color != color ||
      oldDelegate.dash != dash ||
      oldDelegate.gap != gap ||
      oldDelegate.strokeWidth != strokeWidth;
}

/// 票面条码：由参赛号 / 赛事标识确定的伪随机竖条（纯装饰）。
class _BarcodePainter extends CustomPainter {
  const _BarcodePainter({required this.seed, required this.color});

  final String seed;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.width <= 0 || size.height <= 0) return;
    final paint = Paint()..color = color;
    var h = 0x811c9dc5;
    for (final code in seed.codeUnits) {
      h = ((h ^ code) * 0x01000193) & 0x7fffffff;
    }
    var x = 0.0;
    var i = 0;
    while (x < size.width && i < 400) {
      h = (h * 1103515245 + 12345) & 0x7fffffff;
      final barW = 1.0 + ((h >> 8) % 4) * 0.85;
      h = (h * 1103515245 + 12345) & 0x7fffffff;
      final gapW = 1.0 + ((h >> 8) % 4) * 0.85;
      final w = math.min(barW, size.width - x);
      canvas.drawRect(Rect.fromLTWH(x, 0, w, size.height), paint);
      x += barW + gapW;
      i++;
    }
  }

  @override
  bool shouldRepaint(covariant _BarcodePainter oldDelegate) =>
      oldDelegate.seed != seed || oldDelegate.color != color;
}
