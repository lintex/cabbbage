import 'package:cabbbage/theme/app_colors.dart';
import 'package:flutter/material.dart';

class MyDivider extends StatelessWidget {
  const MyDivider({super.key});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(5, 5, 5, 5),
      child: Divider(
        thickness: 0.5,
        color: appLine(context),
      ),
    );
  }
}
