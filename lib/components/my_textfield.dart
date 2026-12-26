import 'package:flutter/material.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';

class MyTextField extends StatelessWidget {
  const MyTextField({
    super.key,
    required this.controller,
    this.hintText = '',
    this.text = '',
  });
  final TextEditingController controller;
  final String hintText;
  final String text;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    // 设置初始文本
    if (text != '') {
      controller.text = text;
      // 将光标移动到文本的末尾
      controller.selection = TextSelection.fromPosition(TextPosition(
        affinity: TextAffinity.downstream,
        offset: controller.text.length,
      ));
    }

    return GlassTextField(
      controller: controller,
      autofocus: true,
      minLines: 1,
      maxLines: 5,
      placeholder: hintText,
      shape: const LiquidRoundedSuperellipse(borderRadius: 16),
      padding: const EdgeInsets.fromLTRB(20, 15, 15, 15),
      textStyle: TextStyle(
        fontSize: 15,
        height: 1.4,
        color: scheme.inversePrimary,
      ),
      placeholderStyle: TextStyle(
        fontSize: 15,
        color: scheme.tertiary,
      ),
    );
  }
}
