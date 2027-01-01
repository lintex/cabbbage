import 'package:cabbbage/components/my_markdown_text.dart';
import 'package:cabbbage/controllers/drink_controller.dart';
import 'package:cabbbage/controllers/health_controller.dart';
import 'package:cabbbage/controllers/kit_controller.dart';
import 'package:cabbbage/controllers/race_extra_controller.dart';
import 'package:cabbbage/controllers/race_record_controller.dart';
import 'package:cabbbage/controllers/sex_life_controller.dart';
import 'package:cabbbage/controllers/timetable_controller.dart';
import 'package:cabbbage/models/database.dart';
import 'package:cabbbage/models/drink_models.dart';
import 'package:cabbbage/models/health_models.dart';
import 'package:cabbbage/models/kit_data.dart';
import 'package:cabbbage/models/marathon.dart';
import 'package:cabbbage/models/note.dart';
import 'package:cabbbage/models/race_extra.dart';
import 'package:cabbbage/models/race_record.dart';
import 'package:cabbbage/models/sex_life_models.dart';
import 'package:cabbbage/models/timetable_models.dart';
import 'package:cabbbage/theme/app_colors.dart';
import 'package:cabbbage/tools/tools.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:isar/isar.dart';

/// 仪表盘全局搜索的数据分类。
enum AppSearchKind {
  note,
  diary,
  todo,
  raceRecord,
  marathon,
  weight,
  exercise,
  diet,
  sexRecord,
  periodRecord,
  drinkRecord,
  checklistItem,
  timetableCell,
}

extension AppSearchKindX on AppSearchKind {
  String get label {
    switch (this) {
      case AppSearchKind.note:
        return '笔记';
      case AppSearchKind.diary:
        return '日记';
      case AppSearchKind.todo:
        return '待办';
      case AppSearchKind.raceRecord:
        return '比赛记录';
      case AppSearchKind.marathon:
        return '比赛助手';
      case AppSearchKind.weight:
        return '体重';
      case AppSearchKind.exercise:
        return '锻炼';
      case AppSearchKind.diet:
        return '饮食';
      case AppSearchKind.sexRecord:
        return '性生活';
      case AppSearchKind.periodRecord:
        return '月经';
      case AppSearchKind.drinkRecord:
        return '喝酒';
      case AppSearchKind.checklistItem:
        return '参赛清单';
      case AppSearchKind.timetableCell:
        return '课程表';
    }
  }

  IconData get icon {
    switch (this) {
      case AppSearchKind.note:
        return Icons.notes_rounded;
      case AppSearchKind.diary:
        return Icons.description_outlined;
      case AppSearchKind.todo:
        return Icons.check_box_outlined;
      case AppSearchKind.raceRecord:
        return Icons.emoji_events_outlined;
      case AppSearchKind.marathon:
        return Icons.flag_outlined;
      case AppSearchKind.weight:
        return Icons.monitor_weight_outlined;
      case AppSearchKind.exercise:
        return Icons.directions_run_rounded;
      case AppSearchKind.diet:
        return Icons.restaurant_outlined;
      case AppSearchKind.sexRecord:
        return Icons.favorite_outline_rounded;
      case AppSearchKind.periodRecord:
        return Icons.water_drop_outlined;
      case AppSearchKind.drinkRecord:
        return Icons.local_bar_outlined;
      case AppSearchKind.checklistItem:
        return Icons.checklist_rounded;
      case AppSearchKind.timetableCell:
        return Icons.calendar_month_outlined;
    }
  }

  AppAccent get accent {
    switch (this) {
      case AppSearchKind.note:
        return kAccentPurple;
      case AppSearchKind.diary:
        return kAccentAmber;
      case AppSearchKind.todo:
        return kAccentBlue;
      case AppSearchKind.raceRecord:
      case AppSearchKind.marathon:
        return kAccentOrange;
      case AppSearchKind.weight:
      case AppSearchKind.exercise:
      case AppSearchKind.diet:
      case AppSearchKind.checklistItem:
      case AppSearchKind.timetableCell:
        return kAccentGreen;
      case AppSearchKind.sexRecord:
        return kAccentPink;
      case AppSearchKind.periodRecord:
        return kAccentRed;
      case AppSearchKind.drinkRecord:
        return kAccentAmber;
    }
  }
}

/// 一条搜索结果：标题 / 摘要 / 附加信息 + 点击后要跳转的路由与参数。
class AppSearchResult {
  const AppSearchResult({
    required this.kind,
    required this.title,
    required this.snippet,
    required this.route,
    this.arguments,
    this.meta = '',
    this.rank = 0,
    this.sortTime,
  });

  final AppSearchKind kind;
  final String title;
  final String snippet;
  final String meta;

  /// 匹配权重：0 标题命中，1 内容命中，数字越小排越前。
  final int rank;
  final DateTime? sortTime;

  /// 点击后跳转的 GetX 路由与参数。
  final String route;
  final Object? arguments;
}

// ---------------------------------------------------------------------------
// 纯文本搜索工具（可单测）
// ---------------------------------------------------------------------------

/// 把搜索词按空白拆成多个关键词（去重、小写）；多个关键词之间是「并且」关系。
List<String> searchTokens(String query) {
  final seen = <String>{};
  final out = <String>[];
  for (final t in query.trim().toLowerCase().split(RegExp(r'\s+'))) {
    if (t.isNotEmpty && seen.add(t)) out.add(t);
  }
  return out;
}

/// 文本是否包含全部关键词（忽略大小写）。
bool containsAllSearchTokens(String haystack, List<String> tokens) {
  if (tokens.isEmpty) return false;
  final h = haystack.toLowerCase();
  for (final t in tokens) {
    if (!h.contains(t)) return false;
  }
  return true;
}

bool _containsAnyToken(String text, List<String> tokens) {
  final low = text.toLowerCase();
  for (final t in tokens) {
    if (low.contains(t)) return true;
  }
  return false;
}

bool _isHighSurrogate(int codeUnit) =>
    codeUnit >= 0xD800 && codeUnit <= 0xDBFF;

String _clipRunes(String text, int maxRunes) {
  final runes = text.runes.toList();
  if (runes.length <= maxRunes) return text;
  return '${String.fromCharCodes(runes.take(maxRunes)).trimRight()}…';
}

String _trimNum(num value) {
  if (value is int) return '$value';
  final d = value.toDouble();
  if (d == d.roundToDouble()) return d.toStringAsFixed(0);
  return d
      .toStringAsFixed(2)
      .replaceFirst(RegExp(r'0+$'), '')
      .replaceFirst(RegExp(r'\.$'), '');
}

/// 从纯文本中截取搜索关键词附近的上下文片段（前后各约 [radius] 个字符）。
String searchSnippet(String plainText, String query, {int radius = 22}) {
  final tokens = searchTokens(query);
  final text = plainText.replaceAll(RegExp(r'\s+'), ' ').trim();
  if (text.isEmpty) return '';
  if (tokens.isEmpty) return _clipRunes(text, 80);
  final lower = text.toLowerCase();
  var idx = -1;
  var hitLen = 0;
  for (final t in tokens) {
    final i = lower.indexOf(t);
    if (i >= 0 && (idx < 0 || i < idx)) {
      idx = i;
      hitLen = t.length;
    }
  }
  if (idx < 0) return _clipRunes(text, 80);
  var start = idx - radius;
  if (start < 0) start = 0;
  var end = idx + hitLen + radius;
  if (end > text.length) end = text.length;
  // 不把 emoji 等代理对从中间切开
  if (start > 0 && _isHighSurrogate(text.codeUnitAt(start - 1))) start -= 1;
  if (end < text.length && _isHighSurrogate(text.codeUnitAt(end - 1))) end += 1;
  final prefix = start > 0 ? '…' : '';
  final suffix = end < text.length ? '…' : '';
  return '$prefix${text.substring(start, end).trim()}$suffix';
}

class SearchHighlightSegment {
  const SearchHighlightSegment(this.text, {this.highlighted = false});

  final String text;
  final bool highlighted;
}

/// 按关键词把文本切分为高亮 / 非高亮片段，供结果列表做关键词高亮。
List<SearchHighlightSegment> splitSearchHighlights(
    String text, String query) {
  final tokens = searchTokens(query);
  if (text.isEmpty || tokens.isEmpty) {
    return [SearchHighlightSegment(text)];
  }
  final pattern = RegExp(
    tokens.map(RegExp.escape).join('|'),
    caseSensitive: false,
  );
  final out = <SearchHighlightSegment>[];
  var start = 0;
  for (final m in pattern.allMatches(text)) {
    if (m.start > start) {
      out.add(SearchHighlightSegment(text.substring(start, m.start)));
    }
    if (m.end > m.start) {
      out.add(SearchHighlightSegment(
        text.substring(m.start, m.end),
        highlighted: true,
      ));
    }
    start = m.end;
  }
  if (start < text.length) {
    out.add(SearchHighlightSegment(text.substring(start)));
  }
  if (out.isEmpty) out.add(SearchHighlightSegment(text));
  return out;
}

DateTime? _parseDate(String? date) {
  final s = (date ?? '').trim();
  if (s.isEmpty) return null;
  return DateTime.tryParse(s.length >= 10 ? s.substring(0, 10) : s);
}

String _dateTimeMeta(DateTime? t) {
  if (t == null) return '';
  return '${Tools.fmtYMD(t)} ${Tools.fmtTime(t)}';
}

/// 笔记列表 / 全局搜索里的一条笔记标题：取第一行去掉 Markdown 标记后的文字。
String noteSearchTitle(String raw) {
  for (final line in raw.replaceAll('\r\n', '\n').split('\n')) {
    final t = notePreviewText(line);
    if (t.isNotEmpty) return _clipRunes(t, 30);
  }
  return '无文字笔记';
}

/// 过滤笔记：用于笔记页搜索框（[onlyNoteTypes] = true 时只保留笔记 cabId >= 250）。
List<Note> filterNotesForSearch(
  List<Note> notes,
  String query, {
  bool onlyNoteTypes = false,
}) {
  final tokens = searchTokens(query);
  if (tokens.isEmpty) return const [];
  final matched = <Note>[];
  for (final n in notes) {
    if (n.cabId == 8) continue; // 旧版图片笔记的 text 是本地路径，不参与文字搜索
    if (onlyNoteTypes && n.cabId < 250) continue;
    if (n.text.trim().isEmpty) continue;
    final date = n.createdTime == null ? '' : Tools.fmtYMD(n.createdTime!);
    if (containsAllSearchTokens('${n.text} $date', tokens)) matched.add(n);
  }
  matched.sort((a, b) {
    final ap = a.cabId == 255 ? 0 : 1;
    final bp = b.cabId == 255 ? 0 : 1;
    if (ap != bp) return ap - bp;
    final at = a.createdTime?.millisecondsSinceEpoch ?? 0;
    final bt = b.createdTime?.millisecondsSinceEpoch ?? 0;
    return bt.compareTo(at);
  });
  return matched;
}

// ---------------------------------------------------------------------------
// 各数据源的搜索结果构建（纯函数，可单测）
// ---------------------------------------------------------------------------

List<AppSearchResult> buildNoteSearchResults(List<Note> notes, String query) {
  final tokens = searchTokens(query);
  if (tokens.isEmpty) return const [];
  final results = <AppSearchResult>[];
  for (final n in notes) {
    if (n.cabId == 8) continue;
    final raw = n.text.trim();
    if (raw.isEmpty) continue;
    final created = n.createdTime;
    final dateStr = created == null ? '' : Tools.fmtYMD(created);
    if (!containsAllSearchTokens('$raw $dateStr', tokens)) continue;

    final plain = notePreviewText(raw);
    final title = noteSearchTitle(raw);
    final isTodo = n.cabId == 0 || n.cabId == 1;
    final kind = isTodo
        ? AppSearchKind.todo
        : (n.cabId == 10 ? AppSearchKind.diary : AppSearchKind.note);
    final snippet = searchSnippet(plain, query);
    final String route;
    final Object? args;
    if (isTodo) {
      route = '/todo';
      args = n;
    } else if (kind == AppSearchKind.diary) {
      route = '/timeline';
      args = dateStr;
    } else {
      route = '/noteDetail';
      args = n.id;
    }
    results.add(AppSearchResult(
      kind: kind,
      title: title,
      snippet: snippet.isEmpty ? title : snippet,
      meta: _dateTimeMeta(created),
      rank: _containsAnyToken(title, tokens) ? 0 : 1,
      sortTime: created,
      route: route,
      arguments: args,
    ));
  }
  return results;
}

List<AppSearchResult> buildRaceRecordResults(
    List<RaceRecord> records, String query) {
  final tokens = searchTokens(query);
  if (tokens.isEmpty) return const [];
  final results = <AppSearchResult>[];
  for (final r in records) {
    final title = '第${r.no}场 ${r.name}'.trim();
    final location = [r.province, r.city].where((e) => e.trim().isNotEmpty).join(' ');
    final detail = <String>[
      if (r.date.trim().isNotEmpty) r.date.trim(),
      if (r.event.trim().isNotEmpty) r.event.trim(),
      ...r.raceTypes.where((e) => e.trim().isNotEmpty),
      if (location.isNotEmpty) location,
      if (r.bib.trim().isNotEmpty) '号码 ${r.bib.trim()}',
      if (r.finishTime.trim().isNotEmpty) r.finishTime.trim(),
      if (r.shoes.trim().isNotEmpty) r.shoes.trim(),
      if (r.note.trim().isNotEmpty) r.note.trim(),
    ].join(' · ');
    final haystack = <String>[
      title,
      detail,
      if (r.startTime.trim().isNotEmpty) r.startTime.trim(),
      if (r.start.trim().isNotEmpty) r.start.trim(),
      if (r.finish.trim().isNotEmpty) r.finish.trim(),
      if (r.hotel.trim().isNotEmpty) r.hotel.trim(),
      if (r.packet.trim().isNotEmpty) r.packet.trim(),
      if (r.rank != null) '排名${r.rank}',
      if (r.finishers != null) '完赛人数${r.finishers}',
      if (r.total != null) '总人数${r.total}',
      if (r.fullCount != null) '全马个数${r.fullCount}',
    ].join(' ');
    if (!containsAllSearchTokens(haystack, tokens)) continue;
    results.add(AppSearchResult(
      kind: AppSearchKind.raceRecord,
      title: title,
      snippet: searchSnippet(detail, query),
      meta: r.date.trim(),
      rank: _containsAnyToken(title, tokens) ? 0 : 1,
      sortTime: _parseDate(r.date),
      route: '/raceDetail',
      arguments: {'recordId': r.id},
    ));
  }
  return results;
}

List<AppSearchResult> buildMarathonResults(
  List<Marathon> marathons,
  Map<int, RaceExtra> extras,
  String query,
) {
  final tokens = searchTokens(query);
  if (tokens.isEmpty) return const [];
  final results = <AppSearchResult>[];
  for (final m in marathons) {
    final saved = extras[m.id];
    final status = (saved != null && saved.raceStatus.trim().isNotEmpty)
        ? saved.raceStatus.trim()
        : statusFromChosen(m.isChosen);
    final events = saved?.events.trim() ?? '';
    final dateStr = m.time == null ? '' : Tools.fmtYMD(m.time!);
    final detail = <String>[
      if (dateStr.isNotEmpty) dateStr,
      status,
      if (events.isNotEmpty) events,
      if ((m.start ?? '').trim().isNotEmpty) '起点 ${m.start!.trim()}',
      if ((m.finish ?? '').trim().isNotEmpty) '终点 ${m.finish!.trim()}',
      if ((m.hotel ?? '').trim().isNotEmpty) m.hotel!.trim(),
      if ((m.packet ?? '').trim().isNotEmpty) m.packet!.trim(),
      if ((m.bibNumber ?? '').trim().isNotEmpty) '号码 ${m.bibNumber!.trim()}',
      if ((saved?.lotteryDate ?? '').trim().isNotEmpty)
        '抽签 ${saved!.lotteryDate.trim()} ${saved.lotteryTime.trim()}'.trim(),
    ].join(' · ');
    final haystack = '${m.name} $detail';
    if (!containsAllSearchTokens(haystack, tokens)) continue;
    results.add(AppSearchResult(
      kind: AppSearchKind.marathon,
      title: m.name,
      snippet: searchSnippet(detail, query),
      meta: dateStr,
      rank: _containsAnyToken(m.name, tokens) ? 0 : 1,
      sortTime: m.time,
      route: '/raceDetail',
      arguments: {'marathonId': m.id},
    ));
  }
  return results;
}

List<AppSearchResult> buildHealthResults(
  List<WeightRecord> weights,
  List<ExerciseRecord> exercises,
  List<DietRecord> diets,
  String query,
) {
  final tokens = searchTokens(query);
  if (tokens.isEmpty) return const [];
  final results = <AppSearchResult>[];

  for (final w in weights) {
    final title = '体重 ${_trimNum(w.value)} 斤';
    final haystack = '${w.date} $title';
    if (!containsAllSearchTokens(haystack, tokens)) continue;
    results.add(AppSearchResult(
      kind: AppSearchKind.weight,
      title: title,
      snippet: w.date,
      meta: w.date,
      rank: _containsAnyToken(title, tokens) ? 0 : 1,
      sortTime: _parseDate(w.date),
      route: '/health',
      arguments: 2,
    ));
  }

  for (final e in exercises) {
    final parts = <String>[];
    if (e.run > 0) parts.add('跑${_trimNum(e.run)}km');
    if (e.ride > 0) parts.add('骑${_trimNum(e.ride)}km');
    if (e.pushups > 0) parts.add('俯卧撑${e.pushups}');
    if (e.situps > 0) parts.add('仰卧起坐${e.situps}');
    if (e.squats > 0) parts.add('深蹲${e.squats}');
    if (e.curl > 0) parts.add('哑铃弯举${e.curl}');
    if (e.steps > 0) parts.add('步数${e.steps}');
    final summary = parts.join(' · ');
    final title = summary.isEmpty ? '锻炼记录' : _clipRunes(summary, 30);
    final detail = <String>[
      if (summary.isNotEmpty) summary,
      e.date,
      if (e.note.trim().isNotEmpty) e.note.trim(),
    ].join(' · ');
    final haystack = '锻炼 锻炼记录 $detail';
    if (!containsAllSearchTokens(haystack, tokens)) continue;
    results.add(AppSearchResult(
      kind: AppSearchKind.exercise,
      title: title,
      snippet: searchSnippet(detail, query),
      meta: e.date,
      rank: _containsAnyToken(title, tokens) ? 0 : 1,
      sortTime: _parseDate(e.date),
      route: '/health',
      arguments: 0,
    ));
  }

  for (final d in diets) {
    final title = '饮食 早${d.breakfast} 午${d.lunch} 晚${d.dinner}';
    final detail = <String>[
      d.date,
      '早餐${d.breakfast} 午餐${d.lunch} 晚餐${d.dinner}',
      if (d.hasFood) d.foodSummary,
    ].join(' · ');
    final haystack = '饮食 $detail';
    if (!containsAllSearchTokens(haystack, tokens)) continue;
    results.add(AppSearchResult(
      kind: AppSearchKind.diet,
      title: title,
      snippet: searchSnippet(detail, query),
      meta: d.date,
      rank: _containsAnyToken(title, tokens) ? 0 : 1,
      sortTime: _parseDate(d.date),
      route: '/health',
      arguments: 1,
    ));
  }

  return results;
}

List<AppSearchResult> buildSexLifeResults(
  List<SexRecord> records,
  List<PeriodRecord> periods,
  String query,
) {
  final tokens = searchTokens(query);
  if (tokens.isEmpty) return const [];
  final results = <AppSearchResult>[];

  for (final r in records) {
    final date = r.dateKey;
    final time = r.timeLabel;
    final title = '性生活 $date $time'.trim();
    final methods = r.methods.join('、');
    final detail = <String>[
      date,
      if (time.isNotEmpty) time,
      if (methods.isNotEmpty) methods,
      '硬度${r.hardness}星',
      '愉悦度${r.pleasure}星',
    ].join(' · ');
    final haystack = '性生活 $title $detail';
    if (!containsAllSearchTokens(haystack, tokens)) continue;
    results.add(AppSearchResult(
      kind: AppSearchKind.sexRecord,
      title: title,
      snippet: searchSnippet(detail, query),
      meta: date,
      rank: _containsAnyToken(title, tokens) ? 0 : 1,
      sortTime: r.dateTime,
      route: '/sexlife',
      arguments: date,
    ));
  }

  for (final p in periods) {
    final sameDay = p.startDate == p.endDate;
    final title = sameDay
        ? '月经 ${p.startDate}'
        : '月经 ${p.startDate} ~ ${p.endDate}';
    final start = _parseDate(p.startDate);
    final end = _parseDate(p.endDate);
    final days = (start != null && end != null && !end.isBefore(start))
        ? end.difference(start).inDays + 1
        : null;
    final haystack = '月经 ${p.startDate} ${p.endDate}';
    if (!containsAllSearchTokens(haystack, tokens)) continue;
    results.add(AppSearchResult(
      kind: AppSearchKind.periodRecord,
      title: title,
      snippet: days == null ? '' : '$days 天',
      meta: p.startDate,
      rank: _containsAnyToken(title, tokens) ? 0 : 1,
      sortTime: start,
      route: '/sexlife',
      arguments: p.startDate,
    ));
  }

  return results;
}

List<AppSearchResult> buildDrinkResults(
    List<DrinkRecord> records, String query) {
  final tokens = searchTokens(query);
  if (tokens.isEmpty) return const [];
  final results = <AppSearchResult>[];
  for (final r in records) {
    final timeLabel = r.slot?.display ?? r.time;
    final timePart = timeLabel.isEmpty ? '' : ' $timeLabel';
    final placeText = r.place.trim();
    final title =
        '喝酒 ${r.date}$timePart${placeText.isEmpty ? '' : ' · $placeText'}';
    final detailParts = <String>[
      if (r.hosts.isNotEmpty) '主人家 ${r.hosts.join('、')}',
      if (r.companions.isNotEmpty) '跟谁喝 ${r.companions.join('、')}',
      if (r.place.trim().isNotEmpty) r.place.trim(),
      if (r.baijiuLiang > 0 || r.baijiuBrand.trim().isNotEmpty)
        '白酒 ${_trimNum(r.baijiuLiang)}两 ${r.baijiuBrand.trim()}'.trim(),
      if (r.beerBottles > 0 || r.beerBrand.trim().isNotEmpty)
        '啤酒 ${r.beerBottles}瓶 ${r.beerBrand.trim()}'.trim(),
      '醉酒${r.drunkenness}星',
      if (r.cost > 0) '花费${_trimNum(r.cost)}元',
      if (r.note.trim().isNotEmpty) r.note.trim(),
    ];
    final detail = detailParts.join(' · ');
    final haystack = '喝酒 $title $detail';
    if (!containsAllSearchTokens(haystack, tokens)) continue;
    results.add(AppSearchResult(
      kind: AppSearchKind.drinkRecord,
      title: title,
      snippet: searchSnippet(detail, query),
      meta: r.date,
      rank: _containsAnyToken(title, tokens) ? 0 : 1,
      sortTime: r.dateTime ?? _parseDate(r.date),
      route: '/drink',
      arguments: r.date,
    ));
  }
  return results;
}

List<AppSearchResult> buildChecklistResults(
    List<KitPanel> panels, String query) {
  final tokens = searchTokens(query);
  if (tokens.isEmpty) return const [];
  final results = <AppSearchResult>[];
  for (final panel in panels) {
    for (final item in panel.items) {
      final name = item.name.trim();
      if (name.isEmpty) continue;
      if (!containsAllSearchTokens('$name ${panel.title}', tokens)) continue;
      results.add(AppSearchResult(
        kind: AppSearchKind.checklistItem,
        title: name,
        snippet: panel.title,
        meta: item.checked ? '已勾选' : '未勾选',
        rank: _containsAnyToken(name, tokens) ? 0 : 1,
        route: '/checklist',
      ));
    }
  }
  return results;
}

List<AppSearchResult> buildTimetableResults(
  List<TimetablePeriod> periods,
  Map<String, TimetableCell> cells,
  String query,
) {
  final tokens = searchTokens(query);
  if (tokens.isEmpty) return const [];
  final results = <AppSearchResult>[];
  cells.forEach((key, cell) {
    if (cell.isEmpty) return;
    final parts = key.split('_');
    if (parts.length != 2) return;
    final periodIndex = int.tryParse(parts[0]);
    final dayIndex = int.tryParse(parts[1]);
    if (periodIndex == null || dayIndex == null) return;
    final day = (dayIndex >= 0 && dayIndex < TimetableController.allDayNames.length)
        ? TimetableController.allDayNames[dayIndex]
        : '';
    final period =
        (periodIndex >= 0 && periodIndex < periods.length) ? periods[periodIndex] : null;
    final periodLabel = period == null || period.label.trim().isEmpty
        ? '第${periodIndex + 1}节'
        : '第${period.label.trim()}节';
    final title = cell.cls.trim().isNotEmpty
        ? cell.cls.trim()
        : (cell.loc.trim().isNotEmpty ? cell.loc.trim() : cell.teacher.trim());
    final detail = <String>[
      if (day.isNotEmpty) day,
      periodLabel,
      if (period != null && period.time.trim().isNotEmpty) period.time.trim(),
      if (cell.loc.trim().isNotEmpty) cell.loc.trim(),
      if (cell.teacher.trim().isNotEmpty) cell.teacher.trim(),
    ].join(' · ');
    final haystack = '$title $detail';
    if (!containsAllSearchTokens(haystack, tokens)) return;
    results.add(AppSearchResult(
      kind: AppSearchKind.timetableCell,
      title: title,
      snippet: searchSnippet(detail, query),
      meta: [day, periodLabel].where((e) => e.isNotEmpty).join(' '),
      rank: _containsAnyToken(title, tokens) ? 0 : 1,
      route: '/timeTable',
    ));
  });
  return results;
}

// ---------------------------------------------------------------------------
// 全局搜索入口（从数据库 / 各控制器取数）
// ---------------------------------------------------------------------------

/// 搜索本 App 的全部数据：笔记（含置顶）、日记、待办、比赛记录、比赛助手赛事、
/// 健康记录（体重 / 锻炼 / 饮食）、性生活、月经、喝酒、参赛清单、课程表。
///
/// 结果按分类顺序排列，同类内按匹配程度 + 时间倒序排列。
Future<List<AppSearchResult>> searchAllData(String query) async {
  final tokens = searchTokens(query);
  if (tokens.isEmpty) return const [];
  final results = <AppSearchResult>[];

  // 1) 笔记 / 日记 / 待办（同一张 Isar 表，按 cabId 分类）
  try {
    final notes = await Database.isar.notes.where().anyId().findAll();
    results.addAll(buildNoteSearchResults(notes, query));
  } catch (e) {
    debugPrint('[搜索] 读取笔记失败：$e');
  }

  // 2) 马拉松比赛助手中的赛事
  try {
    final marathons = await Database.isar.marathons.where().anyId().findAll();
    final extras = Get.isRegistered<RaceExtraController>()
        ? <int, RaceExtra>{...Get.find<RaceExtraController>().extras}
        : <int, RaceExtra>{};
    results.addAll(buildMarathonResults(marathons, extras, query));
  } catch (e) {
    debugPrint('[搜索] 读取赛事失败：$e');
  }

  // 3) 参赛记录
  if (Get.isRegistered<RaceRecordController>()) {
    results.addAll(buildRaceRecordResults(
      Get.find<RaceRecordController>().records.toList(),
      query,
    ));
  }

  // 4) 健康记录
  if (Get.isRegistered<HealthController>()) {
    final health = Get.find<HealthController>();
    results.addAll(buildHealthResults(
      health.weights.toList(),
      health.exercises.toList(),
      health.diets.toList(),
      query,
    ));
  }

  // 5) 性生活 / 月经
  if (Get.isRegistered<SexLifeController>()) {
    final sex = Get.find<SexLifeController>();
    results.addAll(buildSexLifeResults(
      sex.records.toList(),
      sex.periods.toList(),
      query,
    ));
  }

  // 6) 喝酒记录
  if (Get.isRegistered<DrinkController>()) {
    results.addAll(buildDrinkResults(
      Get.find<DrinkController>().records.toList(),
      query,
    ));
  }

  // 7) 参赛物品清单
  if (Get.isRegistered<KitController>()) {
    results.addAll(buildChecklistResults(
      Get.find<KitController>().panels.toList(),
      query,
    ));
  }

  // 8) 课程表
  if (Get.isRegistered<TimetableController>()) {
    final tt = Get.find<TimetableController>();
    results.addAll(buildTimetableResults(
      tt.periods.toList(),
      Map<String, TimetableCell>.from(tt.cells),
      query,
    ));
  }

  results.sort((a, b) {
    final k = a.kind.index.compareTo(b.kind.index);
    if (k != 0) return k;
    final r = a.rank.compareTo(b.rank);
    if (r != 0) return r;
    final at = a.sortTime?.millisecondsSinceEpoch ?? 0;
    final bt = b.sortTime?.millisecondsSinceEpoch ?? 0;
    if (at != bt) return bt.compareTo(at);
    return a.title.compareTo(b.title);
  });
  return results;
}

/// 笔记页搜索框：在全部笔记（cabId >= 250）中按关键词搜索。
Future<List<Note>> searchAllNotes(String query) async {
  if (searchTokens(query).isEmpty) return const [];
  final notes = await Database.isar.notes.where().anyId().findAll();
  return filterNotesForSearch(notes, query, onlyNoteTypes: true);
}