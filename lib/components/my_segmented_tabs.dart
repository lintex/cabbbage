import 'package:flutter/material.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';

/// 液态玻璃分段切换条（用于配速工具等）。
class MySegmentedTabs extends StatelessWidget {
  const MySegmentedTabs({
    super.key,
    required this.labels,
    required this.index,
    required this.onChanged,
    this.margin = const EdgeInsets.fromLTRB(18, 12, 18, 4),
  });

  final List<String> labels;
  final int index;
  final ValueChanged<int> onChanged;
  final EdgeInsetsGeometry margin;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: margin,
      child: GlassSegmentedControl(
        segments: [for (final label in labels) GlassSegment(label: label)],
        selectedIndex: index,
        onSegmentSelected: onChanged,
      ),
    );
  }
}
