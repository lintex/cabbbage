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
/// 官方 iOS 27 预设为了还原「气泡」质感：
/// - 在垂直于光照轴的左右两侧保留 100% 强度的深色轮廓线（rimShade），
///   在浅色壁纸上会看成两条很显眼的竖边线；
/// - 玻璃底色只有约 53%（浅色）/ 12%（深色）不透明度，卡片过于通透，
///   背景光斑会透上来影响文字阅读。
///
/// 这里在官方 ios27 预设上统一微调（全局生效，GlassPanel / GlassBar /
/// GlassAlertDialog / showGlassSheet 等所有液态组件都会跟着变）：
/// - 去掉轮廓线 `rimShade`、`rimShadeEnds`，减弱边缘高光 `rimLight` 与
///   边缘折射带（`thickness` / `refractiveIndex` / `edgeAbsorption`），
///   让卡片四周只留柔和过渡，不再有左右边线；
/// - 提高底色不透明度（浅色为约 88% 的奶白、深色为约 88% 的深灰），
///   做出参考图那种偏实色、文字清晰的卡片；
/// - 用柔和的投影代替轮廓线，让卡片和壁纸之间有层次。
final GlassThemeData appGlassTheme = GlassThemeData(
  style: GlassStyle.ios27,
  light: GlassThemeVariant(
    settings: GlassThemeSettings.ios27Light.copyWith(
      // 约 88% 不透明的奶白，透出一点壁纸色调，但不再影响文字可读性
      glassColor: const Color(0xE3F6F7F9),
      // 减薄边缘折射带，避免卡片左右两侧出现一道明显的折射线
      thickness: 24,
      refractiveIndex: 1.15,
      edgeAbsorption: 0.015,
      // 去掉左右两侧的深色轮廓线，边缘高光也压低
      rimShade: 0,
      rimShadeEnds: 0,
      rimLight: 0.2,
      // 用柔和投影代替硬边线
      shadow: const [
        BoxShadow(
          color: Color(0x12000000),
          blurRadius: 16,
          offset: Offset(0, 6),
        ),
      ],
    ),
    quality: null,
    glowColors: GlassGlowColors.fallback,
  ),
  dark: GlassThemeVariant(
    settings: GlassThemeSettings.ios27Dark.copyWith(
      // 约 88% 不透明的深灰卡片
      glassColor: const Color(0xE026282D),
      thickness: 24,
      refractiveIndex: 1.15,
      edgeAbsorption: 0.015,
      rimShade: 0,
      rimShadeEnds: 0,
      rimLight: 0.25,
      shadow: const [
        BoxShadow(
          color: Color(0x33000000),
          blurRadius: 16,
          offset: Offset(0, 6),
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
    Color(0xFFF4F8F2),
    Color(0xFFEAF2FA),
    Color(0xFFF7F1E8),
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
                _glow(const Alignment(-1.0, -1.0), 430, const Color(0xFF1F5237), 0.62),
                _glow(const Alignment(1.0, -0.35), 400, const Color(0xFF1B3E6B), 0.55),
                _glow(const Alignment(-0.95, 0.85), 380, const Color(0xFF4A3A1D), 0.48),
                _glow(const Alignment(1.0, 1.0), 360, const Color(0xFF1F4A4A), 0.42),
              ]
            : [
                _glow(const Alignment(-1.0, -1.0), 430, const Color(0xFFB4E3C4), 0.62),
                _glow(const Alignment(1.0, -0.35), 400, const Color(0xFFB4D5F5), 0.55),
                _glow(const Alignment(-0.95, 0.85), 380, const Color(0xFFF6D8A4), 0.50),
                _glow(const Alignment(1.0, 1.0), 360, const Color(0xFFD8EFC2), 0.48),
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
