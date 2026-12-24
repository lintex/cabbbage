import 'dart:async';
import 'dart:convert';

import 'package:cabbbage/models/database.dart';
import 'package:cabbbage/models/marathon.dart';
import 'package:cabbbage/models/note.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:get/get.dart';

/// 桌面小组件桥接：
/// 1. 把仪表盘上「马拉松比赛助手 / 待办事项 / 随机笔记」三项的数据快照推送给
///    Android 原生（SharedPreferences），供三个 AppWidget 的 RemoteViews 渲染；
/// 2. 接收小组件点击带来的路由（/marathon、/todo、/note、/todo?add=1），
///    在 App 启动 / 回到前台 / Dashboard 就绪时跳转到对应页面。
///
/// 非 Android 平台没有对应原生实现，MethodChannel 抛 MissingPluginException，这里全部静默忽略。
class WidgetBridge {
  WidgetBridge._();

  static const MethodChannel _channel = MethodChannel('cabbbage/widget');

  /// 小组件能跳转的路由白名单（与三个桌面组件一一对应）。
  static const Set<String> _routes = {'/marathon', '/todo', '/note'};

  static bool _inited = false;
  static bool _consumingLaunch = false;
  static String? _deferredRoute;
  static Timer? _syncTimer;
  static Database? _lastDb;

  /// 在 main() 中、runApp 之前调用一次。
  static void init() {
    if (_inited) return;
    _inited = true;
    _channel.setMethodCallHandler((call) async {
      if (call.method == 'onRoute') {
        final route = call.arguments;
        if (route is String && route.isNotEmpty) {
          // 先取走原生侧暂存的路由，避免 App 回到前台时重复跳转
          try {
            await _channel.invokeMethod<String>('getLaunchRoute');
          } catch (_) {}
          _navigate(route);
        }
      }
      return null;
    });
    try {
      WidgetsBinding.instance.addObserver(_WidgetLifecycleObserver());
    } catch (_) {
      // 测试环境等没有 WidgetsBinding 的场景
    }
  }

  /// 数据变化后调用：合并 120ms 内多次触发，只向原生推送一次最新快照。
  static void sync(Database db) {
    _lastDb = db;
    _syncTimer?.cancel();
    _syncTimer = Timer(const Duration(milliseconds: 120), () {
      _flush(db);
    });
  }

  /// 立即推送当前快照（设置页「立即刷新」按钮用），返回原生是否处理成功。
  static Future<bool> syncNow() async {
    _syncTimer?.cancel();
    final db = _lastDb ??
        (Get.isRegistered<Database>() ? Get.find<Database>() : null);
    if (db == null) return false;
    return _flush(db);
  }

  /// 把原生侧暂存的启动路由取出来并跳转（Dashboard 首帧后也会调用一次）。
  static Future<void> consumeLaunchRoute() async {
    if (_consumingLaunch) return;
    _consumingLaunch = true;
    try {
      final route = await _channel.invokeMethod<String>('getLaunchRoute');
      if (route != null && route.isNotEmpty) _navigate(route);
    } catch (_) {
      // 非 Android 平台
    } finally {
      _consumingLaunch = false;
    }
  }

  /// Dashboard 首帧渲染完成后调用：处理冷启动带来的路由，以及首次运行留在欢迎页时暂存的路由。
  static Future<void> onDashboardReady() async {
    await consumeLaunchRoute();
    final deferred = _deferredRoute;
    if (deferred != null) {
      _deferredRoute = null;
      _navigate(deferred);
    }
  }

  static Future<bool> _flush(Database db) async {
    final payload = <String, dynamic>{
      'v': 1,
      'synced': true,
      'updatedAt': DateTime.now().millisecondsSinceEpoch,
      'marathons': db.stillMarathons
          .whereType<Marathon>()
          .where((m) => m.time != null)
          .map((m) => {
                'name': m.name,
                'time': m.time!.millisecondsSinceEpoch,
              })
          .toList(),
      'todos': db.lastTodos
          .whereType<Note>()
          .map((n) => {
                'text': n.text.replaceAll('\n', ' '),
                'done': n.cabId == 1,
              })
          .toList(),
      'notes': db.randomNotes
          .whereType<Note>()
          .map((n) => n.text.replaceAll(RegExp(r'\s+'), ' ').trim())
          .where((t) => t.isNotEmpty)
          .toList(),
    };
    try {
      await _channel.invokeMethod('updateWidgets', {'json': jsonEncode(payload)});
      return true;
    } catch (_) {
      // 非 Android 平台 / 原生通道不可用
      return false;
    }
  }

  static void _navigate(String route) {
    final base = route.split('?').first;
    if (!_routes.contains(base)) return;

    // 导航器尚未就绪，或还停留在首次运行欢迎页：先存起来，等 Dashboard 就绪后再跳
    NavigatorState? nav;
    try {
      nav = Get.key.currentState;
    } catch (_) {
      nav = null;
    }
    final current = Get.currentRoute;
    if (nav == null || current.isEmpty || current == '/' || current == '/welcome') {
      _deferredRoute = route;
      return;
    }

    if (current == route) return;
    if (current.split('?').first == base) {
      // 已经在目标页：带参数（如 /todo?add=1）时重建页面以触发对应动作，否则不重复压栈
      if (route.contains('?')) {
        Get.offNamed(route);
      }
      return;
    }
    Get.toNamed(route);
  }
}

class _WidgetLifecycleObserver with WidgetsBindingObserver {
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      WidgetBridge.consumeLaunchRoute();
      if (Get.isRegistered<Database>()) {
        WidgetBridge.sync(Get.find<Database>());
      }
    }
  }
}