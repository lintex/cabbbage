import 'package:cabbbage/theme/app_colors.dart';
import 'package:cabbbage/tools/tools.dart';
import 'package:cabbbage/theme/glass.dart';
import 'package:flutter/material.dart';

/// 最近 4 天的快捷日期选择（今天 / 昨天 / 前天 / 大前天）。
class MyDateSelector extends StatelessWidget {
  const MyDateSelector({
    super.key,
    required this.value,
    required this.onChanged,
  });

  final String value;
  final ValueChanged<String> onChanged;

  static const List<String> _labels = ['今天', '昨天', '前天', '大前天'];

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final accentFill = kAccentGreen.fill(context);
    final accentOn = kAccentGreen.on(context);
    return Row(
      children: List<Widget>.generate(4, (i) {
        final date = Tools.dateStr(-i);
        final selected = date == value;
        return Expanded(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 3),
            child: Semantics(
              button: true,
              selected: selected,
              label: '${_labels[i]} ${Tools.fmtMD(date)}',
              excludeSemantics: true,
              child: GestureDetector(
              onTap: () => onChanged(date),
              child: Container(
                padding: const EdgeInsets.symmetric(vertical: 10),
                decoration: BoxDecoration(
                  color: selected ? accentFill : glassFill(context),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Column(
                  children: [
                    Text(
                      _labels[i],
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight:
                            selected ? FontWeight.bold : FontWeight.normal,
                        color: selected ? accentOn : scheme.inversePrimary,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      Tools.fmtMD(date),
                      style: TextStyle(
                        fontSize: 10,
                        color: selected
                            ? accentOn.withValues(alpha: 0.75)
                            : scheme.tertiary,
                      ),
                    ),
                  ],
                ),
              ),
              ),
            ),
          ),
        );
      }),
    );
  }
}
