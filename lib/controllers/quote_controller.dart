import 'dart:math';

import 'package:cabbbage/tools/tools.dart';
import 'package:get/get.dart';
import 'package:get_storage/get_storage.dart';

class QuoteRecord {
  final String id;
  final String text;
  final String date;

  QuoteRecord({required this.id, required this.text, required this.date});

  factory QuoteRecord.fromJson(Map<String, dynamic> json) {
    return QuoteRecord(
      id: (json['id'] ?? '').toString(),
      text: (json['text'] ?? '').toString(),
      date: (json['date'] ?? '').toString(),
    );
  }

  Map<String, dynamic> toJson() => {'id': id, 'text': text, 'date': date};
}

/// 小西语录：本地增删 + 为首页/底部提供随机一条。
class QuoteController extends GetxController {
  final GetStorage _box = GetStorage();
  static const String _key = 'quotes_list';

  final RxList<QuoteRecord> quotes = <QuoteRecord>[].obs;

  static const List<String> _defaultQuotes = [
    '多看大自然，少与人纠缠。',
    '慢慢来，比较快。',
    '跑步，是和自己和解的过程。',
    '再菜也要用心卷。',
    '人生就是场体验，请尽兴点！',
  ];

  @override
  void onInit() {
    super.onInit();
    _load();
  }

  /// 重新从 GetStorage 读取（云端同步写回本地后调用）
  void reload() {
    _load();
  }

  void _load() {
    final raw = _box.read(_key);
    if (raw == null) {
      final seeded = <QuoteRecord>[];
      for (final t in _defaultQuotes) {
        seeded.add(QuoteRecord(
            id: Tools.newId(), text: t, date: Tools.dateStr(0)));
      }
      quotes.assignAll(seeded);
      _persist();
      return;
    }
    final list = <QuoteRecord>[];
    if (raw is List) {
      for (final e in raw) {
        if (e is Map) {
          final r = QuoteRecord.fromJson(Map<String, dynamic>.from(e));
          if (r.text.isNotEmpty) list.add(r);
        }
      }
    }
    quotes.assignAll(list);
  }

  void _persist() {
    _box.write(_key, quotes.map((e) => e.toJson()).toList());
  }

  void add(String text) {
    final t = text.trim();
    if (t.isEmpty) return;
    final next = <QuoteRecord>[
      QuoteRecord(id: Tools.newId(), text: t, date: Tools.dateStr(0)),
      ...quotes,
    ];
    quotes.assignAll(next);
    _persist();
  }

  void delete(String id) {
    final next = quotes.where((e) => e.id != id).toList();
    quotes.assignAll(next);
    _persist();
  }

  /// 随机取一条语录；空列表返回空串。
  String get randomQuote {
    if (quotes.isEmpty) return '';
    final idx = Random().nextInt(quotes.length);
    return quotes[idx].text;
  }
}
