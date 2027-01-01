import 'package:cabbbage/models/drink_models.dart';
import 'package:cabbbage/models/health_models.dart';
import 'package:cabbbage/models/kit_data.dart';
import 'package:cabbbage/models/marathon.dart';
import 'package:cabbbage/models/note.dart';
import 'package:cabbbage/models/race_extra.dart';
import 'package:cabbbage/models/race_record.dart';
import 'package:cabbbage/models/sex_life_models.dart';
import 'package:cabbbage/models/timetable_models.dart';
import 'package:cabbbage/services/app_search_service.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('搜索基础工具', () {
    test('searchTokens 拆分去重并小写', () {
      expect(searchTokens('  襄阳  马拉松 襄阳 '), ['襄阳', '马拉松']);
      expect(searchTokens('   '), isEmpty);
    });

    test('containsAllSearchTokens 多关键词为且关系', () {
      const hay = '2026襄阳马拉松完赛记录';
      expect(containsAllSearchTokens(hay, searchTokens('襄阳 马拉松')), isTrue);
      expect(containsAllSearchTokens(hay, searchTokens('襄阳 越野')), isFalse);
      expect(containsAllSearchTokens(hay, const []), isFalse);
    });

    test('searchSnippet 截取关键词上下文', () {
      final text = '${'前' * 40}关键词${'后' * 40}';
      final snippet = searchSnippet(text, '关键词', radius: 5);
      expect(snippet.contains('关键词'), isTrue);
      expect(snippet.startsWith('…'), isTrue);
      expect(snippet.endsWith('…'), isTrue);
      expect(snippet.length, lessThan(30));
    });

    test('searchSnippet 无命中时返回截断文本', () {
      expect(searchSnippet('短文本', '不存在'), '短文本');
      expect(searchSnippet('', '任意'), '');
      final long = '字' * 100;
      expect(searchSnippet(long, '不存在').endsWith('…'), isTrue);
    });

    test('splitSearchHighlights 忽略大小写并高亮多个关键词', () {
      final segments = splitSearchHighlights('Flutter 笔记 flutter 测试', 'flutter 测试');
      final highlighted = segments
          .where((s) => s.highlighted)
          .map((s) => s.text.toLowerCase())
          .toList();
      expect(highlighted, ['flutter', 'flutter', '测试']);
      expect(segments.map((s) => s.text).join(), 'Flutter 笔记 flutter 测试');
    });
  });

  group('笔记搜索', () {
    Note note(int id, int cabId, String text,
        {DateTime? created, bool liked = false}) {
      return Note()
        ..id = id
        ..cabId = cabId
        ..text = text
        ..isLiked = liked
        ..createdTime = created
        ..lastEditedTime = created;
    }

    test('filterNotesForSearch 只保留笔记类型并排除图片笔记', () {
      final notes = [
        note(1, 250, '襄阳马拉松训练笔记'),
        note(2, 10, '今天襄阳天气不错'), // 日记
        note(3, 0, '买襄阳特产'), // 待办
        note(4, 255, '置顶的襄阳笔记'),
        note(5, 8, '/path/襄阳照片.png'), // 图片笔记
      ];
      final result = filterNotesForSearch(notes, '襄阳', onlyNoteTypes: true);
      expect(result.map((e) => e.id).toList(), [4, 1]);
    });

    test('filterNotesForSearch 支持匹配日期', () {
      final notes = [
        note(1, 250, '无关键词', created: DateTime(2026, 12, 29, 10)),
      ];
      expect(filterNotesForSearch(notes, '2026-12-29'), hasLength(1));
      expect(filterNotesForSearch(notes, '2026-12-30'), isEmpty);
    });

    test('buildNoteSearchResults 区分笔记 / 日记 / 待办并生成跳转参数', () {
      final notes = [
        note(1, 250, '襄阳马拉松备赛计划', created: DateTime(2026, 12, 1, 8)),
        note(2, 255, '襄阳置顶笔记', created: DateTime(2026, 12, 2, 8)),
        note(3, 10, '襄阳日记内容', created: DateTime(2026, 12, 3, 8)),
        note(4, 0, '襄阳待办事项', created: DateTime(2026, 12, 4, 8)),
      ];
      final results = buildNoteSearchResults(notes, '襄阳');
      expect(results.map((r) => r.kind).toList(), [
        AppSearchKind.note,
        AppSearchKind.note,
        AppSearchKind.diary,
        AppSearchKind.todo,
      ]);
      final noteResult = results.firstWhere((r) => r.title == '襄阳置顶笔记');
      expect(noteResult.route, '/noteDetail');
      expect(noteResult.arguments, 2);
      final diary = results.firstWhere((r) => r.kind == AppSearchKind.diary);
      expect(diary.route, '/timeline');
      expect(diary.arguments, '2026-12-03');
      final todo = results.firstWhere((r) => r.kind == AppSearchKind.todo);
      expect(todo.route, '/todo');
      expect((todo.arguments as Note).id, 4);
    });

    test('buildNoteSearchResults 标题命中排在内容命中之前', () {
      final notes = [
        note(1, 250, '今天的事情\n去襄阳跑步', created: DateTime(2026, 12, 2)),
        note(2, 250, '襄阳 的标题\n无关内容', created: DateTime(2026, 12, 1)),
      ];
      final results = buildNoteSearchResults(notes, '襄阳');
      results.sort((a, b) {
        final r = a.rank.compareTo(b.rank);
        if (r != 0) return r;
        return (b.sortTime?.millisecondsSinceEpoch ?? 0)
            .compareTo(a.sortTime?.millisecondsSinceEpoch ?? 0);
      });
      expect(results.first.title, '襄阳 的标题');
      expect(results.first.rank, 0);
      expect(results.last.title, '今天的事情');
      expect(results.last.rank, 1);
      expect(results.last.snippet.contains('襄阳'), isTrue);
    });
  });

  group('比赛数据搜索', () {
    test('buildRaceRecordResults 搜索城市与备注并跳转详情', () {
      final records = [
        RaceRecord(
          id: 'r1',
          no: 12,
          name: '襄阳马拉松',
          date: '2025-10-19',
          event: '全马',
          city: '襄阳',
          province: '湖北',
          note: '赛道平坦',
          shoes: '飞影PB',
          raceTypes: const ['A1'],
        ),
        RaceRecord(
          id: 'r2',
          no: 13,
          name: '武汉马拉松',
          date: '2026-04-12',
          event: '全马',
          city: '武汉',
        ),
      ];
      final results = buildRaceRecordResults(records, '襄阳');
      expect(results, hasLength(1));
      expect(results.first.title, '第12场 襄阳马拉松');
      expect(results.first.route, '/raceDetail');
      expect(results.first.arguments, {'recordId': 'r1'});
      expect(buildRaceRecordResults(records, '飞影'), hasLength(1));
      expect(buildRaceRecordResults(records, '武汉'), hasLength(1));
    });

    test('buildMarathonResults 结合扩展状态与类型搜索', () {
      final m = Marathon()
        ..id = 7
        ..name = '2027 鹿门山登山赛'
        ..time = DateTime(2027, 3, 21, 8)
        ..isChosen = 1;
      final extras = <int, RaceExtra>{
        7: RaceExtra(events: '越野赛', raceStatus: '已中签'),
      };
      final results = buildMarathonResults([m], extras, '越野');
      expect(results, hasLength(1));
      expect(results.first.kind, AppSearchKind.marathon);
      expect(results.first.route, '/raceDetail');
      expect(results.first.arguments, {'marathonId': 7});
      expect(results.first.snippet.contains('已中签'), isTrue);
      expect(buildMarathonResults([m], extras, '未报名'), isEmpty);
    });
  });

  group('健康 / 生活记录搜索', () {
    test('buildHealthResults 返回对应 Tab 参数', () {
      final weights = [
        WeightRecord(date: '2026-12-28', value: 142.5),
      ];
      final exercises = [
        ExerciseRecord(
            date: '2026-12-28', run: 10, pushups: 50, note: '襄阳江边慢跑'),
      ];
      final diets = [
        DietRecord(
            date: '2026-12-28',
            breakfast: 6,
            lunch: 8,
            dinner: 7,
            breakfastFood: '牛肉面'),
      ];
      final w = buildHealthResults(weights, exercises, diets, '142.5');
      expect(w.single.kind, AppSearchKind.weight);
      expect(w.single.route, '/health');
      expect(w.single.arguments, 0);
      final e = buildHealthResults(weights, exercises, diets, '江边');
      expect(e.single.kind, AppSearchKind.exercise);
      expect(e.single.arguments, 1);
      expect(e.single.title.contains('跑10km'), isTrue);
      final d = buildHealthResults(weights, exercises, diets, '牛肉面');
      expect(d.single.kind, AppSearchKind.diet);
      expect(d.single.arguments, 2);
    });

    test('buildSexLifeResults 搜索方式与月经日期', () {
      final records = [
        SexRecord(
            id: 's1',
            time: '2026-12-20T22:30',
            methods: const ['戴套'],
            hardness: 4,
            pleasure: 5),
      ];
      final periods = [
        PeriodRecord(id: 'p1', startDate: '2026-12-01', endDate: '2026-12-05'),
      ];
      final sex = buildSexLifeResults(records, periods, '戴套');
      expect(sex.single.kind, AppSearchKind.sexRecord);
      expect(sex.single.route, '/sexlife');
      expect(sex.single.arguments, '2026-12-20');
      final period = buildSexLifeResults(records, periods, '月经');
      expect(period.single.kind, AppSearchKind.periodRecord);
      expect(period.single.arguments, '2026-12-01');
      expect(period.single.snippet, '5 天');
    });

    test('buildDrinkResults 搜索同行人与备注', () {
      final records = [
        DrinkRecord(
          id: 'd1',
          date: '2026-12-25',
          hosts: const ['张三'],
          companions: const ['李四', '王五'],
          place: '襄阳古城',
          baijiuLiang: 3,
          baijiuBrand: '白云边',
          beerBottles: 2,
          note: '聚会很开心',
        ),
      ];
      final r = buildDrinkResults(records, '李四');
      expect(r, hasLength(1));
      expect(r.single.kind, AppSearchKind.drinkRecord);
      expect(r.single.route, '/drink');
      expect(r.single.arguments, '2026-12-25');
      expect(buildDrinkResults(records, '开心'), hasLength(1));
      expect(buildDrinkResults(records, '不存在的'), isEmpty);
    });
  });

  group('清单与课程表搜索', () {
    test('buildChecklistResults 搜索物品名与分组名', () {
      final panels = [
        KitPanel(id: 'p1', title: '必带物品', items: [
          KitItem(id: 'i1', name: '身份证'),
          KitItem(id: 'i2', name: '跑鞋', checked: true),
        ]),
      ];
      final r = buildChecklistResults(panels, '跑鞋');
      expect(r, hasLength(1));
      expect(r.single.route, '/checklist');
      expect(r.single.meta, '已勾选');
      expect(buildChecklistResults(panels, '必带'), hasLength(2));
    });

    test('buildTimetableResults 解析格子 key 并搜索老师 / 地点', () {
      final periods = [
        TimetablePeriod(label: '1', time: '08:00-08:45'),
        TimetablePeriod(label: '2', time: '08:55-09:40'),
      ];
      final cells = <String, TimetableCell>{
        '0_0': TimetableCell(cls: '数学', loc: '101教室', teacher: '张老师'),
        '1_2': TimetableCell(cls: '', loc: '', teacher: ''), // 空格子
      };
      final r = buildTimetableResults(periods, cells, '张老师');
      expect(r, hasLength(1));
      expect(r.single.kind, AppSearchKind.timetableCell);
      expect(r.single.route, '/timeTable');
      expect(r.single.title, '数学');
      expect(r.single.meta, '周一 第1节');
      expect(buildTimetableResults(periods, cells, '周三'), isEmpty);
    });
  });
}