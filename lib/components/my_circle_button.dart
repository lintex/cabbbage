import 'package:flutter/material.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';

class MyCircleButton extends StatelessWidget {
  const MyCircleButton(
      {super.key, required this.buttonIcon, required this.onPressed});
  final IconData buttonIcon;
  final void Function()? onPressed;

  @override
  Widget build(BuildContext context) {
    return GlassIconButton(
      icon: Icon(buttonIcon),
      iconSize: 20,
      onPressed: onPressed ?? () {},
    );
  }
}
