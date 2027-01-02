import 'dart:convert';

import 'package:cabbbage/services/cloud/cloud_sync_service.dart';
import 'package:cabbbage/theme/app_colors.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:get_storage/get_storage.dart';

/// 一个可配置的页面入口（抽屉栏 / 全部功能共用同一份注册表）。
class AppPageEntry {
  const AppPageEntry({
    required this.id,
    required this.title,
    required this.icon,
    required this.accent,
    required this.route,
    this.defaultInDrawer = false,
  });

  final String id;
  final String title;
  final IconData icon;
  final AppAccent accent;
  final String route;

  /// 首次安装时抽屉栏是否默认显示该页面
  final bool defaultInDrawer;
}

/// 全部页面注册表：顺序即抽屉栏的默认顺序。
///
/// 以后新增页面只要在这里加一条（并在 routes.dart 注册路由），
/// 抽屉栏、全部功能、自定义菜单页会自动包含它。
const List<AppPageEntry> kAppPages = [
  AppPageEntry(
    id: 'dashboard',
    title: '仪表盘',
    icon: Icons.space_dashboard_outlined,
    accent: kAccentGreen,
    route: '/dashboard',
    defaultInDrawer: true,
  ),
  AppPageEntry(
    id: 'timeline',
    title: '日记',
    icon: Icons.insights_outlined,
    accent: kAccentBlue,
    route: '/timeline',
    defaultInDrawer: true,
  ),
  AppPageEntry(
    id: 'note',
    title: '笔记',
    icon: CupertinoIcons.doc_text,
    accent: kAccentPurple,
    route: '/note',
    defaultInDrawer: true,
  ),
  AppPageEntry(
    id: 'todo',
    title: '待办',
    icon: Icons.check_box_outlined,
    accent: kAccentBlue,
    route: '/todo',
    defaultInDrawer: true,
  ),
  AppPageEntry(
    id: 'health',
    title: '健康记录',
    icon: Icons.monitor_heart_outlined,
    accent: kAccentGreen,
    route: '/health',
    defaultInDrawer: true,
  ),
  AppPageEntry(
    id: 'sexlife',
    title: '性生活记录',
    icon: Icons.favorite_outline_rounded,
    accent: kAccentPink,
    route: '/sexlife',
    defaultInDrawer: true,
  ),
  AppPageEntry(
    id: 'drink',
    title: '喝酒记录',
    icon: Icons.local_bar_outlined,
    accent: kAccentAmber,
    route: '/drink',
    defaultInDrawer: true,
  ),
  AppPageEntry(
    id: 'marathon',
    title: '比赛助手',
    icon: Icons.run_circle_outlined,
    accent: kAccentOrange,
    route: '/marathon',
    defaultInDrawer: true,
  ),
  AppPageEntry(
    id: 'raceRecords',
    title: '参赛记录',
    icon: Icons.emoji_events_outlined,
    accent: kAccentOrange,
    route: '/raceRecords',
    defaultInDrawer: true,
  ),
  AppPageEntry(
    id: 'refereeRecords',
    title: '执裁记录',
    icon: Icons.gavel_rounded,
    accent: kAccentPurple,
    route: '/refereeRecords',
  ),
  AppPageEntry(
    id: 'pace',
    title: '配速工具',
    icon: Icons.speed_rounded,
    accent: kAccentGreen,
    route: '/pace',
  ),
  AppPageEntry(
    id: 'rank',
    title: '田协等级',
    icon: Icons.military_tech_outlined,
    accent: kAccentAmber,
    route: '/rank',
  ),
  AppPageEntry(
    id: 'checklist',
    title: '参赛清单',
    icon: Icons.checklist_rounded,
    accent: kAccentGreen,
    route: '/checklist',
  ),
  AppPageEntry(
    id: 'timetable',
    title: '课程表',
    icon: Icons.calendar_month_outlined,
    accent: kAccentGreen,
    route: '/timeTable',
  ),
  AppPageEntry(
    id: 'ruler',
    title: '尺子',
    icon: Icons.straighten_rounded,
    accent: kAccentGrey,
    route: '/ruler',
  ),
  AppPageEntry(
    id: 'cloud',
    title: '云端同步',
    icon: Icons.cloud_outlined,
    accent: kAccentBlue,
    route: '/cloud',
  ),
  AppPageEntry(
    id: 'manage',
    title: '管理',
    icon: Icons.manage_accounts_outlined,
    accent: kAccentGrey,
    route: '/manage',
  ),
  AppPageEntry(
    id: 'about',
    title: '关于',
    icon: Icons.info_outline_rounded,
    accent: kAccentGrey,
    route: '/about',
  ),
  AppPageEntry(
    id: 'settings',
    title: '设置',
    icon: CupertinoIcons.gear_alt,
    accent: kAccentGrey,
    route: '/settings',
    defaultInDrawer: true,
  ),
];

/// 抽屉栏里一个页面的配置：是否显示 + 排序（顺序由列表下标决定）。
class DrawerItemConfig {
  const DrawerItemConfig({required this.id, required this.visible});

  final String id;
  final bool visible;

  DrawerItemConfig copyWith({bool? visible}) =>
      DrawerItemConfig(id: id, visible: visible ?? this.visible);
}

/// 「全部功能」里的一个自定义分组。
class PageGroup {
  const PageGroup({required this.id, required this.name, required this.pageIds});

  final String id;
  final String name;
  final List<String> pageIds;

  PageGroup copyWith({String? name, List<String>? pageIds}) => PageGroup(
        id: id,
        name: name ?? this.name,
        pageIds: pageIds ?? this.pageIds,
      );
}

/// 「全部功能」默认分组：沿用原来的两组入口，并把其余页面归到「更多」。
const List<PageGroup> kDefaultPageGroups = [
  PageGroup(
    id: 'g_records',
    name: '记录与效率',
    pageIds: [
      'todo',
      'note',
      'timeline',
      'health',
      'sexlife',
      'drink',
      'checklist',
      'manage',
    ],
  ),
  PageGroup(
    id: 'g_running',
    name: '跑步工具',
    pageIds: [
      'marathon',
      'raceRecords',
      'refereeRecords',
      'pace',
      'rank',
      'timetable',
      'ruler',
    ],
  ),
  PageGroup(
    id: 'g_more',
    name: '更多',
    pageIds: ['dashboard', 'cloud', 'about', 'settings'],
  ),
];

/// 抽屉栏与「全部功能」的自定义配置（GetStorage JSON 字符串，随云端同步）。
class PageMenuController extends GetxController {
  final GetStorage _box = GetStorage();
  static const String storageKey = 'page_menu_v1';

  /// 抽屉栏全部页面（含被隐藏的），列表顺序即抽屉展示顺序
  final RxList<DrawerItemConfig> drawerItems = <DrawerItemConfig>[].obs;

  /// 「全部功能」的分组与组内顺序；每个页面有且仅属于一个分组
  final RxList<PageGroup> groups = <PageGroup>[].obs;

  @override
  void onInit() {
    super.onInit();
    _load();
  }

  /// 重新从 GetStorage 读取（云端同步写回本地后调用）
  void reload() => _load();

  AppPageEntry? entryById(String id) {
    for (final page in kAppPages) {
      if (page.id == id) return page;
    }
    return null;
  }

  /// 抽屉栏实际展示的页面（按自定义顺序，只取已显示的）
  List<AppPageEntry> get drawerPages {
    final out = <AppPageEntry>[];
    for (final item in drawerItems) {
      if (!item.visible) continue;
      final entry = entryById(item.id);
      if (entry != null) out.add(entry);
    }
    return out;
  }

  PageGroup? groupById(String groupId) {
    for (final g in groups) {
      if (g.id == groupId) return g;
    }
    return null;
  }

  /// 页面当前所在分组的名称
  String groupNameOf(String pageId) {
    for (final g in groups) {
      if (g.pageIds.contains(pageId)) return g.name;
    }
    return '';
  }

  // ------------------------------------------------------------ 读取 / 兜底

  void _load() {
    List<DrawerItemConfig>? storedDrawer;
    List<PageGroup>? storedGroups;
    final raw = _box.read(storageKey);
    if (raw is String && raw.isNotEmpty) {
      try {
        final data = jsonDecode(raw);
        if (data is Map) {
          final drawerRaw = data['drawer'];
          if (drawerRaw is List) {
            storedDrawer = <DrawerItemConfig>[];
            for (final e in drawerRaw) {
              if (e is Map && e['id'] != null) {
                storedDrawer.add(DrawerItemConfig(
                  id: e['id'].toString(),
                  visible: e['visible'] == true,
                ));
              }
            }
          }
          final groupsRaw = data['groups'];
          if (groupsRaw is List) {
            storedGroups = <PageGroup>[];
            for (final e in groupsRaw) {
              if (e is! Map) continue;
              final id = (e['id'] ?? '').toString();
              final name = (e['name'] ?? '').toString().trim();
              if (id.isEmpty || name.isEmpty) continue;
              final pages = <String>[];
              final pagesRaw = e['pages'];
              if (pagesRaw is List) {
                for (final p in pagesRaw) {
                  if (p != null) pages.add(p.toString());
                }
              }
              storedGroups.add(PageGroup(id: id, name: name, pageIds: pages));
            }
          }
        }
      } catch (_) {
        // 存储内容损坏时退回默认配置
      }
    }
    drawerItems.assignAll(_normalizeDrawer(storedDrawer));
    groups.assignAll(_normalizeGroups(storedGroups));
  }

  /// 与注册表对齐：丢弃不存在的页面、去重，新页面按默认显示状态追加在末尾。
  List<DrawerItemConfig> _normalizeDrawer(List<DrawerItemConfig>? stored) {
    final out = <DrawerItemConfig>[];
    final seen = <String>{};
    if (stored != null) {
      for (final item in stored) {
        if (entryById(item.id) == null || !seen.add(item.id)) continue;
        out.add(item);
      }
    }
    for (final page in kAppPages) {
      if (seen.contains(page.id)) continue;
      out.add(DrawerItemConfig(id: page.id, visible: page.defaultInDrawer));
    }
    return out;
  }

  /// 与注册表对齐：每个页面有且仅属于一个分组；
  /// 存储里没有的新页面追加到「更多」分组（没有该分组则新建一个）。
  List<PageGroup> _normalizeGroups(List<PageGroup>? stored) {
    List<PageGroup> defaults() => [
          for (final g in kDefaultPageGroups)
            PageGroup(id: g.id, name: g.name, pageIds: List<String>.of(g.pageIds)),
        ];

    if (stored == null || stored.isEmpty) return defaults();

    final assigned = <String>{};
    final groupIds = <String>{};
    final out = <PageGroup>[];
    for (final g in stored) {
      if (!groupIds.add(g.id)) continue;
      final ids = <String>[];
      for (final id in g.pageIds) {
        if (entryById(id) == null || !assigned.add(id)) continue;
        ids.add(id);
      }
      out.add(PageGroup(id: g.id, name: g.name, pageIds: ids));
    }
    if (out.isEmpty) return defaults();

    final remaining = <String>[
      for (final page in kAppPages)
        if (!assigned.contains(page.id)) page.id,
    ];
    if (remaining.isNotEmpty) {
      final moreIndex =
          out.indexWhere((g) => g.id == 'g_more' || g.name == '更多');
      if (moreIndex >= 0) {
        out[moreIndex] =
            out[moreIndex].copyWith(pageIds: [...out[moreIndex].pageIds, ...remaining]);
      } else {
        out.add(PageGroup(id: 'g_more', name: '更多', pageIds: remaining));
      }
    }
    return out;
  }

  void _persist() {
    final data = {
      'drawer': [
        for (final item in drawerItems) {'id': item.id, 'visible': item.visible}
      ],
      'groups': [
        for (final g in groups) {'id': g.id, 'name': g.name, 'pages': g.pageIds}
      ],
    };
    _box.write(storageKey, jsonEncode(data));
    notifyCloudLocalChanged();
  }

  // ------------------------------------------------------------ 抽屉栏

  void setDrawerVisible(String id, bool visible) {
    final index = drawerItems.indexWhere((e) => e.id == id);
    if (index < 0 || drawerItems[index].visible == visible) return;
    final next = drawerItems.toList();
    next[index] = next[index].copyWith(visible: visible);
    drawerItems.assignAll(next);
    _persist();
  }

  /// ReorderableListView.onReorderItem 语义：newIndex 为移除后的最终位置
  void reorderDrawer(int oldIndex, int newIndex) {
    final next = drawerItems.toList();
    if (oldIndex < 0 || oldIndex >= next.length) return;
    if (newIndex < 0 || newIndex >= next.length) return;
    if (oldIndex == newIndex) return;
    final item = next.removeAt(oldIndex);
    next.insert(newIndex, item);
    drawerItems.assignAll(next);
    _persist();
  }

  // ------------------------------------------------------------ 全部功能分组

  String addGroup(String name) {
    final trimmed = name.trim();
    if (trimmed.isEmpty) return '';
    var id = 'g_${DateTime.now().microsecondsSinceEpoch}';
    while (groups.any((g) => g.id == id)) {
      id = '${id}_1';
    }
    groups.add(PageGroup(id: id, name: trimmed, pageIds: const []));
    _persist();
    return id;
  }

  void renameGroup(String groupId, String name) {
    final trimmed = name.trim();
    if (trimmed.isEmpty) return;
    final index = groups.indexWhere((g) => g.id == groupId);
    if (index < 0) return;
    final next = groups.toList();
    next[index] = next[index].copyWith(name: trimmed);
    groups.assignAll(next);
    _persist();
  }

  /// ReorderableListView.onReorderItem 语义：newIndex 为移除后的最终位置
  void reorderGroups(int oldIndex, int newIndex) {
    final next = groups.toList();
    if (oldIndex < 0 || oldIndex >= next.length) return;
    if (newIndex < 0 || newIndex >= next.length) return;
    if (oldIndex == newIndex) return;
    final item = next.removeAt(oldIndex);
    next.insert(newIndex, item);
    groups.assignAll(next);
    _persist();
  }

  /// ReorderableListView.onReorderItem 语义：newIndex 为移除后的最终位置
  void reorderPagesInGroup(String groupId, int oldIndex, int newIndex) {
    final index = groups.indexWhere((g) => g.id == groupId);
    if (index < 0) return;
    final ids = groups[index].pageIds.toList();
    if (oldIndex < 0 || oldIndex >= ids.length) return;
    if (newIndex < 0 || newIndex >= ids.length) return;
    if (oldIndex == newIndex) return;
    final pageId = ids.removeAt(oldIndex);
    ids.insert(newIndex, pageId);
    final next = groups.toList();
    next[index] = groups[index].copyWith(pageIds: ids);
    groups.assignAll(next);
    _persist();
  }

  /// 把页面移到目标分组末尾（从原分组移除；每个页面始终只属于一个分组）
  void movePageToGroup(String pageId, String targetGroupId) {
    final target = groups.indexWhere((g) => g.id == targetGroupId);
    if (target < 0 || entryById(pageId) == null) return;
    if (groups[target].pageIds.contains(pageId)) return;
    final next = <PageGroup>[];
    for (final g in groups) {
      if (g.id == targetGroupId) {
        next.add(g.copyWith(pageIds: [...g.pageIds, pageId]));
      } else if (g.pageIds.contains(pageId)) {
        next.add(g.copyWith(
          pageIds: [
            for (final id in g.pageIds)
              if (id != pageId) id,
          ],
        ));
      } else {
        next.add(g);
      }
    }
    groups.assignAll(next);
    _persist();
  }

  /// 删除分组：组内页面并入剩下的第一个分组（至少保留一个分组）
  void deleteGroup(String groupId) {
    if (groups.length <= 1) return;
    final index = groups.indexWhere((g) => g.id == groupId);
    if (index < 0) return;
    final removed = groups[index];
    final next = groups.toList();
    next.removeAt(index);
    if (removed.pageIds.isNotEmpty) {
      next[0] = next[0].copyWith(pageIds: [...next[0].pageIds, ...removed.pageIds]);
    }
    groups.assignAll(next);
    _persist();
  }

  void resetDefaults() {
    drawerItems.assignAll(_normalizeDrawer(null));
    groups.assignAll(_normalizeGroups(null));
    _persist();
  }
}