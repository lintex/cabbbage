import 'package:flutter/material.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';

/// 开笔记「液态玻璃」视觉体系公共层。
///
/// 全项目统一从这里取玻璃组件，避免每个页面各写一套参数：
/// - [GlassWallpaper] / [GlassBackdrop]：全屏壁纸，给玻璃提供可折射/模糊的底色；
/// - [GlassPanel]：玻璃卡片/面板（替代原来的纯色 Container）；
/// - [GlassBar]：玻璃导航栏（替代 AppBar / MyAppBar 的底座）；
/// - [GlassAlertDialog]：玻璃弹窗（替代 AlertDialog）；
/// - [showGlassSheet]：玻璃底部弹窗（替代 Get.bottomSheet / showModalBottomSheet）。

/// 默认玻璃面板圆角（与 LiquidRoundedSuperellipse 配合使用）。
const double kGlassRadius = 22;

/// App 全局液态玻璃主题（替换官方 `GlassThemeData.ios27()` 默认参数）。
///
/// 目标：白天、夜间都能一眼看出「液态玻璃」质感，同时文字保持清晰：
/// - 玻璃底色浅色约 70%、深色约 68% 不透明，既透出壁纸的绿 / 蓝 / 暖色光斑
///   （旧版浅色 88% / 深色 88% 近乎实色，玻璃感几乎消失），也保证卡片文字清晰；
/// - 恢复完整厚度 `thickness: 32` 与折射率 1.24，配合少量边缘吸收
///   `edgeAbsorption`，卡片边缘重新出现一圈折光带；
/// - 高光走 `rimLight` + `fresnelStrength`（斜边菲涅尔亮边），
///   `rimShade` 只保留很淡的一圈，避免旧版左右两条明显的深色竖线；
/// - 浅色投影略加深，让半透明卡片和壁纸之间有层次，不靠硬边线撑轮廓。
final GlassThemeData appGlassTheme = GlassThemeData(
  style: GlassStyle.ios27,
  light: GlassThemeVariant(
    settings: GlassThemeSettings.ios27Light.copyWith(
      // 约 70% 的透明白：比原先 62% 稍不透明，文字更清晰且仍能透出壁纸光斑
      glassColor: const Color(0xB3F8FAFC),
      // 完整玻璃厚度与折射，边缘恢复折光带
      thickness: 32,
      refractiveIndex: 1.24,
      edgeAbsorption: 0.03,
      chromaticAberration: 0.012,
      // 边缘极淡的暗边 + 明显的高光、菲涅尔亮边
      rimShade: 0.22,
      rimShadeEnds: 0.1,
      rimLight: 0.9,
      fresnelStrength: 0.35,
      // 柔和投影，让卡片浮起来
      shadow: const [
        BoxShadow(
          color: Color(0x14000000),
          blurRadius: 20,
          offset: Offset(0, 8),
        ),
      ],
    ),
    quality: null,
    glowColors: GlassGlowColors.fallback,
  ),
  dark: GlassThemeVariant(
    settings: GlassThemeSettings.ios27Dark.copyWith(
      // 约 68% 的深墨灰：比原先 60% 稍不透明，夜间也保留一点壁纸透光
      glassColor: const Color(0xAE1B1E24),
      thickness: 32,
      refractiveIndex: 1.24,
      edgeAbsorption: 0.035,
      chromaticAberration: 0.012,
      rimShade: 0.35,
      rimShadeEnds: 0.1,
      rimLight: 1.0,
      fresnelStrength: 0.4,
      shadow: const [
        BoxShadow(
          color: Color(0x40000000),
          blurRadius: 20,
          offset: Offset(0, 8),
        ),
      ],
    ),
    quality: null,
    glowColors: GlassGlowColors.fallback,
  ),
);

/// 全屏液态玻璃壁纸：柔和的浅绿 / 天蓝 / 暖黄光斑渐变。
///
/// 玻璃层的折射、模糊都需要背后有颜色层次，纯色底会让玻璃看起来像塑料片，
/// 所以全 App 统一用这张壁纸垫底（日间浅色、夜间深色）。
class GlassWallpaper extends StatelessWidget {
  const GlassWallpaper({super.key});

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    return dark ? const _GlassWallpaperLayer(dark: true) : const _GlassWallpaperLayer(dark: false);
  }
}

class _GlassWallpaperLayer extends StatelessWidget {
  const _GlassWallpaperLayer({required this.dark});

  final bool dark;

  // 日间底色：偏冷的浅绿 → 浅蓝 → 暖米色
  static const List<Color> _lightBase = [
    Color(0xFFF1F7F2),
    Color(0xFFE7F1FB),
    Color(0xFFF8F0E4),
  ];

  // 夜间底色：深墨绿 → 深蓝 → 暗紫
  static const List<Color> _darkBase = [
    Color(0xFF0D1411),
    Color(0xFF101722),
    Color(0xFF15131A),
  ];

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: dark ? _darkBase : _lightBase,
        ),
      ),
      child: Stack(
        fit: StackFit.expand,
        children: dark
            ? [
                _glow(const Alignment(-1.0, -1.0), 440, const Color(0xFF2B7A52), 0.68),
                _glow(const Alignment(1.0, -0.4), 420, const Color(0xFF255C9E), 0.60),
                _glow(const Alignment(-0.95, 0.9), 400, const Color(0xFF6B5024), 0.52),
                _glow(const Alignment(1.0, 1.0), 380, const Color(0xFF2B6B6B), 0.48),
              ]
            : [
                // 浅色光斑比旧版更饱和、更大，半透明玻璃卡片下能明显看到绿 / 蓝 /
                // 暖橙的色块过渡，玻璃的折射与亮边才有内容可依托
                _glow(const Alignment(-1.0, -1.0), 470, const Color(0xFF8FDCB2), 0.72),
                _glow(const Alignment(1.0, -0.4), 430, const Color(0xFF8FC2F4), 0.66),
                _glow(const Alignment(-0.95, 0.9), 420, const Color(0xFFF4C98D), 0.58),
                _glow(const Alignment(1.0, 1.0), 400, const Color(0xFFA9E08A), 0.55),
                _glow(const Alignment(0.05, 0.12), 320, const Color(0xFFEBC5E8), 0.32),
              ],
      ),
    );
  }

  /// 用径向渐变画一团柔和光斑，比 GaussianBlur 便宜得多。
  Widget _glow(Alignment align, double size, Color color, double alpha) {
    return Align(
      alignment: align,
      child: IgnorePointer(
        child: SizedBox(
          width: size,
          height: size,
          child: DecoratedBox(
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: RadialGradient(
                colors: [
                  color.withValues(alpha: alpha),
                  color.withValues(alpha: 0.0),
                ],
                stops: const [0.0, 1.0],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// 把整个 App 的内容叠在 [GlassWallpaper] 之上（在 MaterialApp.builder 中使用）。
class GlassBackdrop extends StatelessWidget {
  const GlassBackdrop({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Stack(
      fit: StackFit.expand,
      children: [
        const RepaintBoundary(child: GlassWallpaper()),
        child,
      ],
    );
  }
}

/// 统一的液态玻璃面板，用来替代原本的纯色 `Container(decoration: ...)`。
///
/// 用法和普通 Container 类似：
/// ```dart
/// GlassPanel(
///   margin: const EdgeInsets.fromLTRB(18, 12, 18, 0),
///   padding: const EdgeInsets.all(16),
///   child: ...,
/// )
/// ```
class GlassPanel extends StatelessWidget {
  const GlassPanel({
    super.key,
    this.child,
    this.padding,
    this.margin,
    this.borderRadius = kGlassRadius,
    this.width,
    this.height,
    this.alignment,
    this.useOwnLayer = false,
    this.quality,
    this.settings,
    this.clipBehavior = Clip.none,
  });

  final Widget? child;
  final EdgeInsetsGeometry? padding;
  final EdgeInsetsGeometry? margin;
  final double borderRadius;
  final double? width;
  final double? height;
  final AlignmentGeometry? alignment;
  final bool useOwnLayer;
  final GlassQuality? quality;
  final LiquidGlassSettings? settings;
  final Clip clipBehavior;

  @override
  Widget build(BuildContext context) {
    return GlassContainer(
      shape: LiquidRoundedSuperellipse(borderRadius: borderRadius),
      padding: padding,
      margin: margin,
      width: width,
      height: height,
      alignment: alignment,
      useOwnLayer: useOwnLayer,
      quality: quality,
      settings: settings,
      clipBehavior: clipBehavior,
      child: child,
    );
  }
}

/// 顶部玻璃导航栏：替代原来的 `AppBar` / `MyAppBar` 底座。
///
/// 参数与 AppBar 最常用的部分对齐（title / leading / actions / centerTitle），
/// 底层是官方社区包 liquid_glass_widgets 的 [GlassAppBar]，固定显示毛玻璃底
/// （不是滚动后才出现），让每个页面顶部都有统一的液态玻璃质感。
class GlassBar extends StatelessWidget implements PreferredSizeWidget {
  const GlassBar({
    super.key,
    this.title,
    this.leading,
    this.actions,
    this.centerTitle = true,
    this.toolbarHeight = kToolbarHeight,
    // 以下参数仅为兼容原 AppBar 调用处，玻璃样式下统一忽略。
    this.backgroundColor,
    this.surfaceTintColor,
    this.elevation,
    this.scrolledUnderElevation,
  });

  final Widget? title;
  final Widget? leading;
  final List<Widget>? actions;
  final bool centerTitle;
  final double toolbarHeight;
  final Color? backgroundColor;
  final Color? surfaceTintColor;
  final double? elevation;
  final double? scrolledUnderElevation;

  @override
  Size get preferredSize => Size.fromHeight(toolbarHeight);

  @override
  Widget build(BuildContext context) {
    return GlassAppBar(
      title: title,
      leading: leading,
      actions: actions,
      centerTitle: centerTitle,
      toolbarHeight: toolbarHeight,
      surfaceStyle: GlassAppBarSurfaceStyle.fullBlur,
      automaticSurfaceVisibility: false,
    );
  }
}

/// 全局统一的左上角玻璃返回按钮：36×36 正圆，图标居中。
///
/// 所有页面的导航栏 leading 都用它，避免有的页面是裸图标按钮、有的页面是
/// 默认形状按钮，导致返回键形状不统一。
class GlassBackButton extends StatelessWidget {
  const GlassBackButton({super.key, this.onPressed, this.tooltip = '返回'});

  final VoidCallback? onPressed;
  final String tooltip;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: GlassIconButton(
        icon: const Icon(Icons.arrow_back_ios_new_rounded),
        size: 36,
        iconSize: 17,
        onPressed: onPressed ?? () => Navigator.of(context).maybePop(),
      ),
    );
  }
}

/// 主页容器内嵌页面的左上角玻璃菜单键：打开外层抽屉，样式与返回键一致。
class GlassMenuButton extends StatelessWidget {
  const GlassMenuButton({super.key, this.onPressed, this.tooltip = '菜单'});

  final VoidCallback? onPressed;
  final String tooltip;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: GlassIconButton(
        icon: const Icon(Icons.menu_rounded),
        size: 36,
        iconSize: 19,
        onPressed: onPressed ?? () {},
      ),
    );
  }
}

/// 所有弹窗（居中对话框、底部弹窗、输入弹窗）共用的玻璃参数：
/// 在全局玻璃主题基础上把底色提高到 90% 不透明。
///
/// 弹窗底下通常压着原页面的标题、列表等文字，如果沿用卡片约 62% 的透明度，
/// 底层文字会明显透出来，与弹窗内容叠在一起影响阅读。
LiquidGlassSettings popupGlassSettings(BuildContext context) {
  final dark = Theme.of(context).brightness == Brightness.dark;
  final preset =
      dark ? LiquidGlassSettings.ios27Dark : LiquidGlassSettings.ios27Light;
  final variant = dark ? appGlassTheme.dark : appGlassTheme.light;
  final base = variant.settings?.applyTo(preset) ?? preset;
  return base.copyWith(
    glassColor: dark ? const Color(0xE61B1E24) : const Color(0xE6F8FAFC),
  );
}

/// 玻璃弹窗：替代 `AlertDialog` 的外观（title / content / actions 写法一致）。
///
/// 用 `showDialog(builder: (ctx) => GlassAlertDialog(...))` 弹出，
/// 返回值的 `Navigator.pop(ctx, value)` 用法完全不变。
class GlassAlertDialog extends StatelessWidget {
  const GlassAlertDialog({
    super.key,
    this.title,
    this.content,
    this.actions,
    this.icon,
    this.titlePadding = const EdgeInsets.fromLTRB(24, 22, 24, 6),
    this.contentPadding = const EdgeInsets.fromLTRB(24, 4, 24, 8),
    this.actionsPadding = const EdgeInsets.fromLTRB(16, 2, 16, 14),
    this.actionsAlignment,
    this.insetPadding =
        const EdgeInsets.symmetric(horizontal: 28, vertical: 24),
    // 下面这些参数仅为了兼容原 AlertDialog 的调用处，玻璃样式下统一忽略。
    this.backgroundColor,
    this.surfaceTintColor,
    this.shape,
    this.elevation,
    this.scrollable = false,
  });

  final Widget? title;
  final Widget? content;
  final List<Widget>? actions;
  final Widget? icon;
  final EdgeInsetsGeometry titlePadding;
  final EdgeInsetsGeometry contentPadding;
  final EdgeInsetsGeometry actionsPadding;
  final MainAxisAlignment? actionsAlignment;
  final EdgeInsets insetPadding;

  final Color? backgroundColor;
  final Color? surfaceTintColor;
  final ShapeBorder? shape;
  final double? elevation;
  final bool scrollable;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final titleStyle = theme.textTheme.titleMedium?.copyWith(
          fontSize: 18,
          fontWeight: FontWeight.w600,
          color: theme.colorScheme.onSurface,
        ) ??
        const TextStyle(fontSize: 18, fontWeight: FontWeight.w600);
    final bodyStyle = theme.textTheme.bodyMedium?.copyWith(
          fontSize: 14.5,
          height: 1.45,
          color: theme.colorScheme.onSurface,
        ) ??
        const TextStyle(fontSize: 14.5, height: 1.45);

    return Dialog(
      backgroundColor: Colors.transparent,
      surfaceTintColor: Colors.transparent,
      shadowColor: Colors.transparent,
      elevation: 0,
      insetPadding: insetPadding,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 360),
        child: GlassContainer(
          shape: const LiquidRoundedSuperellipse(borderRadius: 30),
          padding: EdgeInsets.zero,
          // 弹窗叠在被遮挡的页面文字上，透明度过高会让底层文字透出来干扰阅读；
          // 单独用更不透明的 90% 底色（仍保留轻微玻璃质感与折光边缘）。
          settings: popupGlassSettings(context),
          useOwnLayer: true,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (icon != null)
                Padding(
                  padding: const EdgeInsets.only(top: 18),
                  child: Center(child: icon),
                ),
              if (title != null)
                Padding(
                  padding: titlePadding,
                  child: DefaultTextStyle(
                    style: titleStyle,
                    child: title!,
                  ),
                ),
              if (content != null)
                Flexible(
                  child: Padding(
                    padding: contentPadding,
                    child: DefaultTextStyle(
                      style: bodyStyle,
                      child: scrollable
                          ? SingleChildScrollView(child: content)
                          : content!,
                    ),
                  ),
                ),
              if (actions != null && actions!.isNotEmpty)
                Padding(
                  padding: actionsPadding,
                  child: Row(
                    mainAxisAlignment: actionsAlignment ?? MainAxisAlignment.end,
                    children: [
                      for (int i = 0; i < actions!.length; i++) ...[
                        if (i > 0) const SizedBox(width: 4),
                        actions![i],
                      ],
                    ],
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// 玻璃底部弹窗：自带的玻璃面板 + 安全区 + 键盘避让。
///
/// 用法：
/// ```dart
/// await showGlassSheet<void>(
///   context: context,
///   builder: (ctx) => Column(mainAxisSize: MainAxisSize.min, children: [...]),
/// );
/// ```
Future<T?> showGlassSheet<T>({
  required BuildContext context,
  required WidgetBuilder builder,
  EdgeInsetsGeometry padding = const EdgeInsets.fromLTRB(20, 18, 20, 18),
  bool isDismissible = true,
  bool enableDrag = true,
  bool isScrollControlled = true,
  Color? barrierColor,
}) {
  return showModalBottomSheet<T>(
    context: context,
    isScrollControlled: isScrollControlled,
    isDismissible: isDismissible,
    enableDrag: enableDrag,
    useSafeArea: false,
    backgroundColor: Colors.transparent,
    elevation: 0,
    barrierColor: barrierColor ?? Colors.black.withValues(alpha: 0.28),
    builder: (ctx) {
      final bottomInset = MediaQuery.viewInsetsOf(ctx).bottom;
      return Padding(
        padding: EdgeInsets.only(bottom: bottomInset),
        child: SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
            child: GlassContainer(
              shape: const LiquidRoundedSuperellipse(borderRadius: 32),
              padding: padding,
              // 底部弹窗同样压在原页面内容上，使用 90% 不透明底色保证文字可读
              settings: popupGlassSettings(ctx),
              useOwnLayer: true,
              child: Builder(builder: builder),
            ),
          ),
        ),
      );
    },
  );
}

/// 轻量「玻璃感」填充色：不跑着色器，适合日历小格子、标签等大量重复的小色块。
///
/// 卡片本身已经接近实色（约 88% 不透明），浅色模式下若还用白色半透明叠加，
/// 小色块会几乎看不见；浅色改为极淡的中性灰（与 appInset 的约定一致），
/// 深色保持白色微透。
Color glassFill(BuildContext context) {
  final dark = Theme.of(context).brightness == Brightness.dark;
  return dark
      ? Colors.white.withValues(alpha: 0.10)
      : Colors.black.withValues(alpha: 0.045);
}

/// 轻量「玻璃感」描边色（配合 [glassFill] 使用）。
///
/// 只保留很轻的一圈中性轮廓，避免在浅色卡片上出现明显的边线。
Color glassStroke(BuildContext context) {
  final dark = Theme.of(context).brightness == Brightness.dark;
  return dark
      ? Colors.white.withValues(alpha: 0.12)
      : Colors.black.withValues(alpha: 0.07);
}

/// 平铺卡片的半透明底色：不用液态玻璃着色器与描边，只保留玻璃感的透明度。
///
/// 用于待办、笔记列表等改为「平铺样式」的卡片（直接铺在壁纸上）：
/// 深色为白色 10%，浅色为白色 58%，背景光斑仍能微微透出来。
Color glassFlatFill(BuildContext context) {
  final dark = Theme.of(context).brightness == Brightness.dark;
  return dark
      ? Colors.white.withValues(alpha: 0.10)
      : Colors.white.withValues(alpha: 0.58);
}
