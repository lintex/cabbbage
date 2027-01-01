import 'package:cabbbage/models/drink_models.dart';
import 'package:cabbbage/services/cloud/cloud_sync_service.dart';
import 'package:get/get.dart';
import 'package:get_storage/get_storage.dart';

/// 喝酒记录控制器：本地 JSON 列表 + 已保存人名。
class DrinkController extends GetxController {
  final GetStorage _box = GetStorage();

  static const String _kRecords = 'drink_records';
  static const String _kSavedPeople = 'drink_people';

  final RxList<DrinkRecord> records = <DrinkRecord>[].obs;
  final RxList<String> savedPeople = <String>[].obs;

  @override
  void onInit() {
    super.onInit();
    _loadRecords();
    _loadSavedPeople();
  }

  /// 云端同步写回本地后刷新内存数据。
  void reload() {
    _loadRecords();
    _loadSavedPeople();
  }

  void _loadRecords() {
    final raw = _box.read(_kRecords);
    final list = <DrinkRecord>[];
    if (raw is List) {
      for (final e in raw) {
        if (e is Map) {
          final r = DrinkRecord.fromJson(Map<String, dynamic>.from(e));
          if (r.id.isNotEmpty && r.date.isNotEmpty) list.add(r);
        }
      }
    }
    list.sort(_compareRecords);
    records.assignAll(list);
  }

  void _loadSavedPeople() {
    final raw = _box.read(_kSavedPeople);
    final list = <String>[];
    if (raw is List) {
      for (final e in raw) {
        final s = e.toString().trim();
        if (s.isNotEmpty && !list.contains(s)) list.add(s);
      }
    }
    savedPeople.assignAll(list);
  }

  static int _compareRecords(DrinkRecord a, DrinkRecord b) {
    final c = a.date.compareTo(b.date);
    if (c != 0) return c;
    final t = a.time.compareTo(b.time);
    return t != 0 ? t : a.id.compareTo(b.id);
  }

  void _saveRecords() {
    records.sort(_compareRecords);
    _box.write(_kRecords, records.map((e) => e.toJson()).toList());
    notifyCloudLocalChanged();
  }

  void _saveSavedPeople() {
    _box.write(_kSavedPeople, savedPeople.toList());
  }

  /// 所有可选人名：已保存的人名 + 历史记录里出现过的人名。
  ///
  /// 主人家与跟谁喝共用这一份名单，并按出现次数从多到少排序
  /// （主人家、跟谁喝里每出现一次各计一次；次数相同保持原有先后顺序）。
  List<String> get allPeople {
    final order = <String>[];
    final counts = <String, int>{};
    void ensure(String raw) {
      final s = raw.trim();
      if (s.isEmpty || counts.containsKey(s)) return;
      order.add(s);
      counts[s] = 0;
    }

    for (final n in savedPeople) {
      ensure(n);
    }
    for (final r in records) {
      final hosts = <String>{};
      for (final n in r.hosts) {
        final s = n.trim();
        if (s.isNotEmpty && hosts.add(s)) {
          ensure(s);
          counts[s] = counts[s]! + 1;
        }
      }
      final companions = <String>{};
      for (final n in r.companions) {
        final s = n.trim();
        if (s.isNotEmpty && companions.add(s)) {
          ensure(s);
          counts[s] = counts[s]! + 1;
        }
      }
    }

    final index = <String, int>{
      for (var i = 0; i < order.length; i++) order[i]: i,
    };
    order.sort((a, b) {
      final c = counts[b]!.compareTo(counts[a]!);
      return c != 0 ? c : index[a]!.compareTo(index[b]!);
    });
    return order;
  }

  /// 把一个新人名加入共享人员名单（主人家、跟谁喝立即可见）。
  void addPerson(String raw) {
    final name = raw.trim();
    if (name.isEmpty || savedPeople.contains(name)) return;
    savedPeople.add(name);
    _saveSavedPeople();
    savedPeople.refresh();
  }

  List<DrinkRecord> recordsOn(String date) {
    final list = records.where((r) => r.date == date).toList();
    list.sort((a, b) {
      final t = b.time.compareTo(a.time);
      return t != 0 ? t : b.id.compareTo(a.id);
    });
    return list;
  }

  List<DrinkRecord> get recordsNewestFirst {
    final list = records.toList();
    list.sort((a, b) {
      final c = b.date.compareTo(a.date);
      if (c != 0) return c;
      final t = b.time.compareTo(a.time);
      return t != 0 ? t : b.id.compareTo(a.id);
    });
    return list;
  }

  void upsertRecord(DrinkRecord record) {
    final index = records.indexWhere((r) => r.id == record.id);
    if (index >= 0) {
      records[index] = record;
    } else {
      records.add(record);
    }
    // 主人家 / 跟谁喝里出现的人名自动保存，下次可直接搜索选择
    var peopleChanged = false;
    for (final name in <String>[...record.hosts, ...record.companions]) {
      final trimmed = name.trim();
      if (trimmed.isNotEmpty && !savedPeople.contains(trimmed)) {
        savedPeople.add(trimmed);
        peopleChanged = true;
      }
    }
    _saveRecords();
    if (peopleChanged) _saveSavedPeople();
    records.refresh();
    if (peopleChanged) savedPeople.refresh();
  }

  void deleteRecord(String id) {
    records.removeWhere((r) => r.id == id);
    _saveRecords();
  }
}