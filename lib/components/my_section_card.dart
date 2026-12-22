import 'package:flutter/material.dart';

/// 统一的内容卡片容器（圆角 + 主题 primary 背景 + 标准外边距）。
class MySectionCard extends StatelessWidget {
  const MySectionCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(16),
    this.margin = const EdgeInsets.fromLTRB(18, 12, 18, 0),
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final EdgeInsetsGeometry margin;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      margin: margin,
      padding: padding,
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.primary,
        borderRadius: BorderRadius.circular(16),
      ),
      child: child,
    );
  }
}
