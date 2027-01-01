import 'package:cabbbage/components/my_drawer.dart';
import 'package:cabbbage/pages/dashboard_page.dart';
import 'package:cabbbage/pages/health_page.dart';
import 'package:cabbbage/pages/timeline_page.dart';
import 'package:flutter/material.dart';

/// 主页容器：仪表盘 / 日记 / 健康记录 三页横向滑动切换。
///
/// - 第 0、1 页由外层 PageView 直接跟手拖动；
/// - 第 2 页（健康记录）内部本身是 4 个可横向滑动的 Tab（TabBarView），
///   外层 PageView 在该页锁死横向手势，把手势让给健康页的 TabBarView；
/// - 当健康页停在第一个 Tab（锻炼）继续向右拖、溢出量累计达到阈值时，
///   由外层接管回退到日记页（边缘接管）。
/// - 三页共用外层 Scaffold 的抽屉，各页导航栏左侧菜单键都打开同一个抽屉。
class HomePagerPage extends StatefulWidget {
  const HomePagerPage({super.key});

  @override
  State<HomePagerPage> createState() => _HomePagerPageState();
}

class _HomePagerPageState extends State<HomePagerPage> {
  final GlobalKey<ScaffoldState> _scaffoldKey = GlobalKey<ScaffoldState>();
  final PageController _pageCtrl = PageController();

  /// 当前主页下标：0 仪表盘 / 1 日记 / 2 健康记录
  int _page = 0;

  /// 健康记录当前选中的 Tab 下标（0 锻炼 / 1 饮食 / 2 体重 / 3 日历）
  int _healthTab = 0;

  /// 健康记录第一个 Tab 上继续向右拖的累计溢出量
  double _backOverscroll = 0;

  /// 本次手势是否已触发回退，避免一次拖动连续触发
  bool _backTriggered = false;

  /// 溢出累计达到该距离即回退到日记页
  static const double _kEdgeSwitchDistance = 28;

  @override
  void dispose() {
    _pageCtrl.dispose();
    super.dispose();
  }

  void _openDrawer() => _scaffoldKey.currentState?.openDrawer();

  void _goToPage(int index) {
    if (!_pageCtrl.hasClients) return;
    final current = _pageCtrl.page;
    if (current != null && (current - index).abs() < 0.01) return;
    _pageCtrl.animateToPage(
      index,
      duration: const Duration(milliseconds: 260),
      curve: Curves.easeOutCubic,
    );
  }

  void _onPageChanged(int index) {
    setState(() {
      _page = index;
      _backOverscroll = 0;
      _backTriggered = false;
      // 健康页每次进入都从第一个 Tab（锻炼）开始
      if (index == 2) _healthTab = 0;
    });
  }

  /// 健康记录页内的横向滚动通知：
  /// 停在第一个 Tab 继续向右拖（overscroll < 0）累计达到阈值 → 回退到日记页。
  bool _onScrollNotification(ScrollNotification notification) {
    if (_page != 2) return false;
    if (notification.metrics.axis != Axis.horizontal) return false;
    if (notification is ScrollEndNotification) {
      _backOverscroll = 0;
      _backTriggered = false;
    } else if (notification is OverscrollNotification) {
      if (_healthTab == 0 && notification.overscroll < 0 && !_backTriggered) {
        _backOverscroll += -notification.overscroll;
        if (_backOverscroll >= _kEdgeSwitchDistance) {
          _backTriggered = true;
          _goToPage(1);
        }
      }
    }
    return false;
  }

  @override
  Widget build(BuildContext context) {
    // 键盘弹出（日记输入 / 健康记录数字输入）时锁住横向翻页，避免打字时误切页
    final keyboardVisible = MediaQuery.viewInsetsOf(context).bottom > 0;
    final lockOuter = _page == 2 || keyboardVisible;

    return PopScope(
      canPop: _page == 0,
      onPopInvokedWithResult: (didPop, _) {
        // 在日记 / 健康记录页按系统返回：先回到仪表盘，不退出 App
        if (!didPop && _page != 0) _goToPage(0);
      },
      child: Scaffold(
        key: _scaffoldKey,
        // 键盘避让交给各子页自己的 Scaffold 处理，外层不重复压缩
        resizeToAvoidBottomInset: false,
        drawer: const MyDrawer(),
        body: NotificationListener<ScrollNotification>(
          onNotification: _onScrollNotification,
          child: PageView(
            controller: _pageCtrl,
            physics: lockOuter ? const NeverScrollableScrollPhysics() : null,
            onPageChanged: _onPageChanged,
            children: [
              DashboardPage(embedded: true, onMenu: _openDrawer),
              TimelinePage(embedded: true, onMenu: _openDrawer),
              HealthPage(
                embedded: true,
                onMenu: _openDrawer,
                onTabChanged: (i) => _healthTab = i,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
