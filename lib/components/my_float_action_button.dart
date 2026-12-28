import 'package:cabbbage/theme/app_colors.dart';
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
    return GlassButton.custom(
      onTap: onPressed ?? () {},
      shape: const LiquidOval(),
      width: 56,
      height: 56,
      style: GlassButtonStyle.prominent,
      tintColor: kAccentGreen.fill(context),
      child: Icon(
        Icons.add,
        color: kAccentGreen.on(context),
        size: 35,
      ),
    );
  }
}
