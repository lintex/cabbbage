import 'package:cabbbage/models/kit_data.dart';
import 'package:cabbbage/services/cloud/cloud_sync_service.dart';
import 'package:cabbbage/tools/tools.dart';
import 'package:get/get.dart';
import 'package:get_storage/get_storage.dart';

/// 参赛清单状态管理：默认 6 分类种子，支持勾选、增删改、拖动排序（含跨分类）、恢复默认。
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
    notifyCloudLocalChanged();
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

  /// 展开 / 收起全部分类。
  void setAllPanelsExpanded(bool expanded) {
    var changed = false;
    for (final p in panels) {
      if (p.expanded != expanded) {
        p.expanded = expanded;
        changed = true;
      }
    }
    if (!changed) return;
    _commit(panels.toList());
  }

  /// 拖动分类排序：[insertSlot] 是移动前目标位置的插入槽位（0..panels.length）。
  /// 返回是否真的发生了顺序变化。
  bool movePanel(int fromIndex, int insertSlot) {
    if (fromIndex < 0 || fromIndex >= panels.length) return false;
    var slot = insertSlot.clamp(0, panels.length);
    if (slot == fromIndex || slot == fromIndex + 1) return false;
    final next = panels.toList();
    final moved = next.removeAt(fromIndex);
    if (slot > fromIndex) slot -= 1;
    slot = slot.clamp(0, next.length);
    next.insert(slot, moved);
    _commit(next);
    return true;
  }

  /// 拖动物品排序 / 跨分类移动。
  /// [insertSlot] 是移动前目标分类中的插入槽位（0..目标分类物品数）；
  /// 同分类内会先移除再对槽位做偏移修正。移动成功后目标分类自动展开。
  /// 返回是否真的发生了位置或所属分类变化。
  bool moveItemTo(int fromPanel, int fromItem, int toPanel, int insertSlot) {
    if (fromPanel < 0 || fromPanel >= panels.length) return false;
    if (toPanel < 0 || toPanel >= panels.length) return false;
    final next = panels.toList();
    final source = next[fromPanel];
    final target = next[toPanel];
    if (fromItem < 0 || fromItem >= source.items.length) return false;
    var slot = insertSlot.clamp(0, target.items.length);
    if (fromPanel == toPanel && (slot == fromItem || slot == fromItem + 1)) {
      return false;
    }
    final item = source.items.removeAt(fromItem);
    if (fromPanel == toPanel && slot > fromItem) slot -= 1;
    slot = slot.clamp(0, target.items.length);
    target.items.insert(slot, item);
    target.expanded = true;
    _commit(next);
    return true;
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
