import 'package:isar/isar.dart';

part "note.g.dart"; // dart run build_runner build

@collection
class Note {
  Id id = Isar.autoIncrement;
  late String text;
  @Index()
  DateTime? createdTime = DateTime.now();
  @Index()
  DateTime? lastEditedTime = DateTime.now();
  @Index()
  byte cabId = 0; // note分类
  bool isLiked = false; // 是否标记为「喜欢」
  // Isar 按属性名排序分配存储 id：用 z_ 前缀让新增字段排在 text 之后，避免已有字段 id 错位导致旧数据读坏
  @Name('z_images')
  List<String> images = []; // 图片附件（本机绝对路径，按添加顺序）
}
