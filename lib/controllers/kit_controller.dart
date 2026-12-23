import 'package:cabbbage/models/kit_data.dart';
import 'package:cabbbage/tools/tools.dart';
import 'package:get/get.dart';
import 'package:get_storage/get_storage.dart';

/// 参赛清单状态管理：默认 6 分类种子，支持勾选、增删改、排序、恢复默认。
class KitController extends GetxController {
  final GetStorage _box = GetStorage();
  static const String _key = 'kit_panels';

  final RxList<KitPanel> panels = <KitPanel>[].obs;

  @override
  void onInit() {
    super.onInit();
    _load();
  }

  /// 重新从 GetStorage 读取（云端同步写回本地后调用；存储为空时会恢复默认种子）
  void reload() {
    _load();
  }

  void _load() {
    final raw = _box.read(_key);
    if (raw == null) {
      _applySeed();
      return;
    }
    final list = <KitPanel>[];
    if (raw is List) {
      for (final e in raw) {
        if (e is Map) {
          list.add(KitPanel.fromJson(Map<String, dynamic>.from(e)));
        }
      }
    }
    panels.assignAll(list);
  }

  void _applySeed() {
    final list = <KitPanel>[];
    for (final p in defaultKitSeedJson()) {
      final items = <KitItem>[];
      final rawItems = p['items'] as List;
      for (final name in rawItems) {
        items.add(KitItem(id: Tools.newId(), name: name.toString()));
      }
      list.add(KitPanel(
        id: Tools.newId(),
        title: (p['title'] ?? '').toString(),
        expanded: p['expanded'] == true,
        items: items,
      ));
    }
    panels.assignAll(list);
    _persist();
  }

  void _persist() {
    _box.write(_key, panels.map((e) => e.toJson()).toList());
  }

  void _commit(List<KitPanel> next) {
    panels.assignAll(next);
    _persist();
  }

  int get totalItems {
    var n = 0;
    for (final p in panels) {
      n += p.items.length;
    }
    return n;
  }

  int get totalChecked {
    var n = 0;
    for (final p in panels) {
      n += p.checkedCount;
    }
    return n;
  }

  void togglePanel(int index) {
    if (index < 0 || index >= panels.length) return;
    final next = panels.toList();
    next[index].expanded = !next[index].expanded;
    _commit(next);
  }

  void setPanelExpanded(int index, bool expanded) {
    if (index < 0 || index >= panels.length) return;
    final next = panels.toList();
    next[index].expanded = expanded;
    _commit(next);
  }

  void toggleItem(int panelIndex, int itemIndex) {
    if (panelIndex < 0 || panelIndex >= panels.length) return;
    final next = panels.toList();
    final panel = next[panelIndex];
    if (itemIndex < 0 || itemIndex >= panel.items.length) return;
    panel.items[itemIndex].checked = !panel.items[itemIndex].checked;
    _commit(next);
  }

  void addItem(int panelIndex, String name) {
    final text = name.trim();
    if (text.isEmpty) return;
    if (panelIndex < 0 || panelIndex >= panels.length) return;
    final next = panels.toList();
    next[panelIndex].expanded = true;
    next[panelIndex].items.add(KitItem(id: Tools.newId(), name: text));
    _commit(next);
  }

  void updateItem(int panelIndex, int itemIndex, String name) {
    final text = name.trim();
    if (text.isEmpty) return;
    if (panelIndex < 0 || panelIndex >= panels.length) return;
    final next = panels.toList();
    final panel = next[panelIndex];
    if (itemIndex < 0 || itemIndex >= panel.items.length) return;
    panel.items[itemIndex].name = text;
    _commit(next);
  }

  void deleteItem(int panelIndex, int itemIndex) {
    if (panelIndex < 0 || panelIndex >= panels.length) return;
    final next = panels.toList();
    final panel = next[panelIndex];
    if (itemIndex < 0 || itemIndex >= panel.items.length) return;
    panel.items.removeAt(itemIndex);
    _commit(next);
  }

  /// delta = -1 上移，+1 下移。
  void moveItem(int panelIndex, int itemIndex, int delta) {
    if (panelIndex < 0 || panelIndex >= panels.length) return;
    final next = panels.toList();
    final items = next[panelIndex].items;
    final target = itemIndex + delta;
    if (itemIndex < 0 || itemIndex >= items.length) return;
    if (target < 0 || target >= items.length) return;
    final tmp = items[itemIndex];
    items[itemIndex] = items[target];
    items[target] = tmp;
    _commit(next);
  }

  void clearAllChecked() {
    final next = panels.toList();
    for (final p in next) {
      for (final it in p.items) {
        it.checked = false;
      }
    }
    _commit(next);
  }

  void resetDefault() {
    _applySeed();
  }
}
