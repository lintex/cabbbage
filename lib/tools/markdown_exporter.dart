import 'dart:io';

import 'package:cabbbage/controllers/health_controller.dart';
import 'package:cabbbage/controllers/kit_controller.dart';
import 'package:cabbbage/controllers/quote_controller.dart';
import 'package:cabbbage/controllers/race_extra_controller.dart';
import 'package:cabbbage/controllers/timetable_controller.dart';
import 'package:cabbbage/models/database.dart';
import 'package:cabbbage/models/marathon.dart';
import 'package:cabbbage/models/note.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';
import 'package:isar/isar.dart';
import 'package:path_provider/path_provider.dart';

/// 一个待写入的 Markdown 文件（文件名 + 内容）。
class MarkdownExportFile {
  final String name;
  final String content;

  MarkdownExportFile(this.name, this.content);
}

/// 导出结果：写入数量与保存位置显示名。
class MarkdownExportResult {
  final int count;
  final String locationName;

  MarkdownExportResult({required this.count, required this.locationName});
}

/// 将全部本地数据按分类导出为 Markdown 文件。
/// Android 通过原生 SAF 文件夹选择器选择保存位置；桌面端保存到「下载/开笔记Markdown」。
class MarkdownExporter {
  static const MethodChannel _channel = MethodChannel('cabbbage/export');

  /// 弹出保存位置选择并导出全部数据；用户取消返回 null。
  static Future<MarkdownExportResult?> exportAll() async {
    final files = await buildFiles();

    if (Platform.isAndroid) {
      final picked = await _channel.invokeMethod<Map>('pickDirectory');
      if (picked == null) return null;
      final uri = picked['uri']?.toString() ?? '';
      final name = picked['name']?.toString() ?? '所选文件夹';
      if (uri.isEmpty) return null;
      final count = await _channel.invokeMethod<int>('writeFiles', {
        'uri': uri,
        'files':
            files.map((e) => {'name': e.name, 'content': e.content}).toList(),
      });
      return MarkdownExportResult(
        count: count ?? files.length,
        locationName: name,
      );
    }

    Directory dir;
    final downloads = await getDownloadsDirectory();
    if (downloads != null) {
      dir = Directory('${downloads.path}${Platform.pathSeparator}开笔记Markdown');
    } else {
      final docs = await getApplicationDocumentsDirectory();
      dir = Directory('${docs.path}${Platform.pathSeparator}开笔记Markdown');
    }
    if (!await dir.exists()) {
      await dir.create(recursive: true);
    }
    for (final f in files) {
      final file = File('${dir.path}${Platform.pathSeparator}${f.name}');
      await file.writeAsString(f.content, flush: true);
    }
    return MarkdownExportResult(
      count: files.length,
      locationName: dir.path,
    );
  }

  /// 生成全部 Markdown 分类文件。
  static Future<List<MarkdownExportFile>> buildFiles() async {
    final now = _fmt(DateTime.now());
    final notes = await Database.isar.notes
        .where()
        .anyId()
        .sortByCreatedTimeDesc()
        .findAll();
    final marathons =
        await Database.isar.marathons.where().anyId().sortByTime().findAll();

    return <MarkdownExportFile>[
      MarkdownExportFile('待办.md', _buildTodos(notes, now)),
      MarkdownExportFile('笔记.md', _buildNotes(notes, now)),
      MarkdownExportFile('草稿.md', _buildDrafts(notes, now)),
      MarkdownExportFile('图片记录.md', _buildImages(notes, now)),
      MarkdownExportFile('马拉松赛事.md', _buildMarathons(marathons, now)),
      MarkdownExportFile('体重记录.md', _buildWeights(now)),
      MarkdownExportFile('锻炼记录.md', _buildExercises(now)),
      MarkdownExportFile('饮食记录.md', _buildDiets(now)),
      MarkdownExportFile('参赛清单.md', _buildKit(now)),
      MarkdownExportFile('小西语录.md', _buildQuotes(now)),
      MarkdownExportFile('课程表.md', _buildTimetable(now)),
    ];
  }

  // ---------------- 各分类 Markdown ----------------

  static String _buildTodos(List<Note> notes, String now) {
    final todos = notes.where((n) => n.cabId == 0 || n.cabId == 1).toList();
    final pending = todos.where((n) => n.cabId == 0).toList();
    final done = todos.where((n) => n.cabId == 1).toList();
    final b = StringBuffer();
    _title(b, '待办', now);
    b.writeln(
        '> 共 ${todos.length} 条（未完成 ${pending.length} / 已完成 ${done.length}）');
    b.writeln();

    b.writeln('## 未完成');
    b.writeln();
    if (pending.isEmpty) {
      b.writeln('（无）');
      b.writeln();
    } else {
      for (final n in pending) {
        _todoItem(b, n, false);
      }
    }

    b.writeln('## 已完成');
    b.writeln();
    if (done.isEmpty) {
      b.writeln('（无）');
      b.writeln();
    } else {
      for (final n in done) {
        _todoItem(b, n, true);
      }
    }
    return b.toString();
  }

  static void _todoItem(StringBuffer b, Note n, bool done) {
    final lines = n.text.replaceAll('\r\n', '\n').split('\n');
    final first = lines.isEmpty ? '' : lines.first.trim();
    b.writeln('- [${done ? 'x' : ' '}] $first');
    for (var i = 1; i < lines.length; i++) {
      if (lines[i].trim().isEmpty) continue;
      b.writeln('  ${lines[i]}');
    }
    final created = _fmt(n.createdTime);
    final edited = _fmt(n.lastEditedTime);
    if (edited.isNotEmpty) {
      b.writeln('  - 最后编辑：$edited');
    } else if (created.isNotEmpty) {
      b.writeln('  - 创建时间：$created');
    }
    b.writeln();
  }

  static String _buildNotes(List<Note> notes, String now) {
    final pinned = notes.where((n) => n.cabId == 255).toList();
    final normal = notes.where((n) => n.cabId == 250).toList();
    final b = StringBuffer();
    _title(b, '笔记', now);
    b.writeln(
        '> 共 ${pinned.length + normal.length} 条（置顶 ${pinned.length} / 普通 ${normal.length}）');
    b.writeln();

    if (pinned.isNotEmpty) {
      b.writeln('## 置顶笔记');
      b.writeln();
      var i = 1;
      for (final n in pinned) {
        _noteItem(b, i++, n, '置顶');
      }
    }
    b.writeln('## 普通笔记');
    b.writeln();
    if (normal.isEmpty) {
      b.writeln('（无）');
      b.writeln();
    } else {
      var i = 1;
      for (final n in normal) {
        _noteItem(b, i++, n, '普通');
      }
    }
    return b.toString();
  }

  static String _buildDrafts(List<Note> notes, String now) {
    final drafts = notes.where((n) => n.cabId == 10).toList();
    final b = StringBuffer();
    _title(b, '草稿', now);
    b.writeln('> 共 ${drafts.length} 条');
    b.writeln();
    if (drafts.isEmpty) {
      b.writeln('（无）');
      b.writeln();
    } else {
      var i = 1;
      for (final n in drafts) {
        _noteItem(b, i++, n, '草稿');
      }
    }
    return b.toString();
  }

  static void _noteItem(StringBuffer b, int index, Note n, String tag) {
    final raw = n.text.replaceAll('\r\n', '\n').trim();
    final lines = raw.split('\n');
    final first = lines.first.trim();
    final title = first.isEmpty
        ? '（无标题）'
        : (first.length > 40 ? '${first.substring(0, 40)}…' : first);
    b.writeln('### $index. $title');
    b.writeln('- 分类：$tag');
    b.writeln('- 创建时间：${_fmt(n.createdTime)}');
    b.writeln('- 最后编辑：${_fmt(n.lastEditedTime)}');
    if (lines.length > 1) {
      final body = lines.sublist(1).join('\n').trim();
      if (body.isNotEmpty) {
        b.writeln();
        b.writeln(body);
      }
    }
    b.writeln();
    b.writeln('---');
    b.writeln();
  }

  static String _buildImages(List<Note> notes, String now) {
    final images = notes.where((n) => n.cabId == 8).toList();
    final b = StringBuffer();
    _title(b, '图片记录', now);
    b.writeln('> 共 ${images.length} 条');
    b.writeln();
    if (images.isEmpty) {
      b.writeln('（无）');
      b.writeln();
    } else {
      for (final n in images) {
        b.writeln('- ${n.text}（${_fmt(n.createdTime)}）');
      }
      b.writeln();
    }
    return b.toString();
  }

  static String _buildMarathons(List<dynamic> marathons, String now) {
    final extras = Get.find<RaceExtraController>();
    final b = StringBuffer();
    _title(b, '马拉松赛事', now);
    b.writeln('> 共 ${marathons.length} 场');
    b.writeln();
    if (marathons.isEmpty) {
      b.writeln('（无）');
      b.writeln();
    } else {
      for (var i = 0; i < marathons.length; i++) {
        final m = marathons[i];
        final extra = extras.effectiveExtra(m);
        b.writeln('### ${i + 1}. ${m.name}');
        b.writeln('- 比赛时间：${_fmt(m.time)}');
        if (extra.events.trim().isNotEmpty) {
          b.writeln('- 比赛类型：${extra.events}');
        }
        b.writeln('- 比赛状态：${extra.raceStatus}');
        _kv(b, '起点', m.start);
        _kv(b, '终点', m.finish);
        _kv(b, '酒店', m.hotel);
        _kv(b, '领物地点', m.packet);
        _kv(b, '参赛号', m.bibNumber);
        if (extra.lotteryDate.trim().isNotEmpty) {
          _kv(b, '抽签日期', extra.lotteryDate);
        }
        if (extra.lotteryTime.trim().isNotEmpty) {
          _kv(b, '抽签时间', extra.lotteryTime);
        }
        b.writeln();
      }
    }
    return b.toString();
  }

  static void _kv(StringBuffer b, String key, dynamic value) {
    final v = (value ?? '').toString().trim();
    if (v.isNotEmpty) {
      b.writeln('- $key：$v');
    }
  }

  static String _buildWeights(String now) {
    final health = Get.find<HealthController>();
    final b = StringBuffer();
    _title(b, '体重记录', now);
    b.writeln('> 共 ${health.weights.length} 条（单位：斤）');
    b.writeln();
    if (health.weights.isEmpty) {
      b.writeln('（无）');
      b.writeln();
    } else {
      b.writeln('| 日期 | 体重（斤） |');
      b.writeln('| --- | ---: |');
      for (final w in health.weights) {
        b.writeln('| ${_cell(w.date)} | ${_num(w.value)} |');
      }
      b.writeln();
    }
    return b.toString();
  }

  static String _buildExercises(String now) {
    final health = Get.find<HealthController>();
    final b = StringBuffer();
    _title(b, '锻炼记录', now);
    b.writeln('> 共 ${health.exercises.length} 条');
    b.writeln();
    if (health.exercises.isEmpty) {
      b.writeln('（无）');
      b.writeln();
    } else {
      b.writeln('| 日期 | 俯卧撑 | 仰卧起坐 | 深蹲 | 弯举 | 跑步(km) | 骑行(km) | 备注 |');
      b.writeln('| --- | ---: | ---: | ---: | ---: | ---: | ---: | --- |');
      for (final e in health.exercises) {
        b.writeln(
            '| ${_cell(e.date)} | ${e.pushups} | ${e.situps} | ${e.squats} | ${e.curl} | ${_num(e.run)} | ${_num(e.ride)} | ${_cell(e.note)} |');
      }
      b.writeln();
    }
    return b.toString();
  }

  static String _buildDiets(String now) {
    final health = Get.find<HealthController>();
    final b = StringBuffer();
    _title(b, '饮食记录', now);
    b.writeln('> 共 ${health.diets.length} 条（饱腹度 0-10）');
    b.writeln();
    if (health.diets.isEmpty) {
      b.writeln('（无）');
      b.writeln();
    } else {
      b.writeln('| 日期 | 早餐饱腹度 | 午餐饱腹度 | 晚餐饱腹度 | 备注 |');
      b.writeln('| --- | ---: | ---: | ---: | --- |');
      for (final d in health.diets) {
        b.writeln(
            '| ${_cell(d.date)} | ${d.breakfast} | ${d.lunch} | ${d.dinner} | ${_cell(d.note)} |');
      }
      b.writeln();
    }
    return b.toString();
  }

  static String _buildKit(String now) {
    final kit = Get.find<KitController>();
    final b = StringBuffer();
    _title(b, '参赛清单', now);
    b.writeln('> 共 ${kit.panels.length} 个分类、${kit.totalItems} 项');
    b.writeln();
    if (kit.panels.isEmpty) {
      b.writeln('（无）');
      b.writeln();
    } else {
      for (final p in kit.panels) {
        b.writeln('## ${p.title}');
        b.writeln();
        if (p.items.isEmpty) {
          b.writeln('（空）');
        } else {
          for (final it in p.items) {
            b.writeln('- [${it.checked ? 'x' : ' '}] ${it.name}');
          }
        }
        b.writeln();
      }
    }
    return b.toString();
  }

  static String _buildQuotes(String now) {
    final quotes = Get.find<QuoteController>().quotes;
    final b = StringBuffer();
    _title(b, '小西语录', now);
    b.writeln('> 共 ${quotes.length} 条');
    b.writeln();
    if (quotes.isEmpty) {
      b.writeln('（无）');
      b.writeln();
    } else {
      for (final q in quotes) {
        final text = q.text.replaceAll('\r\n', ' ').replaceAll('\n', ' ');
        b.writeln('- $text（${q.date}）');
      }
      b.writeln();
    }
    return b.toString();
  }

  static String _buildTimetable(String now) {
    final tt = Get.find<TimetableController>();
    final b = StringBuffer();
    _title(b, '课程表', now);
    b.writeln();

    b.writeln('## 节次时间');
    b.writeln();
    b.writeln('| 节次 | 时间 |');
    b.writeln('| --- | --- |');
    for (final p in tt.periods) {
      b.writeln('| ${_cell(p.label)} | ${_cell(p.time)} |');
    }
    b.writeln();

    b.writeln('## 课程安排');
    b.writeln();
    for (var d = 0; d < tt.days.length; d++) {
      b.writeln('### ${tt.days[d]}');
      b.writeln();
      final rows = <List<String>>[];
      for (var p = 0; p < tt.periods.length; p++) {
        final cell = tt.cellAt(p, d);
        if (cell == null || cell.isEmpty) continue;
        final period = tt.periods[p];
        rows.add([
          period.label,
          period.time,
          cell.cls.trim().isEmpty ? '-' : cell.cls.trim(),
          cell.loc.trim().isEmpty ? '-' : cell.loc.trim(),
          cell.teacher.trim().isEmpty ? '-' : cell.teacher.trim(),
        ]);
      }
      if (rows.isEmpty) {
        b.writeln('（无课程）');
        b.writeln();
        continue;
      }
      b.writeln('| 节次 | 时间 | 课程 | 地点 | 老师 |');
      b.writeln('| --- | --- | --- | --- | --- |');
      for (final r in rows) {
        b.writeln('| ${r.map(_cell).join(' | ')} |');
      }
      b.writeln();
    }
    return b.toString();
  }

  // ---------------- 格式化辅助 ----------------

  static void _title(StringBuffer b, String title, String now) {
    b.writeln('# $title');
    b.writeln();
    b.writeln('> 开笔记导出 · $now');
    b.writeln();
  }

  static String _cell(String s) {
    return s
        .replaceAll('|', r'\|')
        .replaceAll('\r\n', ' ')
        .replaceAll('\n', ' ');
  }

  static String _num(double v) {
    if (v == v.roundToDouble()) return v.toInt().toString();
    return v.toString();
  }

  static String _p2(int n) => n < 10 ? '0$n' : '$n';

  static String _fmt(DateTime? t) {
    if (t == null) return '';
    return '${t.year}-${_p2(t.month)}-${_p2(t.day)} ${_p2(t.hour)}:${_p2(t.minute)}';
  }
}
