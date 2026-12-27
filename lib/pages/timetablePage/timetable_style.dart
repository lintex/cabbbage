import 'package:cabbbage/theme/glass.dart';
import 'package:flutter/material.dart';

/// 课程表统一视觉：沿用全局清爽绿强调色，当前节次使用暖橙提示。
const Color kTtGreen = Color(0xFF8BC34A);
const Color kTtGreenBright = Color(0xFFA8D86B);
const Color kTtGreenDeep = Color(0xFF4E7D22);
const Color kTtAmber = Color(0xFFF0A44A);
const Color kTtAmberDeep = Color(0xFFB86E1E);

bool ttDark(BuildContext context) =>
    Theme.of(context).brightness == Brightness.dark;

Color ttAccent(BuildContext context) =>
    ttDark(context) ? kTtGreenBright : kTtGreenDeep;

Color ttOnAccent(BuildContext context) =>
    ttDark(context) ? const Color(0xFF1D2910) : Colors.white;

Color ttAmberFg(BuildContext context) =>
    ttDark(context) ? kTtAmber : kTtAmberDeep;

Color ttCard(BuildContext context) => glassFill(context);

Color ttInk(BuildContext context) =>
    Theme.of(context).colorScheme.inversePrimary;

Color ttSub(BuildContext context) => Theme.of(context).colorScheme.tertiary;

Color ttLine(BuildContext context) => ttDark(context)
    ? Colors.white.withValues(alpha: 0.08)
    : Colors.black.withValues(alpha: 0.08);

Color ttGridLine(BuildContext context) => ttDark(context)
    ? Colors.white.withValues(alpha: 0.10)
    : Colors.black.withValues(alpha: 0.10);

Color ttSheetBg(BuildContext context) => glassFill(context);

Color ttInset(BuildContext context) => ttDark(context)
    ? Colors.white.withValues(alpha: 0.05)
    : Colors.black.withValues(alpha: 0.035);

Color ttAccentSoft(BuildContext context) =>
    kTtGreen.withValues(alpha: ttDark(context) ? 0.20 : 0.18);

Color ttAmberSoft(BuildContext context) =>
    kTtAmber.withValues(alpha: ttDark(context) ? 0.18 : 0.16);

Color ttDanger(BuildContext context) =>
    ttDark(context) ? const Color(0xFFEF8B82) : const Color(0xFFC24A3F);

/// 课表单元格底色：今天所在列淡绿、当前节次所在行淡橙，交叉处叠加。
Color ttCellBg(
  BuildContext context, {
  bool today = false,
  bool now = false,
  bool header = false,
  bool timeCol = false,
}) {
  final dark = ttDark(context);
  var bg = ttCard(context);
  if (header) {
    bg = Color.alphaBlend(
      dark ? Colors.white.withValues(alpha: 0.035) : Colors.black.withValues(alpha: 0.025),
      bg,
    );
  }
  if (timeCol) {
    bg = Color.alphaBlend(
      dark ? Colors.white.withValues(alpha: 0.025) : Colors.black.withValues(alpha: 0.02),
      bg,
    );
  }
  if (today) {
    final alpha = header ? (dark ? 0.22 : 0.24) : (dark ? 0.13 : 0.16);
    bg = Color.alphaBlend(kTtGreen.withValues(alpha: alpha), bg);
  }
  if (now) {
    final alpha = dark ? 0.14 : 0.15;
    bg = Color.alphaBlend(kTtAmber.withValues(alpha: alpha), bg);
  }
  return bg;
}

/// 午休合并行底色。
Color ttLunchBg(BuildContext context) => Color.alphaBlend(
      kTtAmber.withValues(alpha: ttDark(context) ? 0.08 : 0.10),
      ttCard(context),
    );
