import 'package:cabbbage/theme/glass.dart';
import 'package:flutter/material.dart';

/// 开笔记统一调色板 —— 全项目唯一的界面取色入口。
///
/// 为什么要有这个文件：
/// 过去各页面各自定义强调色（仅「橙色」就有 #F0A44A / #F0A93B / #F4B740 /
/// #F6BD16 / #FF9500 / #D4882A 六种，「绿色」有 #08C160 / #3CB371 / #8BC34A /
/// #A8D86B / #4E7D22 以及一堆 Material lightGreen 色阶），界面显得杂、也不容易
/// 保持文字对比度。现在收敛为下面 8 个标准色系，新增/修改界面一律从这里取色，
/// 不要再往页面里写新的 hex。
///
/// 使用约定：
/// - 实心填充、色点、装饰图形：用 [AppAccent.base]；
/// - 文字 / 图标 / 曲线：用 [AppAccent.ink]，日间自动取加深色、夜间自动取提亮色，
///   两种主题下对背景对比度都 ≥ 4.5:1；
/// - 选中态 / 标签的浅色底：用 [AppAccent.tint]；
/// - 实心强调底（主按钮、选中块）上的文字：用 [AppAccent.on]。
class AppAccent {
  const AppAccent({
    required this.name,
    required this.base,
    required this.light,
    required this.dark,
  });

  /// 色系名（调试 / 打印用）
  final String name;

  /// 标准色：实心填充 / 色点 / 装饰图形 / 图表主色。
  final Color base;

  /// 日间模式的文字 / 图标 / 描边色（加深，保证白底对比度 ≥ 4.5:1）。
  final Color light;

  /// 夜间模式的文字 / 图标 / 描边色（提亮，保证深底对比度 ≥ 4.5:1）。
  final Color dark;

  bool _isDark(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark;

  /// 当前主题下的强调文字 / 图标 / 曲线颜色。
  Color ink(BuildContext context) => _isDark(context) ? dark : light;

  /// 当前主题下的实心强调底色（主按钮、选中块、徽标）。
  /// 日间用加深色配白字，夜间用标准色配深色字。
  Color fill(BuildContext context) => _isDark(context) ? base : light;

  /// 实心强调底色上的前景色。
  Color on(BuildContext context) =>
      _isDark(context) ? kAccentOnDark : kAccentOnLight;

  /// 强调色浅底（选中态背景、标签底色）。
  Color tint(
    BuildContext context, {
    double lightAlpha = 0.10,
    double darkAlpha = 0.18,
  }) =>
      base.withValues(alpha: _isDark(context) ? darkAlpha : lightAlpha);
}

/// 实心强调底色上的前景色：日间配白字。
const Color kAccentOnLight = Colors.white;

/// 实心强调底色上的前景色：夜间配深色字（对 8 个标准色对比度均 ≥ 4.5:1）。
const Color kAccentOnDark = Color(0xFF0B1A11);

// ───────────────────────────── 8 个标准色系 ─────────────────────────────

/// 品牌绿：主操作、健康记录、参赛清单、课程表、通用选中态。
const AppAccent kAccentGreen = AppAccent(
  name: 'green',
  base: Color(0xFF08C160),
  light: Color(0xFF14804A),
  dark: Color(0xFF4FE39B),
);

/// 蓝：待办、日记时间线、数据类指标。
const AppAccent kAccentBlue = AppAccent(
  name: 'blue',
  base: Color(0xFF4A90E2),
  light: Color(0xFF2563B8),
  dark: Color(0xFF8CC1FF),
);

/// 紫：笔记、行内引用（Markdown 引用 / 排卵期）。
const AppAccent kAccentPurple = AppAccent(
  name: 'purple',
  base: Color(0xFF8E7CF0),
  light: Color(0xFF5B4AD9),
  dark: Color(0xFFB9AEFF),
);

/// 橙：比赛助手（马拉松）、跑步相关。
const AppAccent kAccentOrange = AppAccent(
  name: 'orange',
  base: Color(0xFFE07A3F),
  light: Color(0xFFB0551F),
  dark: Color(0xFFF5A36B),
);

/// 琥珀：快捷记录、喝酒记录、饮食 / 评分。
const AppAccent kAccentAmber = AppAccent(
  name: 'amber',
  base: Color(0xFFF0A44A),
  light: Color(0xFF9A6210),
  dark: Color(0xFFF7BE74),
);

/// 粉：性生活记录、图片快捷入口、行内代码。
const AppAccent kAccentPink = AppAccent(
  name: 'pink',
  base: Color(0xFFE45C86),
  light: Color(0xFFB02E5A),
  dark: Color(0xFFF58FB2),
);

/// 红：危险操作、错误提示、经期 / 体重上升。
const AppAccent kAccentRed = AppAccent(
  name: 'red',
  base: Color(0xFFE05252),
  light: Color(0xFFB62D2D),
  dark: Color(0xFFF58F8F),
);

/// 灰：未分类 / 未达标等中性强调。
const AppAccent kAccentGrey = AppAccent(
  name: 'grey',
  base: Color(0xFF9AA0A6),
  light: Color(0xFF5F656B),
  dark: Color(0xFFB4BAC0),
);

/// 所有标准强调色，用于按标准色反查当前主题的 ink（兼容旧接口传 Color 的场景）。
const List<AppAccent> kAppAccents = [
  kAccentGreen,
  kAccentBlue,
  kAccentPurple,
  kAccentOrange,
  kAccentAmber,
  kAccentPink,
  kAccentRed,
  kAccentGrey,
];

// ───────────────────────────── 语义工具函数 ─────────────────────────────

bool appIsDark(BuildContext context) =>
    Theme.of(context).brightness == Brightness.dark;

/// 主要文字 / 图标色（日间深色、夜间浅色）。
Color appInk(BuildContext context) =>
    Theme.of(context).colorScheme.inversePrimary;

/// 次要文字 / 图标色。
Color appSub(BuildContext context) => Theme.of(context).colorScheme.tertiary;

/// 卡片内的半透明底（液态玻璃）。
Color appSurface(BuildContext context) => glassFill(context);

/// 卡片内嵌区域底色（输入框、内层小面板）。
Color appInset(BuildContext context) => appIsDark(context)
    ? Colors.white.withValues(alpha: 0.05)
    : Colors.black.withValues(alpha: 0.035);

/// 分割线 / 描边色。
Color appLine(BuildContext context) => appIsDark(context)
    ? Colors.white.withValues(alpha: 0.08)
    : Colors.black.withValues(alpha: 0.08);

/// 危险 / 删除操作的唯一提示色。
Color appDanger(BuildContext context) => kAccentRed.ink(context);

/// 把标准色换算成当前主题下的文字 / 图标色（未收录的颜色原样返回）。
Color accentInk(BuildContext context, Color color) {
  for (final a in kAppAccents) {
    if (a.base == color) return a.ink(context);
  }
  return color;
}

/// 把标准色换算成当前主题下的浅色底（未收录的颜色按 10% / 18% 透明处理）。
Color accentTint(BuildContext context, Color color,
    {double lightAlpha = 0.10, double darkAlpha = 0.18}) {
  for (final a in kAppAccents) {
    if (a.base == color) {
      return a.tint(context, lightAlpha: lightAlpha, darkAlpha: darkAlpha);
    }
  }
  return color.withValues(alpha: appIsDark(context) ? darkAlpha : lightAlpha);
}
