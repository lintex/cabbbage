/// App 首次进入时写入本机的「内置默认数据」（示例笔记 + 示例赛事）。
///
/// 欢迎页写入、云同步去重、重复种子清理都以这里为准，避免多处各写一份导致内容不一致。
library;

class SeedMarathon {
  final String name;
  final DateTime time;
  final String start;
  final String finish;

  SeedMarathon(this.name, this.time, this.start, this.finish);
}

class SeedData {
  SeedData._();

  /// 欢迎页首次进入时写入的示例笔记（普通笔记 cabId = 250）
  static const List<String> noteTexts = [
    '人生就是场体验，请尽兴点！把烦心事都丢掉，腾出地方来装鲜花，夜光，银河，星光和你爱的人。',
    '教育之道无他，唯爱和榜样而已。真正觉醒的家庭，只改变自己，不改变孩子。',
    '谁终将声震人间，必长久深自缄默。谁终将点燃闪电，必长久如云漂泊。',
  ];

  /// 欢迎页首次进入时写入的示例赛事
  static final List<SeedMarathon> marathons = [
    SeedMarathon('2024北京马拉松', DateTime(2024, 10, 27, 7, 30), '天安门广场', '鸟巢'),
    SeedMarathon('2024上海马拉松', DateTime(2024, 12, 1, 7, 30), '', ''),
    SeedMarathon('2024广州马拉松', DateTime(2024, 12, 8, 7, 30), '', ''),
  ];

  /// 文本是否为内置示例笔记
  static bool isSeedNote(String text) => noteTexts.contains(text.trim());

  /// 是否为内置示例赛事（名称 + 开赛时间一致）
  static bool isSeedMarathon({required String name, required DateTime? time}) {
    for (final m in marathons) {
      if (m.name == name && m.time == time) return true;
    }
    return false;
  }
}