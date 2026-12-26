import 'package:flutter/material.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';

class MyFloatActionButton extends StatelessWidget {
  const MyFloatActionButton({
    super.key,
    required this.onPressed,
  });

  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return GlassButton.custom(
      onTap: onPressed ?? () {},
      shape: const LiquidOval(),
      width: 56,
      height: 56,
      style: GlassButtonStyle.prominent,
      tintColor: isDark ? const Color(0xFF3C5420) : Colors.lightGreen.shade300,
      child: Icon(
        Icons.add,
        color: Theme.of(context).colorScheme.inversePrimary,
        size: 35,
      ),
    );
  }
}
