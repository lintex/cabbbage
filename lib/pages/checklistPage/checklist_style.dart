import 'package:flutter/material.dart';

/// 参赛清单统一视觉：沿用全局清爽绿作为强调色，卡片跟随日夜主题。
const Color kKitGreen = Color(0xFF8BC34A);
const Color kKitGreenBright = Color(0xFFA8D86B);
const Color kKitGreenDeep = Color(0xFF4E7D22);

bool kitDark(BuildContext context) =>
    Theme.of(context).brightness == Brightness.dark;

/// 强调文字 / 图标 / 拖拽线的绿色（浅色模式加深，保证对比度）。
Color kitAccent(BuildContext context) =>
    kitDark(context) ? kKitGreenBright : kKitGreenDeep;

/// 强调色上的前景色（浅色模式白字，深色模式深色字）。
Color kitOnAccent(BuildContext context) =>
    kitDark(context) ? const Color(0xFF1D2910) : Colors.white;

/// 卡片底色（与旧版一致的灰卡片）。
Color kitCard(BuildContext context) => Theme.of(context).colorScheme.primary;

/// 卡片内部更浅/更深的嵌入区域底色。
Color kitInset(BuildContext context) => kitDark(context)
    ? Colors.white.withOpacity(0.04)
    : Colors.black.withOpacity(0.035);

/// 细分割线 / 卡片描边。
Color kitLine(BuildContext context) => kitDark(context)
    ? Colors.white.withOpacity(0.07)
    : Colors.black.withOpacity(0.07);

/// 进度环 / 进度条轨道。
Color kitTrack(BuildContext context) => kitDark(context)
    ? Colors.white.withOpacity(0.08)
    : Colors.black.withOpacity(0.08);

Color kitInk(BuildContext context) =>
    Theme.of(context).colorScheme.inversePrimary;

Color kitSub(BuildContext context) => Theme.of(context).colorScheme.tertiary;

/// 绿色浅底（选中态、提示底色、目标分类高亮）。
Color kitAccentSoft(BuildContext context) =>
    kKitGreen.withOpacity(kitDark(context) ? 0.20 : 0.18);

/// 删除等危险操作的提示色。
Color kitDanger(BuildContext context) => kitDark(context)
    ? const Color(0xFFEF8B82)
    : const Color(0xFFC24A3F);

/// 拖动时的浮层卡片底色（比普通卡片更亮 / 更白一点）。
Color kitGhostBg(BuildContext context) => Color.alphaBlend(
      Colors.white.withOpacity(kitDark(context) ? 0.10 : 0.72),
      kitCard(context),
    );

/// 分类标题右侧的进度胶囊：未开始灰、进行中绿字浅底、全部完成实心绿。
class KitCountChip extends StatelessWidget {
  const KitCountChip({
    super.key,
    required this.checked,
    required this.total,
  });

  final int checked;
  final int total;

  @override
  Widget build(BuildContext context) {
    final dark = kitDark(context);
    final allDone = total > 0 && checked >= total;
    final partial = checked > 0 && !allDone;
    final Color bg;
    final Color fg;
    if (allDone) {
      bg = kitAccent(context);
      fg = kitOnAccent(context);
    } else if (partial) {
      bg = kitAccentSoft(context);
      fg = kitAccent(context);
    } else {
      bg = dark ? Colors.white.withOpacity(0.06) : Colors.black.withOpacity(0.05);
      fg = kitSub(context);
    }
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        '$checked/$total',
        style: TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w700,
          color: fg,
          height: 1.2,
          fontFeatures: const [FontFeature.tabularFigures()],
        ),
      ),
    );
  }
}

/// 拖动分类时跟随手指的浮层卡片。
class KitPanelGhost extends StatelessWidget {
  const KitPanelGhost({
    super.key,
    required this.width,
    required this.title,
    required this.checked,
    required this.total,
  });

  final double width;
  final String title;
  final int checked;
  final int total;

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: Transform.scale(
        scale: 1.025,
        child: Material(
          color: Colors.transparent,
          child: SizedBox(
            width: width,
            child: Container(
              padding: const EdgeInsets.fromLTRB(10, 10, 12, 10),
              decoration: BoxDecoration(
                color: kitGhostBg(context),
                borderRadius: BorderRadius.circular(20),
                border: Border.all(
                  color: kitAccent(context).withOpacity(0.65),
                  width: 1.4,
                ),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withOpacity(kitDark(context) ? 0.42 : 0.22),
                    blurRadius: 22,
                    offset: const Offset(0, 10),
                  ),
                ],
              ),
              child: Row(
                children: [
                  Icon(Icons.drag_indicator_rounded,
                      size: 20, color: kitAccent(context)),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 15.5,
                        fontWeight: FontWeight.w700,
                        color: kitInk(context),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  KitCountChip(checked: checked, total: total),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// 拖动物品时跟随手指的浮层行。
class KitItemGhost extends StatelessWidget {
  const KitItemGhost({
    super.key,
    required this.width,
    required this.name,
    required this.checked,
  });

  final double width;
  final String name;
  final bool checked;

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: Transform.scale(
        scale: 1.025,
        child: Material(
          color: Colors.transparent,
          child: SizedBox(
            width: width,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
              decoration: BoxDecoration(
                color: kitGhostBg(context),
                borderRadius: BorderRadius.circular(13),
                border: Border.all(
                  color: kitAccent(context).withOpacity(0.65),
                  width: 1.4,
                ),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withOpacity(kitDark(context) ? 0.42 : 0.22),
                    blurRadius: 20,
                    offset: const Offset(0, 8),
                  ),
                ],
              ),
              child: Row(
                children: [
                  Container(
                    width: 21,
                    height: 21,
                    decoration: BoxDecoration(
                      color: checked ? kKitGreen : Colors.transparent,
                      borderRadius: BorderRadius.circular(6),
                      border: Border.all(
                        color: checked
                            ? kKitGreen
                            : kitSub(context).withOpacity(0.65),
                        width: 1.6,
                      ),
                    ),
                    child: checked
                        ? const Icon(Icons.check_rounded,
                            size: 15, color: Color(0xFF1F2912))
                        : null,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      name,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 14.5,
                        fontWeight: FontWeight.w500,
                        height: 1.3,
                        color: kitInk(context),
                      ),
                    ),
                  ),
                  const SizedBox(width: 6),
                  Icon(Icons.drag_indicator_rounded,
                      size: 20, color: kitAccent(context)),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}