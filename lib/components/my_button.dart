import 'package:flutter/material.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';

/// 液态玻璃胶囊按钮：默认是透明毛玻璃；传入自定义颜色时变成有色「突出」玻璃。
class MyButton extends StatelessWidget {
  const MyButton(
      {super.key,
      required this.text,
      required this.onPressed,
      this.color = const Color.fromARGB(255, 222, 222, 222),
      this.textColor});
  final VoidCallback onPressed;
  final String text;
  final Color? color;
  final Color? textColor;

  static const Color _neutral = Color.fromARGB(255, 222, 222, 222);

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final scheme = Theme.of(context).colorScheme;
    // 原设计里「取消 / 次要按钮」传的是 scheme.primary、scheme.surface 或默认灰，
    // 玻璃风格下这些都按中性毛玻璃处理；只有明确传入彩色（如浅绿）才着色。
    final isNeutral = color == null ||
        color == _neutral ||
        color == scheme.primary ||
        color == scheme.surface;
    final Color fg = textColor ??
        (isNeutral ? (isDark ? Colors.white : Colors.black87) : Colors.white);
    return GlassButton.custom(
      onTap: onPressed,
      // 不指定 shape 时 GlassButton.custom 默认是 LiquidOval（正椭圆），
      // 宽按钮会被画成又扁又长的椭圆；统一改成大圆角（1000）的超椭圆胶囊。
      shape: const LiquidRoundedSuperellipse(borderRadius: 1000),
      style: isNeutral ? GlassButtonStyle.filled : GlassButtonStyle.prominent,
      tintColor: isNeutral ? null : color,
      height: 48,
      child: Text(
        text,
        style: TextStyle(
          fontSize: 16,
          fontWeight: FontWeight.w500,
          color: fg,
        ),
      ),
    );
  }
}