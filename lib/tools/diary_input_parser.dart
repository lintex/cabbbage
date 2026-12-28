/// 日记输入解析：支持在每行开头用 `HH:mm` 指定该条日记的添加时间。
///
/// 规则：
/// - 以时间格式（如 `08:30`、`8:30`，兼容中文冒号 `8：30`）开头的行，视为一条新日记，
///   时间之后的内容为该条日记正文；后续不带时间前缀的行并入当前这条日记的正文。
/// - 第一条时间行之前没有时间的文本，使用 [fallback] 作为添加时间，单独成一条。
/// - 整段内容都没有时间前缀时，全部内容作为一条使用 [fallback] 时间的日记。
class DiaryDraft {
  const DiaryDraft({required this.time, required this.text});

  final DateTime time;
  final String text;
}

/// 行首时间前缀：1~2 位小时 + 冒号（英文/中文）+ 两位分钟；
/// 后面不能是数字，也不能是「冒号+数字」（避免把 12:01:30 当成时间前缀）；
/// 时间后允许跟空格或一个分隔冒号，再接正文。
final RegExp _lineTimePrefix = RegExp(
  r'^[ \t]*(\d{1,2})[ \t]*[:：][ \t]*(\d{2})(?!\d)(?![:：]\d)[ \t]*(?:[:：][ \t]*)?(.*)$',
);

List<DiaryDraft> parseDiaryDrafts(String raw, DateTime fallback) {
  final day = DateTime(fallback.year, fallback.month, fallback.day);
  final lines = raw.split(RegExp(r'\r\n|\r|\n'));

  final drafts = <DiaryDraft>[];
  final leadingLines = <String>[];
  DateTime? currentTime;
  var currentLines = <String>[];

  void flushCurrent() {
    if (currentTime != null) {
      final text = currentLines.join('\n').trim();
      if (text.isNotEmpty) {
        drafts.add(DiaryDraft(time: currentTime!, text: text));
      }
    }
    currentTime = null;
    currentLines = <String>[];
  }

  void flushLeading() {
    final text = leadingLines.join('\n').trim();
    if (text.isNotEmpty) {
      drafts.add(DiaryDraft(time: fallback, text: text));
    }
    leadingLines.clear();
  }

  for (final line in lines) {
    final match = _lineTimePrefix.firstMatch(line);
    if (match != null) {
      final hour = int.parse(match.group(1)!);
      final minute = int.parse(match.group(2)!);
      if (hour <= 23 && minute <= 59) {
        flushLeading();
        flushCurrent();
        currentTime =
            DateTime(day.year, day.month, day.day, hour, minute);
        currentLines = [match.group(3) ?? ''];
        continue;
      }
    }
    if (currentTime != null) {
      currentLines.add(line);
    } else {
      leadingLines.add(line);
    }
  }
  flushLeading();
  flushCurrent();

  return drafts;
}