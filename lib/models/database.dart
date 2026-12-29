import 'dart:async';
import 'dart:io';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:isar/isar.dart';
import 'package:path_provider/path_provider.dart';
import 'package:cabbbage/models/marathon.dart';
import 'package:cabbbage/models/note.dart';
import 'package:cabbbage/models/seed_data.dart';
import 'package:cabbbage/services/cloud/cloud_sync_service.dart';
import 'package:cabbbage/services/widget_bridge.dart';
import 'package:cabbbage/tools/tools.dart';
import 'package:get_storage/get_storage.dart';

class Database extends GetxController {
  static late Isar isar;
  Database() {
    // 这里什么都不用写
    fetchNotes();
  }
  // 初始化数据库
  static Future<void> initialize() async {
    final dir = await getApplicationDocumentsDirectory();
    isar = await Isar.open([MarathonSchema, NoteSchema], directory: dir.path);
    debugPrint("[成功]Isar初始化成功！");
  }

  /// 一次性迁移：把旧版「小西语录」本地数据（quotes_list）转为普通笔记（cabId = 250），
  /// 原语录日期作为创建时间；迁移完成后删除 quotes_list，之后不再保留语录专用存储。
  static Future<void> migrateLegacyQuotes() async {
    final box = GetStorage();
    final raw = box.read('quotes_list');
    if (raw == null) return;
    var count = 0;
    await isar.writeTxn(() async {
      if (raw is List) {
        for (final e in raw) {
          if (e is! Map) continue;
          final m = Map<String, dynamic>.from(e);
          final text = (m['text'] ?? '').toString().trim();
          if (text.isEmpty) continue;
          final date = Tools.parseYMD((m['date'] ?? '').toString());
          final created = DateTime(date.year, date.month, date.day, 12);
          final note = Note()
            ..text = text
            ..cabId = 250
            ..createdTime = created
            ..lastEditedTime = created;
          await isar.notes.put(note);
          count++;
        }
      }
    });
    await box.remove('quotes_list');
    debugPrint('[迁移] 小西语录转为笔记：$count 条，已清理 quotes_list');
  }

  /// 一次性修复：早期版本在「新设备首次登录已有云端账号」时，会把本机自动写入的
  /// 内置示例笔记 / 示例赛事当成用户数据再上传一份，与云端拉回的同一批内容重复。
  /// 这里按内容识别内置示例数据：同一内容存在多份时只保留一份，删除其余副本
  /// （删除后下一次云同步会给这些副本打上删除标记，云端与其他设备一并清理）。
  ///    - 示例笔记：保留创建时间最早的一份（云端原件早于本机种子）；
  ///    - 示例赛事：没有创建时间，保留本地 id 最大的一份（本机种子先写入、id 更小，
  ///      后从云端拉回的副本 id 更大）。
  /// 幂等：没有重复时什么都不做。
  static Future<void> cleanupDuplicateSeedData() async {
    final notes = await isar.notes.where().anyId().findAll();
    final noteGroups = <String, List<Note>>{};
    for (final n in notes) {
      if (!SeedData.isSeedNote(n.text)) continue;
      noteGroups.putIfAbsent('${n.cabId}|${n.text.trim()}', () => <Note>[]).add(n);
    }
    final removeNoteIds = <int>[];
    for (final list in noteGroups.values) {
      if (list.length < 2) continue;
      list.sort((a, b) {
        final ta = a.createdTime?.millisecondsSinceEpoch ?? 0;
        final tb = b.createdTime?.millisecondsSinceEpoch ?? 0;
        if (ta != tb) return ta.compareTo(tb);
        return b.id.compareTo(a.id);
      });
      removeNoteIds.addAll(list.skip(1).map((n) => n.id));
    }

    final marathons = await isar.marathons.where().anyId().findAll();
    final marathonGroups = <String, List<Marathon>>{};
    for (final m in marathons) {
      if (!SeedData.isSeedMarathon(name: m.name, time: m.time)) continue;
      marathonGroups
          .putIfAbsent('${m.name}|${m.time?.millisecondsSinceEpoch}', () => <Marathon>[])
          .add(m);
    }
    final removeMarathonIds = <int>[];
    for (final list in marathonGroups.values) {
      if (list.length < 2) continue;
      list.sort((a, b) => b.id.compareTo(a.id));
      removeMarathonIds.addAll(list.skip(1).map((m) => m.id));
    }

    if (removeNoteIds.isEmpty && removeMarathonIds.isEmpty) return;
    await isar.writeTxn(() async {
      for (final id in removeNoteIds) {
        await isar.notes.delete(id);
      }
      for (final id in removeMarathonIds) {
        await isar.marathons.delete(id);
      }
    });
    debugPrint('[迁移] 清理重复的内置示例数据：笔记 ${removeNoteIds.length} 条、赛事 ${removeMarathonIds.length} 条');
  }
  // ----------------------------------------------
  //  Marathon表相关操作
  // ----------------------------------------------

  // 通过GetX存储比赛列表
  final List allMarathons = [].obs;
  final List stillMarathons = [].obs;
  final List expiredMarathons = [].obs;
  final List noChosenMarathons = [].obs;
  final List currentMarathon = [].obs;
  // 全部赛事原始列表（不筛选，供升级版比赛助手使用）
  final List rawMarathons = [].obs;

  Future<void> fetchRawMarathons() async {
    final list = await isar.marathons.where().sortByTime().findAll();
    rawMarathons.clear();
    rawMarathons.addAll(list);
  }

  // 添加比赛
  Future<int> addMarathon(
      String name,
      DateTime time,
      String start,
      String finish,
      String hotel,
      String packet,
      String bibNumber,
      byte isChosen) async {
    final newMarathon = Marathon()
      ..name = name
      ..time = time
      ..start = start
      ..finish = finish
      ..hotel = hotel
      ..packet = packet
      ..bibNumber = bibNumber
      ..isChosen = isChosen;

    final id = await isar.writeTxn(() => isar.marathons.put(newMarathon));
    notifyCloudLocalChanged();
    debugPrint("[成功][Marathon]添加比赛数据成功！");
    update();
    await fetchMarathons();
    return id;
  }

  // 读取马拉松比赛数据
  Future<void> fetchMarathons() async {
    await fetchRawMarathons();
    // 获取未过期且还未出签的全部马拉松赛事
    List<Marathon> fetchMarathons = await isar.marathons
        .filter()
        .timeGreaterThan(DateTime.now())
        .not()
        .isChosenEqualTo(2)
        .sortByTime()
        .findAll();
    allMarathons.clear();
    allMarathons.addAll(fetchMarathons);
    // 获取还未到达日期的最近三条记录，首页显示用
    fetchMarathons = await isar.marathons
        .filter()
        .timeGreaterThan(DateTime.now())
        .sortByTime()
        .limit(3)
        .findAll();
    stillMarathons.clear();
    stillMarathons.addAll(fetchMarathons);
    // 获取未中签且还未过期的比赛，比赛助手页面使用
    fetchMarathons = await isar.marathons
        .filter()
        .isChosenEqualTo(2)
        .timeGreaterThan(DateTime.now())
        .sortByTime()
        .findAll();
    noChosenMarathons.clear();
    noChosenMarathons.addAll(fetchMarathons);
    // 获取过期的比赛，比赛助手页面使用
    fetchMarathons = await isar.marathons
        .filter()
        .timeLessThan(DateTime.now())
        .sortByTimeDesc()
        .findAll();
    expiredMarathons.clear();
    expiredMarathons.addAll(fetchMarathons);
    debugPrint("[成功][Marathon]马拉松比赛数据读取成功！");
    // 同步桌面小组件「马拉松比赛助手」的倒计时数据
    WidgetBridge.sync(this);
  }

  // 通过id读取一条马拉松数据
  Future<void> getMarathon(int id) async {
    List<Marathon> fetchMarathons =
        await isar.marathons.where().idEqualTo(id).findAll();
    currentMarathon.clear();
    currentMarathon.addAll(fetchMarathons);
    debugPrint("[成功][Marathon]通过id读取一条Marathon成功！");
  }

  // 修改马拉松比赛数据
  Future<void> updateMarathon(
    int id,
    String name,
    DateTime time,
    String start,
    String finish,
    String hotel,
    String packet,
    String bibNumber,
    byte isChosen,
  ) async {
    final existingMarathon = await isar.marathons.get(id);
    if (existingMarathon != null) {
      existingMarathon
        ..name = name
        ..time = time
        ..start = start
        ..finish = finish
        ..hotel = hotel
        ..packet = packet
        ..bibNumber = bibNumber
        ..isChosen = isChosen;
      await isar.writeTxn(() => isar.marathons.put(existingMarathon));
      notifyCloudLocalChanged();
      debugPrint("[成功][Marathon]马拉松比赛数据修改成功！");
      update();
      fetchMarathons();
    }
  }

  // 删除数据
  Future<void> deleteMarathon(int id) async {
    await isar.writeTxn(() => isar.marathons.delete(id));
    notifyCloudLocalChanged();
    debugPrint("[成功][Marathon]删除马拉松成功！");
    update();
    fetchMarathons();
  }

  // ----------------------------------------------
  //  Notes表相关操作
  // ----------------------------------------------
  // 列表分页：首屏只取一页，滚动到底部再加载下一页，避免超过 50 条后不再显示
  static const int kNotePageSize = 20;
  static const int kTodoPageSize = 20;

  final List currentNotes = [].obs;
  final List lastNotes = [].obs;
  // 随机笔记候选：取 4 条（仪表盘固定展示前 3 条；桌面小组件有富余高度时追加第 4 条）
  final List randomNotes = [].obs;
  final List todos = [].obs;
  final List lastTodos = [].obs;

  // fetchNotes 合并执行：同一时刻只跑一轮，期间重复调用只会在本轮结束后补跑一次
  bool _fetchingNotes = false;
  bool _notesRefetchQueued = false;
  bool _pendingRefreshCounts = false;
  Completer<void>? _fetchNotesCompleter;

  // 笔记列表已加载条数与是否还有更多（笔记列表触底时调 loadMoreNotes）
  int _notesLimit = kNotePageSize;
  bool hasMoreNotes = false;
  bool _loadingMoreNotes = false;

  // 待办列表已加载条数与是否还有更多（待办列表触底时调 loadMoreTodos）
  int _todosLimit = kTodoPageSize;
  bool hasMoreTodos = false;
  bool _loadingMoreTodos = false;

  // 日记页：当前选中的日期、当天记录（按创建时间倒序，最新在上）、最近日期各自记录条数（用于日期条圆点）
  final Rx<DateTime> timelineDay = Tools.dateOnly(DateTime.now()).obs;
  final RxList<Note> dayNotes = <Note>[].obs;
  final RxInt dayNotesTotal = 0.obs;
  final RxMap<String, int> dayCounts = <String, int>{}.obs;

  // 日记当天记录分页：已加载条数与是否还有更早的记录
  int _dayNotesLimit = kNotePageSize;
  bool hasMoreDayNotes = false;
  bool _loadingMoreDayNotes = false;

  // 切换日记页选中的日期并按时间倒序加载当天记录（最新的排最前）
  Future<void> setTimelineDay(DateTime day) async {
    final target = Tools.dateOnly(day);
    timelineDay.value = target;
    _dayNotesLimit = kNotePageSize;
    await _fetchDayNotes(target);
    await _fetchDayCounts();
  }

  // 读取某一天（00:00 ~ 次日 00:00）创建的记录，按创建时间倒序，分页取前 _dayNotesLimit 条
  Future<void> _fetchDayNotes(DateTime day) async {
    final start = Tools.dateOnly(day);
    final end = start.add(const Duration(days: 1));
    List<Note> notes = await isar.notes
        .filter()
        .createdTimeBetween(start, end, includeLower: true, includeUpper: false)
        .sortByCreatedTimeDesc()
        .limit(_dayNotesLimit + 1)
        .findAll();
    final total = await isar.notes
        .filter()
        .createdTimeBetween(start, end, includeLower: true, includeUpper: false)
        .count();
    // 快速切换日期时避免旧查询回填覆盖新日期
    if (Tools.isSameDay(timelineDay.value, start)) {
      hasMoreDayNotes = notes.length > _dayNotesLimit;
      dayNotes.assignAll(notes.take(_dayNotesLimit));
      dayNotesTotal.value = total;
    }
    debugPrint(
        "[成功][Note]${Tools.fmtYMD(start)} 日记记录 ${notes.length} 条（共 $total 条）");
  }

  /// 读取某一天的全部记录（不分页，按创建时间升序），供日记页 AI 总结使用。
  Future<List<Note>> fetchAllDayNotes(DateTime day) async {
    final start = Tools.dateOnly(day);
    final end = start.add(const Duration(days: 1));
    return isar.notes
        .filter()
        .createdTimeBetween(start, end, includeLower: true, includeUpper: false)
        .sortByCreatedTime()
        .findAll();
  }

  /// 日记页滚动到底部时调用：再加载一页当天更早的记录。
  Future<void> loadMoreDayNotes() async {
    if (!hasMoreDayNotes || _loadingMoreDayNotes) return;
    _loadingMoreDayNotes = true;
    _dayNotesLimit += kNotePageSize;
    try {
      await _fetchDayNotes(timelineDay.value);
    } finally {
      _loadingMoreDayNotes = false;
    }
  }

  // 统计日期条覆盖范围内的每日记录条数（最近 14 天 + 当前选中日期）
  Future<void> _fetchDayCounts() async {
    final today = Tools.dateOnly(DateTime.now());
    final recentStart = today.subtract(const Duration(days: 13));
    final selected = Tools.dateOnly(timelineDay.value);
    final start = selected.isBefore(recentStart) ? selected : recentStart;
    final end = today.add(const Duration(days: 1));
    List<Note> notes = await isar.notes
        .filter()
        .createdTimeBetween(start, end, includeLower: true, includeUpper: false)
        .findAll();
    final counts = <String, int>{};
    for (final note in notes) {
      final t = note.createdTime;
      if (t == null) continue;
      final key = Tools.fmtYMD(t);
      counts[key] = (counts[key] ?? 0) + 1;
    }
    dayCounts.clear();
    dayCounts.addAll(counts);
  }

  // 添加Note数据（createdTime 可指定，用于日记页补记历史日期）
  Future<void> addNote(String textFromUser,
      {int cabId = 250,
      DateTime? createdTime,
      List<String> images = const []}) async {
    final now = DateTime.now();
    final newNote = Note()
      ..text = textFromUser
      ..cabId = cabId
      ..images = List<String>.from(images)
      ..createdTime = createdTime ?? now
      ..lastEditedTime = now;

    await isar.writeTxn(() => isar.notes.put(newNote));
    notifyCloudLocalChanged();
    debugPrint("[成功][Note]添加Note成功！");
    // 先刷新内存列表再通知页面，否则页面会用旧列表重建
    await fetchNotes(refreshDayCounts: true);
    update();
  }

  // 读取Note数据。
  // [refreshDayCounts] 为 true 时才重新统计日记日期条的每日条数（新增/删除笔记后需要）。
  Future<void> fetchNotes({bool refreshDayCounts = false}) {
    if (_fetchingNotes) {
      _notesRefetchQueued = true;
      if (refreshDayCounts) _pendingRefreshCounts = true;
      return _fetchNotesCompleter?.future ?? Future<void>.value();
    }
    _fetchingNotes = true;
    _pendingRefreshCounts = refreshDayCounts;
    final completer = Completer<void>();
    _fetchNotesCompleter = completer;
    unawaited(() async {
      try {
        do {
          _notesRefetchQueued = false;
          final counts = _pendingRefreshCounts;
          _pendingRefreshCounts = false;
          await _applyNotesPage();
          await fetchLastNote();
          await fetchRandomNotes();
          await fetchTodos();
          await fetchLastTodos();
          // 同步刷新日记页当前日期数据（日期条圆点按需刷新）
          await _fetchDayNotes(timelineDay.value);
          if (counts) await _fetchDayCounts();
          debugPrint("[成功][Note]Note数据读取成功！");
          // 通知 GetBuilder<Database> 页面（待办 / 笔记 / 日记等）：
          // 异步读取完成后重建界面。
          update();
          // 同步桌面小组件「待办事项」「随机笔记」的数据
          WidgetBridge.sync(this);
        } while (_notesRefetchQueued);
      } catch (e) {
        debugPrint("[失败][Note]刷新数据异常：$e");
      } finally {
        _fetchingNotes = false;
        _fetchNotesCompleter = null;
        if (!completer.isCompleted) completer.complete();
      }
    }());
    return completer.future;
  }

  /// 按当前已加载条数 [_notesLimit] 刷新笔记列表：
  /// 笔记与图片笔记（cabId=8）统一按「置顶优先、创建时间倒序」混排；
  /// 两边各多查 1 条用来判断是否还有下一页。
  Future<void> _applyNotesPage() async {
    List<Note> normalNotes = await isar.notes
        .filter()
        .cabIdGreaterThan(249)
        .sortByCabIdDesc()
        .thenByCreatedTimeDesc()
        .limit(_notesLimit + 1)
        .findAll();
    List<Note> imageNotes = await isar.notes
        .filter()
        .cabIdEqualTo(8)
        .sortByCreatedTimeDesc()
        .limit(_notesLimit + 1)
        .findAll();
    final merged = <Note>[...normalNotes, ...imageNotes];
    merged.sort((a, b) {
      // 置顶笔记永远排在最前
      final aTop = a.cabId == 255 ? 0 : 1;
      final bTop = b.cabId == 255 ? 0 : 1;
      if (aTop != bTop) return aTop.compareTo(bTop);
      final ta = a.createdTime?.millisecondsSinceEpoch ?? 0;
      final tb = b.createdTime?.millisecondsSinceEpoch ?? 0;
      if (ta != tb) return tb.compareTo(ta);
      return b.id.compareTo(a.id);
    });
    hasMoreNotes = merged.length > _notesLimit;
    currentNotes.clear();
    currentNotes.addAll(merged.take(_notesLimit));
  }

  /// 笔记列表滚动到底部时调用：再加载一页并通知页面刷新。
  Future<void> loadMoreNotes() async {
    if (!hasMoreNotes || _loadingMoreNotes) return;
    _loadingMoreNotes = true;
    _notesLimit += kNotePageSize;
    try {
      await _applyNotesPage();
    } finally {
      _loadingMoreNotes = false;
    }
    update();
  }

  // 读取最后一条Note数据
  Future<void> fetchLastNote() async {
    // 这个地方不能用Id排序很是困惑，只能用时间倒序取最后一条记录
    List<Note> fetchNotes = await isar.notes
        .filter()
        .cabIdGreaterThan(249)
        .sortByCreatedTimeDesc()
        .limit(5)
        .findAll();
    lastNotes.clear();
    lastNotes.addAll(fetchNotes);
    debugPrint("[成功][Note]最后5条Note读取成功！");
  }

  // 从全部笔记（cabId > 249，排除空内容）中随机取 4 条：
  // 前 3 条供仪表盘随机笔记方块展示，4 条全部推给桌面小组件（高度有富余时追加第 4 条）
  Future<void> fetchRandomNotes() async {
    final List<Note> notes = await isar.notes
        .filter()
        .cabIdGreaterThan(249)
        .findAll();
    notes.removeWhere((n) => n.text.trim().isEmpty);
    notes.shuffle(Random());
    randomNotes.clear();
    randomNotes.addAll(notes.take(4));
    debugPrint("[成功][Note]随机4条Note读取成功！");
    // 随机笔记可能被仪表盘单独重随（从笔记页返回），同步刷新桌面小组件
    WidgetBridge.sync(this);
  }

  // 读取Todo数据
  Future<void> fetchTodos() async {
    await _applyTodosPage();
    debugPrint("[成功][Todo]Todo信息读取成功！");
  }

  /// 按当前已加载条数 [_todosLimit] 刷新待办列表：未完成优先、最近编辑在前；
  /// 多查 1 条用来判断是否还有下一页。
  Future<void> _applyTodosPage() async {
    List<Note> fetchNotes = await isar.notes
        .filter()
        .cabIdLessThan(2)
        .sortByCabId()
        .thenByLastEditedTimeDesc()
        .limit(_todosLimit + 1)
        .findAll();
    hasMoreTodos = fetchNotes.length > _todosLimit;
    todos.clear();
    todos.addAll(fetchNotes.take(_todosLimit));
  }

  /// 待办列表滚动到底部时调用：再加载一页并通知页面刷新。
  Future<void> loadMoreTodos() async {
    if (!hasMoreTodos || _loadingMoreTodos) return;
    _loadingMoreTodos = true;
    _todosLimit += kTodoPageSize;
    try {
      await _applyTodosPage();
    } finally {
      _loadingMoreTodos = false;
    }
    update();
  }

  // 读取最后三条Todo数据
  Future<void> fetchLastTodos() async {
    List<Note> fetchNotes = await isar.notes
        .filter()
        .cabIdLessThan(2)
        .sortByCabId()
        .thenByLastEditedTimeDesc()
        .limit(3)
        .findAll();
    lastTodos.clear();
    lastTodos.addAll(fetchNotes);
    debugPrint("[成功][Todo]最后三条Todo读取成功！");
  }

  // 修改数据（images 为 null 时不改动原有图片附件）
  Future<void> updateNote(int id, String newText,
      {List<String>? images}) async {
    final existingNote = await isar.notes.get(id);
    if (existingNote != null) {
      existingNote
        ..text = newText
        ..lastEditedTime = DateTime.now();
      if (images != null) {
        existingNote.images = List<String>.from(images);
      }
      await isar.writeTxn(() => isar.notes.put(existingNote));
      notifyCloudLocalChanged();
      debugPrint("[成功][Note]数据修改成功！");
      await fetchNotes();
      update();
    }
  }

  // 修改记录时间（日记时间线可调整记录日期 / 时刻；不改动最后编辑时间）
  Future<void> updateNoteCreatedTime(int id, DateTime createdTime) async {
    final existingNote = await isar.notes.get(id);
    if (existingNote == null) return;
    existingNote.createdTime = createdTime;
    await isar.writeTxn(() => isar.notes.put(existingNote));
    notifyCloudLocalChanged();
    debugPrint("[成功][Note]记录时间修改成功！");
    await fetchNotes();
    update();
  }

  // 置顶note
  Future<void> setTopNote(int id) async {
    await changeCabId(id, 255);
    debugPrint("[成功][Note]置顶成功！");
  }

  // 取消置顶note
  Future<void> cancelTopNote(int id) async {
    await changeCabId(id, 250);
    debugPrint("[成功][Note]取消置顶成功！");
  }

  // 切换「喜欢」标记：返回切换后的状态（不改动 lastEditedTime，避免影响排序）
  Future<bool> toggleLikeNote(int id) async {
    final existingNote = await isar.notes.get(id);
    if (existingNote == null) return false;
    existingNote.isLiked = !existingNote.isLiked;
    await isar.writeTxn(() => isar.notes.put(existingNote));
    notifyCloudLocalChanged();
    debugPrint("[成功][Note]喜欢状态切换为 ${existingNote.isLiked}！");
    await fetchNotes();
    update();
    return existingNote.isLiked;
  }

  // 改变CabId切换类型，待办完成也是在这里修改cabId
  Future<void> changeCabId(int id, int newCabId) async {
    final existingNote = await isar.notes.get(id);
    if (existingNote != null) {
      existingNote
        ..cabId = newCabId
        ..lastEditedTime = DateTime.now();
      await isar.writeTxn(() => isar.notes.put(existingNote));
      notifyCloudLocalChanged();
      debugPrint("[成功][Note]CabId切换为$newCabId！");
      await fetchNotes();
      update();
    }
  }

  // 删除数据
  Future<void> deleteNote(int id) async {
    final existing = await isar.notes.get(id);
    await isar.writeTxn(() => isar.notes.delete(id));
    // 顺手删除这条记录附带的本地图片文件，避免磁盘空间只增不减
    if (existing != null) {
      final files = <String>[...existing.images];
      if (existing.cabId == 8 && existing.text.isNotEmpty) {
        files.add(existing.text);
      }
      for (final p in files) {
        try {
          final f = File(p);
          if (await f.exists()) await f.delete();
        } catch (_) {
          // 删除失败不影响笔记删除
        }
      }
    }
    notifyCloudLocalChanged();
    debugPrint("[成功][Note]note删除成功！");
    await fetchNotes(refreshDayCounts: true);
    update();
  }
}
