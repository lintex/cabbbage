import 'package:flutter/material.dart';

/// 滚动列表触底自动加载：包在可滚动组件外层，滚动到距底部 [threshold] 像素内时
/// 调用 [onLoadMore]。是否还有下一页、防止重复请求由调用方（如 Database.loadMoreXxx）判断。
class MyAutoLoadMore extends StatelessWidget {
  const MyAutoLoadMore({
    super.key,
    required this.hasMore,
    required this.onLoadMore,
    required this.child,
    this.threshold = 240,
  });

  final bool hasMore;
  final VoidCallback onLoadMore;
  final Widget child;

  /// 距列表底部小于该像素值时触发加载（提前一点点加载，滚动更顺滑）。
  final double threshold;

  bool _onNotification(ScrollNotification notification) {
    if (!hasMore) return false;
    if (notification.metrics.axis != Axis.vertical) return false;
    if (notification.metrics.maxScrollExtent <= 0) return false;
    if (notification.metrics.pixels >=
        notification.metrics.maxScrollExtent - threshold) {
      onLoadMore();
    }
    // 不拦截通知，继续向上传递
    return false;
  }

  @override
  Widget build(BuildContext context) {
    return NotificationListener<ScrollNotification>(
      onNotification: _onNotification,
      child: child,
    );
  }
}