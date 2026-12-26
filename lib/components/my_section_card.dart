import 'package:cabbbage/theme/glass.dart';
import 'package:flutter/material.dart';

/// 统一的内容卡片容器（液态玻璃面板 + 标准外边距）。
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
    return GlassPanel(
      width: double.infinity,
      margin: margin,
      padding: padding,
      borderRadius: 16,
      child: child,
    );
  }
}