import 'dart:async';

import 'package:cabbbage/components/my_input_field.dart';
import 'package:cabbbage/components/my_quote_footer.dart';
import 'package:cabbbage/controllers/kit_controller.dart';
import 'package:cabbbage/models/kit_data.dart';
import 'package:cabbbage/pages/checklistPage/checklist_style.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';

/// 参赛物品清单：支持勾选、增删改、分类 / 物品拖动排序与跨分类拖动、
/// 全部展开收起、全部取消、恢复默认。
class CheckListPage extends StatefulWidget {
  const CheckListPage({super.key});

  @override
  State<CheckListPage> createState() => _CheckListPageState();
}

enum _KitDragKind { panel, item }

/// 当前正在拖动的对象（保存对象引用，放下时再换算成最新下标）。
class _KitDragData {
  const _KitDragData.panel(this.panel)
      : kind = _KitDragKind.panel,
        item = null;

  const _KitDragData.item(this.panel, this.item) : kind = _KitDragKind.item;

  final _KitDragKind kind;
  final KitPanel panel;
  final KitItem? item;
}

/// 拖动落点。
class _KitDropTarget {
  const _KitDropTarget.panel(this.panelSlot)
      : itemPanel = null,
        itemSlot = 0,
        overHeader = false;

  const _KitDropTarget.item({
    required this.itemPanel,
    required this.itemSlot,
    required this.overHeader,
  }) : panelSlot = null;

  /// 分类拖动时的插入槽位（0..panels.length）。
  final int? panelSlot;

  /// 物品拖动时目标分类。
  final KitPanel? itemPanel;

  /// 物品拖动的插入槽位（0..目标分类物品数，按移动前的列表计算）。
  final int itemSlot;

  /// 是否落在目标分类标题区域（表示放到该分类末尾）。
  final bool overHeader;

  bool sameAs(_KitDropTarget? other) {
    if (other == null) return false;
    return panelSlot == other.panelSlot &&
        identical(itemPanel, other.itemPanel) &&
        itemSlot == other.itemSlot &&
        overHeader == other.overHeader;
  }
}

class _CheckListPageState extends State<CheckListPage> {
  final KitController c = Get.find<KitController>();
  bool _editing = false;

  final ScrollController _scrollController = ScrollController();
  final GlobalKey _stackKey = GlobalKey();
  final GlobalKey _viewportKey = GlobalKey();
  final Expando<GlobalKey> _panelKeys = Expando<GlobalKey>();
  final Expando<GlobalKey> _headerKeys = Expando<GlobalKey>();
  final Expando<GlobalKey> _itemKeys = Expando<GlobalKey>();

  _KitDragData? _drag;
  _KitDropTarget? _dropTarget;

  /// 插入指示线（相对 body 顶层 Stack 的坐标）。
  Rect? _dropIndicator;

  Offset _lastPointer = Offset.zero;
  Timer? _autoScrollTimer;
  Timer? _expandTimer;
  KitPanel? _expandPanel;
  Timer? _flashTimer;
  KitItem? _flashItem;

  @override
  void dispose() {
    _autoScrollTimer?.cancel();
    _expandTimer?.cancel();
    _flashTimer?.cancel();
    _scrollController.dispose();
    super.dispose();
  }

  // ============================================================
  // 拖动核心：统一用页面坐标命中测试 + Overlay 浮层卡片
  // ============================================================

  Offset _dragAnchor(
      Draggable<Object> draggable, BuildContext context, Offset position) {
    // Draggable 启动时会先调用锚点策略，这里顺便记录初始手指位置。
    _lastPointer = position;
    final data = draggable.data;
    if (data is _KitDragData && data.kind == _KitDragKind.item) {
      // 配合 Axis.vertical，浮层横向固定在内容区左边缘（26px），只跟随手指纵向移动；
      // 纵向让浮层悬在手指上方，避免挡住落点指示线。
      return Offset(position.dx - 26, 42);
    }
    // 分类浮层横向固定在卡片左边缘（18px）。
    return Offset(position.dx - 18, 44);
  }

  Widget _panelGhost(BuildContext context, KitPanel panel) {
    return KitPanelGhost(
      width: MediaQuery.sizeOf(context).width - 36,
      title: panel.title,
      checked: panel.checkedCount,
      total: panel.items.length,
    );
  }

  Widget _itemGhost(BuildContext context, KitItem item) {
    return KitItemGhost(
      width: MediaQuery.sizeOf(context).width - 52,
      name: item.name,
      checked: item.checked,
    );
  }

  Draggable<_KitDragData> _buildHandleDraggable({
    required _KitDragData data,
    required Widget feedback,
    required Widget child,
    required Widget childWhenDragging,
  }) {
    return Draggable<_KitDragData>(
      data: data,
      axis: Axis.vertical,
      dragAnchorStrategy: _dragAnchor,
      feedback: feedback,
      childWhenDragging: childWhenDragging,
      onDragStarted: () => _beginDrag(data),
      onDragUpdate: _handleDragUpdate,
      onDragEnd: _handleDragEnd,
      child: child,
    );
  }

  LongPressDraggable<_KitDragData> _buildLongPressDraggable({
    required _KitDragData data,
    required Widget feedback,
    required Widget child,
    required Widget childWhenDragging,
  }) {
    return LongPressDraggable<_KitDragData>(
      data: data,
      axis: Axis.vertical,
      delay: const Duration(milliseconds: 320),
      hapticFeedbackOnStart: false,
      dragAnchorStrategy: _dragAnchor,
      feedback: feedback,
      childWhenDragging: childWhenDragging,
      onDragStarted: () => _beginDrag(data),
      onDragUpdate: _handleDragUpdate,
      onDragEnd: _handleDragEnd,
      child: child,
    );
  }

  void _handleDragUpdate(DragUpdateDetails details) {
    _lastPointer = details.globalPosition;
    _updateDragTarget();
  }

  void _handleDragEnd(DraggableDetails details) {
    _finishDrag();
  }

  void _beginDrag(_KitDragData data) {
    if (_drag != null || !mounted) return;
    HapticFeedback.selectionClick();
    _flashTimer?.cancel();
    setState(() {
      _drag = data;
      _dropTarget = null;
      _dropIndicator = null;
      _flashItem = null;
    });
    _startAutoScroll();
    _updateDragTarget();
  }

  void _finishDrag() {
    final drag = _drag;
    if (drag == null) return;
    final drop = _dropTarget;
    _autoScrollTimer?.cancel();
    _autoScrollTimer = null;
    _cancelExpandTimer();
    _drag = null;
    _dropTarget = null;
    _dropIndicator = null;
    var moved = false;
    if (mounted && drop != null) {
      moved = _applyDrop(drag, drop);
    }
    if (moved) {
      HapticFeedback.lightImpact();
      if (drag.kind == _KitDragKind.item && drag.item != null) {
        _flashItem = drag.item;
        _flashTimer?.cancel();
        _flashTimer = Timer(const Duration(milliseconds: 1300), () {
          if (mounted) setState(() => _flashItem = null);
        });
      }
    }
    if (mounted) setState(() {});
  }

  bool _applyDrop(_KitDragData drag, _KitDropTarget drop) {
    final panels = c.panels;
    if (drag.kind == _KitDragKind.panel) {
      final from = panels.indexWhere((p) => identical(p, drag.panel));
      final slot = drop.panelSlot;
      if (from < 0 || slot == null) return false;
      return c.movePanel(from, slot);
    }
    final fromPanel = panels.indexWhere((p) => identical(p, drag.panel));
    final targetPanel = drop.itemPanel;
    if (fromPanel < 0 || targetPanel == null) return false;
    final fromItem =
        drag.panel.items.indexWhere((it) => identical(it, drag.item));
    if (fromItem < 0) return false;
    final toPanel = panels.indexWhere((p) => identical(p, targetPanel));
    if (toPanel < 0) return false;
    return c.moveItemTo(fromPanel, fromItem, toPanel, drop.itemSlot);
  }

  void _updateDragTarget() {
    final drag = _drag;
    if (drag == null || !mounted) return;
    var drop = _computeDropTarget(drag, _lastPointer);
    if (drop != null && _isNoopDrop(drag, drop)) drop = null;
    final indicator =
        drop == null ? null : _computeIndicator(drag, drop);
    _syncExpandTimer(drag, drop);
    final dropChanged =
        drop == null ? _dropTarget != null : !drop.sameAs(_dropTarget);
    final indicatorChanged = indicator != _dropIndicator;
    if (dropChanged || indicatorChanged) {
      setState(() {
        _dropTarget = drop;
        _dropIndicator = indicator;
      });
    }
  }

  bool _isNoopDrop(_KitDragData drag, _KitDropTarget drop) {
    final panels = c.panels;
    if (drag.kind == _KitDragKind.panel) {
      final from = panels.indexWhere((p) => identical(p, drag.panel));
      final slot = drop.panelSlot;
      if (from < 0 || slot == null) return true;
      return slot == from || slot == from + 1;
    }
    final target = drop.itemPanel;
    if (target == null) return true;
    final fromPanel = panels.indexWhere((p) => identical(p, drag.panel));
    final fromItem =
        drag.panel.items.indexWhere((it) => identical(it, drag.item));
    if (fromPanel < 0 || fromItem < 0) return true;
    if (identical(target, drag.panel)) {
      return drop.itemSlot == fromItem || drop.itemSlot == fromItem + 1;
    }
    return false;
  }

  _KitDropTarget? _computeDropTarget(_KitDragData drag, Offset pointer) {
    final viewport = _rectOfKey(_viewportKey);
    if (viewport == null) return null;
    if (pointer.dy < viewport.top - 8 || pointer.dy > viewport.bottom + 8) {
      return null;
    }
    final panels = c.panels;
    if (panels.isEmpty) return null;

    if (drag.kind == _KitDragKind.panel) {
      int? slot;
      var lastMounted = -1;
      for (var i = 0; i < panels.length; i++) {
        // 用分类标题中心判断前后位置：展开的大分类也不会因为卡片很高而难以越过。
        final rect = _headerRect(panels[i]) ?? _panelRect(panels[i]);
        if (rect == null) continue;
        lastMounted = i;
        if (pointer.dy < rect.center.dy) {
          slot = i;
          break;
        }
      }
      if (slot == null) {
        if (lastMounted < 0) return null;
        slot = lastMounted + 1;
      }
      return _KitDropTarget.panel(slot);
    }

    // 物品拖动：优先命中手指所在的分类卡片
    for (final panel in panels) {
      final card = _panelRect(panel);
      if (card == null) continue;
      if (pointer.dy >= card.top && pointer.dy <= card.bottom) {
        return _itemDropInPanel(panel, pointer.dy);
      }
    }

    // 落在卡片之间的间隙或页面边缘：取最近的可见分类
    KitPanel? nearest;
    Rect? nearestRect;
    var best = double.infinity;
    for (final panel in panels) {
      final rect = _panelRect(panel);
      if (rect == null) continue;
      final d = pointer.dy < rect.top
          ? rect.top - pointer.dy
          : (pointer.dy > rect.bottom ? pointer.dy - rect.bottom : 0.0);
      if (d < best) {
        best = d;
        nearest = panel;
        nearestRect = rect;
      }
    }
    if (nearest == null || nearestRect == null) return null;
    if (pointer.dy < nearestRect.top) {
      // 卡片上方间隙：放到该分类最前面
      return _KitDropTarget.item(
          itemPanel: nearest, itemSlot: 0, overHeader: true);
    }
    if (pointer.dy > nearestRect.bottom) {
      if (nearest.expanded) {
        return _KitDropTarget.item(
            itemPanel: nearest,
            itemSlot: nearest.items.length,
            overHeader: false);
      }
      return _KitDropTarget.item(
          itemPanel: nearest, itemSlot: 0, overHeader: true);
    }
    return _itemDropInPanel(nearest, pointer.dy);
  }

  _KitDropTarget _itemDropInPanel(KitPanel panel, double y) {
    final header = _headerRect(panel);
    final card = _panelRect(panel);
    final headerBottom = header?.bottom ?? ((card?.top ?? y) + 56);
    if (!panel.expanded || y <= headerBottom) {
      // 落在分类标题上：放到该分类最前面（收起时会先高亮，松手后自动展开）。
      return _KitDropTarget.item(
          itemPanel: panel, itemSlot: 0, overHeader: true);
    }
    var slot = panel.items.length;
    for (var i = 0; i < panel.items.length; i++) {
      final r = _itemRect(panel.items[i]);
      if (r == null) continue;
      if (y < r.center.dy) {
        slot = i;
        break;
      }
    }
    return _KitDropTarget.item(
        itemPanel: panel, itemSlot: slot, overHeader: false);
  }

  Rect? _computeIndicator(_KitDragData drag, _KitDropTarget drop) {
    final stackBox =
        _stackKey.currentContext?.findRenderObject() as RenderBox?;
    if (stackBox == null || !stackBox.hasSize) return null;
    final width = stackBox.size.width;
    Rect? global;

    if (drag.kind == _KitDragKind.panel) {
      final slot = drop.panelSlot;
      if (slot == null) return null;
      final panels = c.panels;
      double? y;
      if (slot >= panels.length) {
        final r = _lastPanelRect(panels);
        if (r == null) return null;
        y = r.bottom + 5;
      } else {
        final r = _panelRect(panels[slot]);
        if (r != null) {
          y = r.top - 5;
        } else {
          for (var i = slot + 1; i < panels.length; i++) {
            final rr = _panelRect(panels[i]);
            if (rr != null) {
              y = rr.top - 5;
              break;
            }
          }
          if (y == null) {
            for (var i = slot - 1; i >= 0; i--) {
              final rr = _panelRect(panels[i]);
              if (rr != null) {
                y = rr.bottom + 5;
                break;
              }
            }
          }
        }
      }
      if (y == null) return null;
      global = Rect.fromLTWH(24, y - 2, width - 48, 4);
    } else {
      final panel = drop.itemPanel;
      if (panel == null || drop.overHeader) return null;
      final card = _panelRect(panel);
      if (card == null) return null;
      final items = panel.items;
      if (items.isEmpty) return null;
      double? boundary;
      if (drop.itemSlot <= 0) {
        boundary = _firstItemRect(items)?.top;
      } else if (drop.itemSlot >= items.length) {
        boundary = _lastItemRect(items)?.bottom;
      } else {
        final targetRect = _itemRect(items[drop.itemSlot]);
        if (targetRect != null) {
          boundary = targetRect.top;
        } else {
          boundary = _lastItemRect(items.sublist(0, drop.itemSlot))?.bottom;
        }
      }
      if (boundary == null) return null;
      final lineWidth = card.width - 48;
      if (lineWidth <= 0) return null;
      global = Rect.fromLTWH(card.left + 24, boundary - 2, lineWidth, 4);
    }

    final localTopLeft = stackBox.globalToLocal(global.topLeft);
    return Rect.fromLTWH(
        localTopLeft.dx, localTopLeft.dy, global.width, global.height);
  }

  void _syncExpandTimer(_KitDragData drag, _KitDropTarget? drop) {
    final panel = (drag.kind == _KitDragKind.item &&
            drop != null &&
            drop.overHeader)
        ? drop.itemPanel
        : null;
    final need = panel != null && !panel.expanded;
    if (!need) {
      _cancelExpandTimer();
      return;
    }
    if (identical(_expandPanel, panel) && _expandTimer != null) return;
    _expandTimer?.cancel();
    _expandPanel = panel;
    _expandTimer = Timer(const Duration(milliseconds: 500), () {
      _expandTimer = null;
      if (!mounted || _drag == null) return;
      final p = _expandPanel;
      _expandPanel = null;
      if (p == null || p.expanded) return;
      final idx = c.panels.indexWhere((e) => identical(e, p));
      if (idx < 0) return;
      c.setPanelExpanded(idx, true);
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && _drag != null) _updateDragTarget();
      });
    });
  }

  void _cancelExpandTimer() {
    _expandTimer?.cancel();
    _expandTimer = null;
    _expandPanel = null;
  }

  void _startAutoScroll() {
    _autoScrollTimer?.cancel();
    _autoScrollTimer =
        Timer.periodic(const Duration(milliseconds: 16), (_) => _tickAutoScroll());
  }

  void _tickAutoScroll() {
    if (_drag == null || !mounted || !_scrollController.hasClients) return;
    final viewportBox =
        _viewportKey.currentContext?.findRenderObject() as RenderBox?;
    if (viewportBox == null || !viewportBox.hasSize) return;
    final top = viewportBox.localToGlobal(Offset.zero).dy;
    final height = viewportBox.size.height;
    final localY = _lastPointer.dy - top;
    const edge = 96.0;
    double dy = 0;
    if (localY < edge) {
      final ratio = ((edge - localY) / edge).clamp(0.0, 1.0);
      dy = -ratio * 9;
    } else if (localY > height - edge) {
      final ratio = ((localY - (height - edge)) / edge).clamp(0.0, 1.0);
      dy = ratio * 9;
    }
    if (dy.abs() < 0.2) return;
    final pos = _scrollController.position;
    final target = (pos.pixels + dy)
        .clamp(pos.minScrollExtent, pos.maxScrollExtent)
        .toDouble();
    if ((target - pos.pixels).abs() < 0.5) return;
    _scrollController.jumpTo(target);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && _drag != null) _updateDragTarget();
    });
  }

  // ============================================================
  // 几何测量
  // ============================================================

  Rect? _rectOfKey(GlobalKey? key) {
    final box = key?.currentContext?.findRenderObject() as RenderBox?;
    if (box == null || !box.attached || !box.hasSize) return null;
    final off = box.localToGlobal(Offset.zero);
    return Rect.fromLTWH(off.dx, off.dy, box.size.width, box.size.height);
  }

  Rect? _panelRect(KitPanel panel) => _rectOfKey(_panelKeys[panel]);
  Rect? _headerRect(KitPanel panel) => _rectOfKey(_headerKeys[panel]);
  Rect? _itemRect(KitItem item) => _rectOfKey(_itemKeys[item]);

  Rect? _lastPanelRect(List<KitPanel> panels) {
    for (final p in panels.reversed) {
      final r = _panelRect(p);
      if (r != null) return r;
    }
    return null;
  }

  Rect? _firstItemRect(List<KitItem> items) {
    for (final it in items) {
      final r = _itemRect(it);
      if (r != null) return r;
    }
    return null;
  }

  Rect? _lastItemRect(List<KitItem> items) {
    for (final it in items.reversed) {
      final r = _itemRect(it);
      if (r != null) return r;
    }
    return null;
  }

  // ============================================================
  // 弹窗：添加 / 编辑 / 删除 / 清空勾选 / 恢复默认
  // ============================================================

  ButtonStyle _dialogCancelStyle(BuildContext ctx) => TextButton.styleFrom(
        foregroundColor: kitSub(ctx),
        textStyle: const TextStyle(fontWeight: FontWeight.w600),
      );

  ButtonStyle _dialogConfirmStyle(BuildContext ctx, {bool danger = false}) =>
      TextButton.styleFrom(
        foregroundColor: danger ? kitDanger(ctx) : kitAccent(ctx),
        textStyle: const TextStyle(fontWeight: FontWeight.w700),
      );

  Future<void> _showAddItemDialog({int? presetPanel}) async {
    if (c.panels.isEmpty) c.resetDefault();
    final nameCtl = TextEditingController();
    var selectedPanel = presetPanel ?? 0;
    if (selectedPanel < 0 || selectedPanel >= c.panels.length) selectedPanel = 0;

    await showDialog<void>(
      context: context,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setLocalState) {
            final scheme = Theme.of(ctx).colorScheme;
            return AlertDialog(
              backgroundColor: kitCard(ctx),
              surfaceTintColor: Colors.transparent,
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(22)),
              titlePadding: const EdgeInsets.fromLTRB(22, 20, 22, 6),
              contentPadding: const EdgeInsets.fromLTRB(22, 8, 22, 4),
              actionsPadding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
              title: Text(
                '添加物品',
                style: TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w700,
                    color: kitInk(ctx)),
              ),
              content: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '添加到分类',
                    style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: kitSub(ctx)),
                  ),
                  const SizedBox(height: 6),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    decoration: BoxDecoration(
                      color: scheme.surface,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: scheme.outline, width: 1),
                    ),
                    child: DropdownButtonHideUnderline(
                      child: DropdownButton<int>(
                        value: selectedPanel,
                        isExpanded: true,
                        dropdownColor: kitCard(ctx),
                        borderRadius: BorderRadius.circular(12),
                        icon: Icon(Icons.expand_more_rounded,
                            color: kitSub(ctx)),
                        style: TextStyle(color: kitInk(ctx), fontSize: 14),
                        items: [
                          for (var i = 0; i < c.panels.length; i++)
                            DropdownMenuItem<int>(
                              value: i,
                              child: Text(
                                c.panels[i].title,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                        ],
                        onChanged: (v) {
                          if (v != null) setLocalState(() => selectedPanel = v);
                        },
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),
                  MyInputField(
                    controller: nameCtl,
                    hint: '物品名称，如：能量胶',
                    autofocus: true,
                  ),
                ],
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(ctx),
                  style: _dialogCancelStyle(ctx),
                  child: const Text('取消'),
                ),
                TextButton(
                  onPressed: () {
                    final text = nameCtl.text.trim();
                    if (text.isEmpty) {
                      Get.snackbar('提示', '请输入物品名称',
                          duration: const Duration(seconds: 1),
                          snackPosition: SnackPosition.BOTTOM);
                      return;
                    }
                    c.addItem(selectedPanel, text);
                    Navigator.pop(ctx);
                  },
                  style: _dialogConfirmStyle(ctx),
                  child: const Text('添加'),
                ),
              ],
            );
          },
        );
      },
    );
    nameCtl.dispose();
  }

  Future<void> _showEditItemDialog(int p, int i, KitItem item) async {
    final nameCtl = TextEditingController(text: item.name);
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: kitCard(ctx),
        surfaceTintColor: Colors.transparent,
        shape:
            RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
        titlePadding: const EdgeInsets.fromLTRB(22, 20, 22, 6),
        contentPadding: const EdgeInsets.fromLTRB(22, 8, 22, 4),
        actionsPadding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
        title: Text(
          '修改物品',
          style: TextStyle(
              fontSize: 17, fontWeight: FontWeight.w700, color: kitInk(ctx)),
        ),
        content: MyInputField(
          controller: nameCtl,
          hint: '物品名称',
          autofocus: true,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            style: _dialogCancelStyle(ctx),
            child: const Text('取消'),
          ),
          TextButton(
            onPressed: () {
              final text = nameCtl.text.trim();
              if (text.isEmpty) return;
              c.updateItem(p, i, text);
              Navigator.pop(ctx);
            },
            style: _dialogConfirmStyle(ctx),
            child: const Text('保存'),
          ),
        ],
      ),
    );
    nameCtl.dispose();
  }

  Future<void> _confirmDeleteItem(int p, int i, KitItem item) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: kitCard(ctx),
        surfaceTintColor: Colors.transparent,
        shape:
            RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
        titlePadding: const EdgeInsets.fromLTRB(22, 20, 22, 8),
        contentPadding: const EdgeInsets.fromLTRB(22, 0, 22, 4),
        actionsPadding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
        title: Text(
          '删除物品',
          style: TextStyle(
              fontSize: 17, fontWeight: FontWeight.w700, color: kitInk(ctx)),
        ),
        content: Text(
          '确定删除「${item.name}」吗？',
          style:
              TextStyle(fontSize: 14, height: 1.45, color: kitSub(ctx)),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              style: _dialogCancelStyle(ctx),
              child: const Text('取消')),
          TextButton(
              onPressed: () => Navigator.pop(ctx, true),
              style: _dialogConfirmStyle(ctx, danger: true),
              child: const Text('删除')),
        ],
      ),
    );
    if (ok == true) c.deleteItem(p, i);
  }

  Future<void> _confirmClearAll() async {
    final done = c.totalChecked;
    if (done == 0) {
      Get.snackbar('提示', '当前没有勾选的物品',
          duration: const Duration(seconds: 1),
          snackPosition: SnackPosition.BOTTOM);
      return;
    }
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: kitCard(ctx),
        surfaceTintColor: Colors.transparent,
        shape:
            RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
        titlePadding: const EdgeInsets.fromLTRB(22, 20, 22, 8),
        contentPadding: const EdgeInsets.fromLTRB(22, 0, 22, 4),
        actionsPadding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
        title: Text(
          '取消全部勾选',
          style: TextStyle(
              fontSize: 17, fontWeight: FontWeight.w700, color: kitInk(ctx)),
        ),
        content: Text(
          '将把已勾选的 $done 个物品全部恢复为未准备状态，确定吗？',
          style:
              TextStyle(fontSize: 14, height: 1.45, color: kitSub(ctx)),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              style: _dialogCancelStyle(ctx),
              child: const Text('取消')),
          TextButton(
              onPressed: () => Navigator.pop(ctx, true),
              style: _dialogConfirmStyle(ctx),
              child: const Text('确定')),
        ],
      ),
    );
    if (ok == true) c.clearAllChecked();
  }

  Future<void> _confirmReset() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: kitCard(ctx),
        surfaceTintColor: Colors.transparent,
        shape:
            RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
        titlePadding: const EdgeInsets.fromLTRB(22, 20, 22, 8),
        contentPadding: const EdgeInsets.fromLTRB(22, 0, 22, 4),
        actionsPadding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
        title: Text(
          '恢复默认清单',
          style: TextStyle(
              fontSize: 17, fontWeight: FontWeight.w700, color: kitInk(ctx)),
        ),
        content: Text(
          '将清空当前所有修改，恢复为系统默认清单，确定吗？',
          style:
              TextStyle(fontSize: 14, height: 1.45, color: kitSub(ctx)),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              style: _dialogCancelStyle(ctx),
              child: const Text('取消')),
          TextButton(
              onPressed: () => Navigator.pop(ctx, true),
              style: _dialogConfirmStyle(ctx, danger: true),
              child: const Text('恢复')),
        ],
      ),
    );
    if (ok == true) c.resetDefault();
  }

  // ============================================================
  // 页面构建
  // ============================================================

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: _buildAppBar(context),
      body: Obx(() {
        final panels = c.panels;
        final allExpanded =
            panels.isNotEmpty && panels.every((p) => p.expanded);
        return Stack(
          key: _stackKey,
          children: [
            Column(
              children: [
                _buildSummaryCard(context),
                _buildSectionToolbar(context, panels, allExpanded),
                Expanded(
                  child: SizedBox.expand(
                    key: _viewportKey,
                    child: ListView.builder(
                      controller: _scrollController,
                      padding: const EdgeInsets.only(top: 2, bottom: 36),
                      itemCount: panels.length + 1,
                      itemBuilder: (context, index) {
                        // 最后一项：随机语录，随列表一起滚动
                        if (index == panels.length) {
                          return const MyQuoteFooter();
                        }
                        final panel = panels[index];
                        return KeyedSubtree(
                          key: ObjectKey(panel),
                          child: _buildPanelCard(context, panel, index),
                        );
                      },
                    ),
                  ),
                ),
              ],
            ),
            if (_dropIndicator != null)
              Positioned(
                left: _dropIndicator!.left,
                top: _dropIndicator!.top,
                width: _dropIndicator!.width,
                height: _dropIndicator!.height,
                child: IgnorePointer(child: _buildDropLine(context)),
              ),
          ],
        );
      }),
    );
  }

  PreferredSizeWidget _buildAppBar(BuildContext context) {
    return AppBar(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      scrolledUnderElevation: 0,
      centerTitle: true,
      leading: IconButton(
        tooltip: '返回',
        icon: Icon(Icons.arrow_back_ios_new_rounded,
            size: 21, color: kitInk(context)),
        onPressed: () => Navigator.of(context).maybePop(),
      ),
      title: Text(
        '参赛清单',
        style: TextStyle(
            fontSize: 18, fontWeight: FontWeight.w700, color: kitInk(context)),
      ),
      actions: [
        Center(child: _buildEditPill(context)),
        const SizedBox(width: 4),
        Center(child: _buildAppBarAddButton(context)),
        const SizedBox(width: 14),
      ],
    );
  }

  Widget _buildEditPill(BuildContext context) {
    final fg = _editing ? kitOnAccent(context) : kitAccent(context);
    return Material(
      color: _editing ? kitAccent(context) : kitAccentSoft(context),
      shape: const StadiumBorder(),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => setState(() => _editing = !_editing),
        child: Container(
          height: 34,
          padding: const EdgeInsets.symmetric(horizontal: 12),
          alignment: Alignment.center,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(_editing ? Icons.check_rounded : Icons.edit_rounded,
                  size: 16, color: fg),
              const SizedBox(width: 4),
              Text(
                _editing ? '完成' : '编辑',
                style: TextStyle(
                    fontSize: 13, fontWeight: FontWeight.w700, color: fg),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildAppBarAddButton(BuildContext context) {
    return Tooltip(
      message: '添加物品',
      child: Material(
        color: kitCard(context),
        shape: CircleBorder(side: BorderSide(color: kitLine(context))),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () => _showAddItemDialog(),
          child: SizedBox(
            width: 38,
            height: 38,
            child: Icon(Icons.add_rounded, size: 22, color: kitInk(context)),
          ),
        ),
      ),
    );
  }

  Widget _buildSummaryCard(BuildContext context) {
    final total = c.totalItems;
    final done = c.totalChecked;
    final pct = total == 0 ? 0.0 : (done / total).clamp(0.0, 1.0);
    final allDone = total > 0 && done >= total;
    final percentText = '${(pct * 100).round()}%';
    final subtitle = total == 0
        ? '清单还是空的，点右上角 + 添加物品'
        : allDone
            ? '全部准备就绪，安心出发 🎉'
            : '还有 ${total - done} 项待准备，按自己的节奏来';
    return Container(
      margin: const EdgeInsets.fromLTRB(18, 8, 18, 4),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: kitLine(context), width: 1),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            Color.alphaBlend(
                kKitGreen.withOpacity(kitDark(context) ? 0.16 : 0.14),
                kitCard(context)),
            kitCard(context),
          ],
        ),
      ),
      child: Column(
        children: [
          Row(
            children: [
              SizedBox(
                width: 62,
                height: 62,
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    TweenAnimationBuilder<double>(
                      tween: Tween(begin: 0, end: pct),
                      duration: const Duration(milliseconds: 420),
                      curve: Curves.easeOutCubic,
                      builder: (context, value, _) {
                        return SizedBox(
                          width: 62,
                          height: 62,
                          child: CircularProgressIndicator(
                            value: value,
                            strokeWidth: 6,
                            strokeCap: StrokeCap.round,
                            backgroundColor: kitTrack(context),
                            valueColor: AlwaysStoppedAnimation<Color>(
                                allDone ? kKitGreen : kitAccent(context)),
                          ),
                        );
                      },
                    ),
                    Text(
                      percentText,
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w800,
                        color: kitInk(context),
                        height: 1.05,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.baseline,
                      textBaseline: TextBaseline.alphabetic,
                      children: [
                        Text(
                          '已准备 ',
                          style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w500,
                              color: kitSub(context)),
                        ),
                        Text(
                          '$done',
                          style: TextStyle(
                              fontSize: 22,
                              fontWeight: FontWeight.w800,
                              height: 1.1,
                              color:
                                  allDone ? kitAccent(context) : kitInk(context)),
                        ),
                        Text(
                          ' / $total',
                          style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                              color: kitSub(context)),
                        ),
                      ],
                    ),
                    const SizedBox(height: 5),
                    Text(
                      subtitle,
                      style: TextStyle(
                          fontSize: 12.5,
                          height: 1.35,
                          color: kitSub(context)),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: _SummaryAction(
                  icon: Icons.clear_all_rounded,
                  label: '全部取消',
                  enabled: done > 0,
                  onTap: _confirmClearAll,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _SummaryAction(
                  icon: Icons.restore_rounded,
                  label: '恢复默认',
                  onTap: _confirmReset,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildSectionToolbar(
      BuildContext context, List<KitPanel> panels, bool allExpanded) {
    final hint = _editing
        ? '拖动手柄调整顺序，物品可拖到其他分类'
        : '长按物品或分类拖动排序，物品可拖到其他分类';
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 12, 14, 2),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(
                '分类清单',
                style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w800,
                    color: kitInk(context)),
              ),
              const SizedBox(width: 8),
              Text(
                '${panels.length} 类 · ${c.totalItems} 项',
                style: TextStyle(fontSize: 12, color: kitSub(context)),
              ),
              const Spacer(),
              TextButton.icon(
                style: TextButton.styleFrom(
                  foregroundColor: kitAccent(context),
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  minimumSize: const Size(0, 32),
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  visualDensity: VisualDensity.compact,
                ),
                onPressed: panels.isEmpty
                    ? null
                    : () => c.setAllPanelsExpanded(!allExpanded),
                icon: Icon(
                    allExpanded
                        ? Icons.unfold_less_rounded
                        : Icons.unfold_more_rounded,
                    size: 17),
                label: Text(
                  allExpanded ? '全部收起' : '全部展开',
                  style: const TextStyle(
                      fontSize: 12.5, fontWeight: FontWeight.w600),
                ),
              ),
            ],
          ),
          Row(
            children: [
              Icon(
                  _editing
                      ? Icons.open_with_rounded
                      : Icons.touch_app_rounded,
                  size: 14,
                  color: kitSub(context)),
              const SizedBox(width: 5),
              Expanded(
                child: Text(
                  hint,
                  style: TextStyle(
                      fontSize: 11.5, height: 1.3, color: kitSub(context)),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildDropLine(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: kitAccent(context),
        borderRadius: BorderRadius.circular(99),
        boxShadow: [
          BoxShadow(
            color: kKitGreen.withOpacity(0.45),
            blurRadius: 6,
            spreadRadius: 1,
          ),
        ],
      ),
    );
  }

  Widget _buildPanelCard(
      BuildContext context, KitPanel panel, int panelIndex) {
    final target = _dropTarget;
    final isItemTarget =
        target != null && identical(target.itemPanel, panel);
    final overHeader = isItemTarget && target.overHeader;

    final panelData = _KitDragData.panel(panel);
    final panelGhost = _panelGhost(context, panel);

    Row headerBody() => Row(
          children: [
            Expanded(
              child: Text(
                panel.title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                    fontSize: 15.5,
                    fontWeight: FontWeight.w700,
                    color: kitInk(context)),
              ),
            ),
            const SizedBox(width: 8),
            KitCountChip(
                checked: panel.checkedCount, total: panel.items.length),
            const SizedBox(width: 2),
            AnimatedRotation(
              turns: panel.expanded ? 0.5 : 0.0,
              duration: const Duration(milliseconds: 180),
              curve: Curves.easeOut,
              child: Icon(Icons.expand_more_rounded,
                  size: 22, color: kitSub(context)),
            ),
          ],
        );

    Widget headerPadded(double opacity) => Padding(
          padding: const EdgeInsets.symmetric(vertical: 7),
          child: Opacity(opacity: opacity, child: headerBody()),
        );

    final headerDraggable = _buildLongPressDraggable(
      data: panelData,
      feedback: panelGhost,
      childWhenDragging: headerPadded(0.22),
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => c.togglePanel(panelIndex),
        child: headerPadded(1),
      ),
    );

    final handleChild = SizedBox(
      key: ValueKey('kit-panel-handle-${panel.id}'),
      width: 32,
      height: 40,
      child: Center(
        child: Icon(
          Icons.drag_indicator_rounded,
          size: 20,
          color: _editing
              ? kitAccent(context)
              : kitSub(context).withOpacity(0.75),
        ),
      ),
    );
    final handle = Semantics(
      label: '拖动${panel.title}分类排序',
      button: true,
      child: MouseRegion(
        cursor: SystemMouseCursors.grab,
        child: _buildHandleDraggable(
          data: panelData,
          feedback: panelGhost,
          childWhenDragging: Opacity(opacity: 0.25, child: handleChild),
          child: handleChild,
        ),
      ),
    );

    return Padding(
      padding: const EdgeInsets.fromLTRB(18, 6, 18, 6),
      child: AnimatedContainer(
        key: _panelKeys[panel] ??= GlobalKey(),
        duration: const Duration(milliseconds: 160),
        decoration: BoxDecoration(
          color: kitCard(context),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: isItemTarget
                ? kitAccent(context).withOpacity(0.85)
                : kitLine(context),
            width: 1.25,
          ),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              key: _headerKeys[panel] ??= GlobalKey(),
              padding: const EdgeInsets.fromLTRB(8, 7, 10, 7),
              decoration: BoxDecoration(
                color: overHeader
                    ? kitAccentSoft(context)
                    : Colors.transparent,
                borderRadius: BorderRadius.circular(18),
              ),
              child: Row(
                children: [
                  handle,
                  Expanded(child: headerDraggable),
                  const SizedBox(width: 2),
                  _buildAddButton(context, panelIndex),
                ],
              ),
            ),
            if (panel.expanded)
              _buildPanelBody(context, panel, panelIndex,
                  highlighted: isItemTarget && !overHeader),
          ],
        ),
      ),
    );
  }

  Widget _buildAddButton(BuildContext context, int panelIndex) {
    return Tooltip(
      message: '添加物品',
      child: Material(
        color: kitAccentSoft(context),
        shape: const CircleBorder(),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () => _showAddItemDialog(presetPanel: panelIndex),
          child: SizedBox(
            width: 32,
            height: 32,
            child: Icon(Icons.add_rounded,
                size: 20, color: kitAccent(context)),
          ),
        ),
      ),
    );
  }

  Widget _buildPanelBody(
      BuildContext context, KitPanel panel, int panelIndex,
      {required bool highlighted}) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(8, 0, 8, 8),
      child: Container(
        width: double.infinity,
        decoration: BoxDecoration(
          color: kitInset(context),
          borderRadius: BorderRadius.circular(14),
        ),
        child: panel.items.isEmpty
            ? _buildEmptyBody(context, panelIndex, highlighted)
            : Padding(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Column(
                  children: [
                    for (var i = 0; i < panel.items.length; i++)
                      _buildItemRow(
                          context, panel, panel.items[i], panelIndex, i),
                  ],
                ),
              ),
      ),
    );
  }

  Widget _buildEmptyBody(
      BuildContext context, int panelIndex, bool highlighted) {
    final color = highlighted ? kitAccent(context) : kitSub(context);
    return Material(
      color: highlighted ? kitAccentSoft(context) : Colors.transparent,
      borderRadius: BorderRadius.circular(13),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => _showAddItemDialog(presetPanel: panelIndex),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 14),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                  highlighted
                      ? Icons.download_done_rounded
                      : Icons.add_circle_outline_rounded,
                  size: 17,
                  color: color),
              const SizedBox(width: 6),
              Text(
                highlighted ? '松手放入此分类' : '暂无物品，点击添加',
                style: TextStyle(
                    fontSize: 12.5,
                    fontWeight:
                        highlighted ? FontWeight.w600 : FontWeight.w500,
                    color: color),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildItemRow(BuildContext context, KitPanel panel, KitItem item,
      int panelIndex, int itemIndex) {
    final flashing = _flashItem != null && identical(_flashItem, item);
    final itemData = _KitDragData.item(panel, item);
    final itemGhost = _itemGhost(context, item);

    Widget leftBody(double opacity) => Opacity(
          opacity: opacity,
          child: Row(
            children: [
              SizedBox(
                width: 38,
                height: 38,
                child: Checkbox(
                  value: item.checked,
                  onChanged: (_) => c.toggleItem(panelIndex, itemIndex),
                  activeColor: kKitGreen,
                  checkColor: const Color(0xFF1F2912),
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(6)),
                  side: BorderSide(
                      color: kitSub(context).withOpacity(0.6), width: 1.5),
                  materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  visualDensity: VisualDensity.compact,
                ),
              ),
              Expanded(
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () => c.toggleItem(panelIndex, itemIndex),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 9),
                    child: Text(
                      item.name,
                      style: TextStyle(
                        fontSize: 14.5,
                        height: 1.3,
                        fontWeight:
                            item.checked ? FontWeight.w400 : FontWeight.w500,
                        color:
                            item.checked ? kitSub(context) : kitInk(context),
                        decoration: item.checked
                            ? TextDecoration.lineThrough
                            : TextDecoration.none,
                        decorationColor: kitSub(context),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        );

    final leftDraggable = _buildLongPressDraggable(
      data: itemData,
      feedback: itemGhost,
      childWhenDragging: leftBody(0.18),
      child: leftBody(1),
    );

    final handleChild = SizedBox(
      key: ValueKey('kit-item-handle-${item.id}'),
      width: 28,
      height: 36,
      child: Center(
        child: Icon(Icons.drag_indicator_rounded,
            size: 20, color: kitAccent(context)),
      ),
    );

    return Container(
      key: _itemKeys[item] ??= GlobalKey(),
      padding: const EdgeInsets.symmetric(horizontal: 4),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 260),
        constraints: const BoxConstraints(minHeight: 42),
        decoration: BoxDecoration(
          color: flashing ? kitAccentSoft(context) : Colors.transparent,
          borderRadius: BorderRadius.circular(10),
        ),
        child: Row(
          children: [
            Expanded(child: leftDraggable),
            if (_editing) ...[
              _MiniIconButton(
                icon: Icons.edit_rounded,
                tooltip: '修改物品',
                color: kitSub(context),
                onTap: () => _showEditItemDialog(panelIndex, itemIndex, item),
              ),
              _MiniIconButton(
                icon: Icons.delete_outline_rounded,
                tooltip: '删除物品',
                color: kitDanger(context).withOpacity(0.9),
                onTap: () => _confirmDeleteItem(panelIndex, itemIndex, item),
              ),
              Semantics(
                label: '拖动${item.name}排序',
                button: true,
                child: MouseRegion(
                  cursor: SystemMouseCursors.grab,
                  child: _buildHandleDraggable(
                    data: itemData,
                    feedback: itemGhost,
                    childWhenDragging:
                        Opacity(opacity: 0.25, child: handleChild),
                    child: handleChild,
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// 概览卡里的次级操作按钮（全部取消 / 恢复默认）。
class _SummaryAction extends StatelessWidget {
  const _SummaryAction({
    required this.icon,
    required this.label,
    required this.onTap,
    this.enabled = true,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    final fg = enabled
        ? kitInk(context)
        : kitSub(context).withOpacity(0.45);
    final bg = kitDark(context)
        ? Colors.white.withOpacity(0.05)
        : Colors.white.withOpacity(0.62);
    return Material(
      color: bg,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: kitLine(context)),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: enabled ? onTap : null,
        child: SizedBox(
          height: 36,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, size: 16, color: fg),
              const SizedBox(width: 6),
              Text(
                label,
                style: TextStyle(
                    fontSize: 13, fontWeight: FontWeight.w600, color: fg),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// 列表中每行的小图标按钮（编辑 / 删除）。
class _MiniIconButton extends StatelessWidget {
  const _MiniIconButton({
    required this.icon,
    required this.tooltip,
    required this.color,
    required this.onTap,
  });

  final IconData icon;
  final String tooltip;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(8),
          onTap: onTap,
          child: SizedBox(
            width: 32,
            height: 36,
            child: Icon(icon, size: 18, color: color),
          ),
        ),
      ),
    );
  }
}