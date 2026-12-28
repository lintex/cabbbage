import 'package:cabbbage/theme/app_colors.dart';
import 'package:flutter/material.dart';

/// 课程表统一视觉：全部取色自统一调色板（见 theme/app_colors.dart）。
/// 强调色 = 品牌绿；当前节次用琥珀提示。
const AppAccent kTtAccent = kAccentGreen;
const AppAccent kTtNowAccent = kAccentAmber;

bool ttDark(BuildContext context) => appIsDark(context);

Color ttAccent(BuildContext context) => kTtAccent.ink(context);

Color ttOnAccent(BuildContext context) => kTtAccent.on(context);

Color ttAmberFg(BuildContext context) => kTtNowAccent.ink(context);

Color ttCard(BuildContext context) => appSurface(context);

Color ttInk(BuildContext context) => appInk(context);

Color ttSub(BuildContext context) => appSub(context);

Color ttLine(BuildContext context) => appLine(context);

Color ttGridLine(BuildContext context) => appIsDark(context)
    ? Colors.white.withValues(alpha: 0.10)
    : Colors.black.withValues(alpha: 0.10);

Color ttSheetBg(BuildContext context) => appSurface(context);

Color ttInset(BuildContext context) => appInset(context);

Color ttAccentSoft(BuildContext context) => kTtAccent.tint(context);

Color ttAmberSoft(BuildContext context) =>
    kTtNowAccent.tint(context, lightAlpha: 0.16, darkAlpha: 0.18);

Color ttDanger(BuildContext context) => appDanger(context);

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
    bg = Color.alphaBlend(kTtAccent.base.withValues(alpha: alpha), bg);
  }
  if (now) {
    final alpha = dark ? 0.14 : 0.15;
    bg = Color.alphaBlend(kTtNowAccent.base.withValues(alpha: alpha), bg);
  }
  return bg;
}

/// 午休合并行底色。
Color ttLunchBg(BuildContext context) => Color.alphaBlend(
      kTtNowAccent.base.withValues(alpha: ttDark(context) ? 0.08 : 0.10),
      ttCard(context),
    );
