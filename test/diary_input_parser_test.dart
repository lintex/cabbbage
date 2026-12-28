import 'package:cabbbage/tools/diary_input_parser.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final fallback = DateTime(2026, 12, 28, 12, 1);

  test('没有时间前缀：整段内容使用默认时间', () {
    final drafts = parseDiaryDrafts('今天跑了 10 公里\n感觉不错', fallback);
    expect(drafts.length, 1);
    expect(drafts.first.time, fallback);
    expect(drafts.first.text, '今天跑了 10 公里\n感觉不错');
  });

  test('开头是时间格式：识别为添加时间，后面为正文', () {
    final drafts = parseDiaryDrafts('08:30 吃早饭', fallback);
    expect(drafts.length, 1);
    expect(drafts.first.time, DateTime(2026, 12, 28, 8, 30));
    expect(drafts.first.text, '吃早饭');
  });

  test('多行多个时间：每行开头识别为一条日记', () {
    final drafts = parseDiaryDrafts(
      '08:30 吃早饭\n10:00 跑步 5 公里\n19：45 晚饭',
      fallback,
    );
    expect(drafts.length, 3);
    expect(drafts[0].time, DateTime(2026, 12, 28, 8, 30));
    expect(drafts[0].text, '吃早饭');
    expect(drafts[1].time, DateTime(2026, 12, 28, 10, 0));
    expect(drafts[1].text, '跑步 5 公里');
    expect(drafts[2].time, DateTime(2026, 12, 28, 19, 45));
    expect(drafts[2].text, '晚饭');
  });

  test('时间下方不带时间前缀的行并入该条日记正文', () {
    final drafts = parseDiaryDrafts(
      '08:30 吃早饭\n豆浆油条\n10:00 跑步\n配速 5 分',
      fallback,
    );
    expect(drafts.length, 2);
    expect(drafts[0].text, '吃早饭\n豆浆油条');
    expect(drafts[1].text, '跑步\n配速 5 分');
  });

  test('第一条时间之前无时间的内容使用默认时间', () {
    final drafts = parseDiaryDrafts('先写一句\n09:05 后续记录', fallback);
    expect(drafts.length, 2);
    expect(drafts[0].time, fallback);
    expect(drafts[0].text, '先写一句');
    expect(drafts[1].time, DateTime(2026, 12, 28, 9, 5));
    expect(drafts[1].text, '后续记录');
  });

  test('支持一位小时与无空格写法', () {
    final drafts = parseDiaryDrafts('8:05起床\n9:30: 开会', fallback);
    expect(drafts.length, 2);
    expect(drafts[0].time, DateTime(2026, 12, 28, 8, 5));
    expect(drafts[0].text, '起床');
    expect(drafts[1].time, DateTime(2026, 12, 28, 9, 30));
    expect(drafts[1].text, '开会');
  });

  test('非法时间或带秒的时间不作为时间前缀', () {
    final drafts = parseDiaryDrafts('25:00 不是时间\n12:01:30 也不是', fallback);
    expect(drafts.length, 1);
    expect(drafts.first.time, fallback);
    expect(drafts.first.text, '25:00 不是时间\n12:01:30 也不是');
  });

  test('只有空白或只有时间行时返回空列表', () {
    expect(parseDiaryDrafts('   \n  ', fallback), isEmpty);
    expect(parseDiaryDrafts('08:30', fallback), isEmpty);
  });
}