import 'package:cabbbage/components/my_drawer.dart';
import 'package:cabbbage/pages/dashboard_page.dart';
import 'package:cabbbage/pages/health_page.dart';
import 'package:cabbbage/pages/timeline_page.dart';
import 'package:flutter/material.dart';

/// 主页容器：仪表盘 / 日记 / 健康记录 三页横向滑动切换。
///
/// - 三页由外层 PageView 直接跟手拖动；
/// - 键盘弹出时锁住横向翻页，避免打字时误切页；
/// - 三页共用外层 Scaffold 的抽屉，各页导航栏左侧菜单键都打开同一个抽屉；
///   抽屉里的「仪表盘」会在容器内切回第 0 页（日记 / 健康记录页点击也能返回）。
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
    setState(() => _page = index);
  }

  @override
  Widget build(BuildContext context) {
    // 键盘弹出（日记输入 / 健康记录数字输入）时锁住横向翻页，避免打字时误切页
    final keyboardVisible = MediaQuery.viewInsetsOf(context).bottom > 0;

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
        drawer: MyDrawer(onShowDashboard: () => _goToPage(0)),
        body: PageView(
          controller: _pageCtrl,
          physics:
              keyboardVisible ? const NeverScrollableScrollPhysics() : null,
          onPageChanged: _onPageChanged,
          children: [
            DashboardPage(embedded: true, onMenu: _openDrawer),
            TimelinePage(embedded: true, onMenu: _openDrawer),
            HealthPage(embedded: true, onMenu: _openDrawer),
          ],
        ),
      ),
    );
  }
}
