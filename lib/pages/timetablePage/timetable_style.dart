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

/// 课表卡片 / 格子底色：浅色为透明白（不再是 4.5% 黑，避免整个表格发灰发暗），
/// 深色为很淡的白色叠加。
Color ttCard(BuildContext context) => appIsDark(context)
    ? Colors.white.withValues(alpha: 0.08)
    : Colors.white.withValues(alpha: 0.68);

Color ttInk(BuildContext context) => appInk(context);

Color ttSub(BuildContext context) => appSub(context);

Color ttLine(BuildContext context) => appLine(context);

Color ttGridLine(BuildContext context) => appIsDark(context)
    ? Colors.white.withValues(alpha: 0.10)
    : Colors.black.withValues(alpha: 0.08);

Color ttSheetBg(BuildContext context) => appSurface(context);

Color ttInset(BuildContext context) => appInset(context);

Color ttAccentSoft(BuildContext context) => kTtAccent.tint(context);

Color ttAmberSoft(BuildContext context) =>
    kTtNowAccent.tint(context, lightAlpha: 0.16, darkAlpha: 0.18);

Color ttDanger(BuildContext context) => appDanger(context);

/// 课表单元格底色：只输出一层半透明叠加色，铺在表格卡片底色（ttCard）上。
/// 今天所在列淡绿、当前节次所在行淡橙，交叉处叠加。
Color ttCellBg(
  BuildContext context, {
  bool today = false,
  bool now = false,
  bool header = false,
  bool timeCol = false,
}) {
  final dark = ttDark(context);
  var bg = Colors.transparent;
  if (header) {
    bg = Color.alphaBlend(
      dark ? Colors.white.withValues(alpha: 0.04) : Colors.black.withValues(alpha: 0.028),
      bg,
    );
  }
  if (timeCol) {
    bg = Color.alphaBlend(
      dark ? Colors.white.withValues(alpha: 0.03) : Colors.black.withValues(alpha: 0.022),
      bg,
    );
  }
  if (today) {
    final alpha = header ? (dark ? 0.22 : 0.20) : (dark ? 0.13 : 0.15);
    bg = Color.alphaBlend(kTtAccent.base.withValues(alpha: alpha), bg);
  }
  if (now) {
    final alpha = dark ? 0.14 : 0.14;
    bg = Color.alphaBlend(kTtNowAccent.base.withValues(alpha: alpha), bg);
  }
  return bg;
}

/// 午休合并行底色。
Color ttLunchBg(BuildContext context) =>
    kTtNowAccent.base.withValues(alpha: ttDark(context) ? 0.09 : 0.10);
