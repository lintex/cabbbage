import 'package:cabbbage/theme/glass.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// 统一风格的表单输入框：圆角描边 + 主题色文字，适配深浅色。
class MyInputField extends StatelessWidget {
  const MyInputField({
    super.key,
    required this.controller,
    this.label = '',
    this.keyboardType,
    this.inputFormatters,
    this.onChanged,
    this.maxLines = 1,
    this.autofocus = false,
    this.textAlign = TextAlign.start,
    this.obscureText = false,
  });

  final TextEditingController controller;
  final String label;
  final TextInputType? keyboardType;
  final List<TextInputFormatter>? inputFormatters;
  final ValueChanged<String>? onChanged;
  final int maxLines;
  final bool autofocus;
  final TextAlign textAlign;
  final bool obscureText;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final focus = Theme.of(context).focusColor;
    final border = OutlineInputBorder(
      borderRadius: BorderRadius.circular(10),
      borderSide: BorderSide(color: glassStroke(context), width: 1),
    );
    return TextField(
      controller: controller,
      keyboardType: keyboardType,
      inputFormatters: inputFormatters,
      onChanged: onChanged,
      maxLines: maxLines,
      autofocus: autofocus,
      textAlign: textAlign,
      obscureText: obscureText,
      cursorColor: focus,
      style: TextStyle(fontSize: 15, color: scheme.inversePrimary),
      decoration: InputDecoration(
        isDense: true,
        filled: true,
        fillColor: glassFill(context),
        labelText: label.isEmpty ? null : label,
        labelStyle: TextStyle(color: scheme.tertiary, fontSize: 13),
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
        border: border,
        enabledBorder: border,
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: BorderSide(color: focus, width: 1.6),
        ),
      ),
    );
  }
}
