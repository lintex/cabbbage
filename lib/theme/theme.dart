import 'package:cabbbage/theme/app_colors.dart';
import 'package:flutter/material.dart';

/// 日间 / 夜间主题定义。
///
/// 全项目取色统一来自 [app_colors.dart] 的 8 个标准色系（绿 / 蓝 / 紫 / 橙 /
/// 琥珀 / 粉 / 红 / 灰），这里只负责把语义角色映射到 Material ThemeData：
/// - `inversePrimary` → 主要文字色
/// - `tertiary`       → 次要文字色
/// - `focusColor`     → 主强调色（输入框聚焦 / 选中胶囊）
/// - `error`          → 危险 / 错误色

const Color _lightSurface = Color(0xFFF4F5F7);
const Color _darkSurface = Color(0xFF242424);
const Color _lightNeutral = Color(0xFFE9E9E9);
const Color _darkNeutral = Color(0xFF323232);
const Color _lightInk = Colors.black87;
const Color _darkInk = Color(0xFFE5E5E5);
const Color _lightOutline = Color(0xFFEBEBEB);
const Color _darkOutline = Color(0xFF464646);

ThemeData lightMode = ThemeData(
    useMaterial3: true,
    brightness: Brightness.light,
    // 液态玻璃：页面底色透明，露出全局玻璃壁纸（见 theme/glass.dart）
    appBarTheme: const AppBarTheme(
      backgroundColor: Colors.transparent,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      scrolledUnderElevation: 0,
    ),
    drawerTheme: const DrawerThemeData(
      backgroundColor: Colors.transparent,
      surfaceTintColor: Colors.transparent,
      shadowColor: Colors.transparent,
      elevation: 0,
    ),
    dividerTheme:
        const DividerThemeData(color: Colors.transparent), // 去除底部分隔线颜色
    scaffoldBackgroundColor: Colors.transparent,
    colorScheme: ColorScheme.light(
      surface: _lightSurface,
      primary: _lightNeutral,
      onPrimary: Colors.black54,
      secondary: kAccentGrey.base,
      tertiary: kAccentGrey.light, // 次要文字：浅色底对比度 ≥ 5:1
      primaryContainer: kAccentGreen.base.withValues(alpha: 0.14),
      onPrimaryContainer: kAccentGreen.light,
      inversePrimary: _lightInk, // 主要文字
      outline: _lightOutline,
      shadow: const Color(0xFFDEDEDE),
      error: kAccentRed.base,
      onError: Colors.white,
      surfaceTint: kAccentGreen.base.withValues(alpha: 0.12),
    ),
    // * 文字选择手柄颜色
    textSelectionTheme: TextSelectionThemeData(
        cursorColor: kAccentGreen.light,
        selectionColor: kAccentGreen.base.withValues(alpha: 0.28),
        selectionHandleColor: kAccentGreen.light),
    // floatActionButton 颜色（与 MyFloatActionButton 保持一致）
    floatingActionButtonTheme: FloatingActionButtonThemeData(
      backgroundColor: kAccentGreen.light,
      foregroundColor: kAccentOnLight,
    ),
    checkboxTheme: const CheckboxThemeData(
      materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
      visualDensity: VisualDensity.compact,
    ),
    // TextButton（弹窗的取消/确定等）默认取 colorScheme.primary，而 primary 被用作浅灰卡片底色，
    // 在浅色弹窗上会几乎不可见，这里统一改成对比度足够的绿墨色
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(foregroundColor: kAccentGreen.light),
    ),
    datePickerTheme: DatePickerThemeData(
      cancelButtonStyle:
          TextButton.styleFrom(foregroundColor: kAccentGreen.light),
      confirmButtonStyle: TextButton.styleFrom(
        foregroundColor: kAccentGreen.light,
        textStyle: const TextStyle(fontWeight: FontWeight.w600),
      ),
    ),
    timePickerTheme: TimePickerThemeData(
      cancelButtonStyle:
          TextButton.styleFrom(foregroundColor: kAccentGreen.light),
      confirmButtonStyle: TextButton.styleFrom(
        foregroundColor: kAccentGreen.light,
        textStyle: const TextStyle(fontWeight: FontWeight.w600),
      ),
    ),
    // TextField 聚焦颜色（同时作为各页面选中胶囊的强调色）
    focusColor: kAccentGreen.light,
    // 按钮点击喷溅颜色
    splashColor: kAccentGreen.base.withValues(alpha: 0.16));

ThemeData darkMode = ThemeData(
    brightness: Brightness.dark,
    appBarTheme: const AppBarTheme(
      backgroundColor: Colors.transparent,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      scrolledUnderElevation: 0,
    ),
    drawerTheme: const DrawerThemeData(
      backgroundColor: Colors.transparent,
      surfaceTintColor: Colors.transparent,
      shadowColor: Colors.transparent,
      elevation: 0,
    ),
    dividerTheme:
        const DividerThemeData(color: Colors.transparent), // 去除底部分隔线颜色
    scaffoldBackgroundColor: Colors.transparent,
    colorScheme: ColorScheme.dark(
      surface: _darkSurface,
      primary: _darkNeutral,
      onPrimary: Colors.white38,
      secondary: kAccentGrey.base,
      tertiary: kAccentGrey.dark, // 次要文字：深色底对比度 ≥ 7:1
      primaryContainer: kAccentGreen.base.withValues(alpha: 0.22),
      onPrimaryContainer: kAccentGreen.dark,
      inversePrimary: _darkInk, // 主要文字
      outline: _darkOutline,
      shadow: const Color(0xFF0C0C0C),
      error: kAccentRed.base,
      onError: Colors.white,
      surfaceTint: kAccentGreen.base.withValues(alpha: 0.18),
    ),
    textSelectionTheme: TextSelectionThemeData(
        cursorColor: kAccentGreen.dark,
        selectionColor: kAccentGreen.base.withValues(alpha: 0.35),
        selectionHandleColor: kAccentGreen.dark),
    checkboxTheme: const CheckboxThemeData(
      materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
      visualDensity: VisualDensity.compact,
    ),
    // floatActionButton 颜色（与 MyFloatActionButton 保持一致）
    floatingActionButtonTheme: FloatingActionButtonThemeData(
      backgroundColor: kAccentGreen.base,
      foregroundColor: kAccentOnDark,
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(foregroundColor: kAccentGreen.dark),
    ),
    datePickerTheme: DatePickerThemeData(
      cancelButtonStyle:
          TextButton.styleFrom(foregroundColor: kAccentGreen.dark),
      confirmButtonStyle: TextButton.styleFrom(
        foregroundColor: kAccentGreen.dark,
        textStyle: const TextStyle(fontWeight: FontWeight.w600),
      ),
    ),
    timePickerTheme: TimePickerThemeData(
      cancelButtonStyle:
          TextButton.styleFrom(foregroundColor: kAccentGreen.dark),
      confirmButtonStyle: TextButton.styleFrom(
        foregroundColor: kAccentGreen.dark,
        textStyle: const TextStyle(fontWeight: FontWeight.w600),
      ),
    ),
    // TextField 聚焦颜色（同时作为各页面选中胶囊的强调色）
    focusColor: kAccentGreen.dark,
    // 按钮点击喷溅颜色
    splashColor: kAccentGreen.base.withValues(alpha: 0.22));
