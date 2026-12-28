import 'dart:math' as math;

import 'package:cabbbage/theme/app_colors.dart';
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

  /// 低饱和度的浅灰/白系颜色（默认灰、grey.shade200~400、主题的浅灰 primary 等）
  /// 统一按中性毛玻璃处理，不当作彩色着色。
  static bool _isGreyish(Color c) {
    final r = c.r, g = c.g, b = c.b;
    final maxC = math.max(r, math.max(g, b));
    final minC = math.min(r, math.min(g, b));
    if (maxC <= 0) return true;
    final sat = (maxC - minC) / maxC;
    return sat < 0.06 && maxC > 0.5;
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final scheme = Theme.of(context).colorScheme;
    // 原设计里「取消 / 次要按钮」传的是 scheme.primary、scheme.surface、默认灰
    // 或 grey.shade300 这类浅灰，玻璃风格下都按中性毛玻璃处理；只有明确传入
    // 彩色（如浅绿）才着色。
    final bg = color;
    final isNeutral = bg == null ||
        bg == _neutral ||
        bg == scheme.primary ||
        bg == scheme.surface ||
        _isGreyish(bg);
    // 文字颜色：显式传入的优先；中性毛玻璃跟主题（白天黑 / 夜间白）；
    // 着色按钮按底色亮度选黑或白——浅绿这类亮底用黑字，保证白天模式可读
    // （与旧版默认黑色文字保持一致）。
    final Color fg;
    if (textColor != null) {
      fg = textColor!;
    } else if (isNeutral) {
      fg = isDark ? Colors.white : Colors.black87;
    } else {
      // 亮底用深色字（与统一调色板的 kAccentOnDark 一致），暗底用白字
      fg = bg.computeLuminance() > 0.45 ? kAccentOnDark : Colors.white;
    }
    // GlassButton.custom 不带内置内边距，会紧贴文字裁成按钮；这里自己补上
    // 水平内边距和最小宽度（与原 ElevatedButton 的 100×48 下限一致），
    // 避免「检查更新」「确定」这类短文字按钮被挤成窄椭圆。
    return ConstrainedBox(
      constraints: const BoxConstraints(minWidth: 100),
      child: GlassButton.custom(
        onTap: onPressed,
        // 不指定 shape 时 GlassButton.custom 默认是 LiquidOval（正椭圆），
        // 宽按钮会被画成又扁又长的椭圆；统一改成大圆角（1000）的超椭圆胶囊。
        shape: const LiquidRoundedSuperellipse(borderRadius: 1000),
        style: isNeutral ? GlassButtonStyle.filled : GlassButtonStyle.prominent,
        tintColor: isNeutral ? null : bg,
        height: 48,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: Text(
            text,
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w500,
              color: fg,
            ),
          ),
        ),
      ),
    );
  }
}
