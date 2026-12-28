import 'package:cabbbage/theme/app_colors.dart';
import 'package:flutter/material.dart';

/// 参赛清单统一视觉：全部取色自统一调色板（见 theme/app_colors.dart）。
/// 强调色 = 品牌绿。
const AppAccent kKitAccent = kAccentGreen;

bool kitDark(BuildContext context) => appIsDark(context);

/// 强调文字 / 图标 / 拖拽线的绿色（浅色模式加深，保证对比度）。
Color kitAccent(BuildContext context) => kKitAccent.ink(context);

/// 强调色上的前景色（浅色模式白字，深色模式深色字）。
Color kitOnAccent(BuildContext context) => kKitAccent.on(context);

/// 卡片底色（液态玻璃风格：半透明白）。
Color kitCard(BuildContext context) => appSurface(context);

/// 卡片内部更浅/更深的嵌入区域底色。
Color kitInset(BuildContext context) => appInset(context);

/// 细分割线 / 卡片描边。
Color kitLine(BuildContext context) => appLine(context);

Color kitInk(BuildContext context) => appInk(context);

Color kitSub(BuildContext context) => appSub(context);

/// 绿色浅底（选中态、提示底色、目标分类高亮）。
Color kitAccentSoft(BuildContext context) => kKitAccent.tint(context);

/// 删除等危险操作的提示色。
Color kitDanger(BuildContext context) => appDanger(context);

/// 拖动时的浮层卡片底色（比普通卡片更亮 / 更白一点）。
Color kitGhostBg(BuildContext context) => Color.alphaBlend(
      Colors.white.withValues(alpha: kitDark(context) ? 0.10 : 0.72),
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
    final allDone = total > 0 && checked >= total;
    final partial = checked > 0 && !allDone;
    final Color bg;
    final Color fg;
    if (allDone) {
      bg = kKitAccent.fill(context);
      fg = kitOnAccent(context);
    } else if (partial) {
      bg = kitAccentSoft(context);
      fg = kitAccent(context);
    } else {
      bg = appInset(context);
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
                  color: kitAccent(context).withValues(alpha: 0.65),
                  width: 1.4,
                ),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: kitDark(context) ? 0.42 : 0.22),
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
                  color: kitAccent(context).withValues(alpha: 0.65),
                  width: 1.4,
                ),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: kitDark(context) ? 0.42 : 0.22),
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
                      color: checked
                          ? kKitAccent.fill(context)
                          : Colors.transparent,
                      borderRadius: BorderRadius.circular(6),
                      border: Border.all(
                        color: checked
                            ? kKitAccent.fill(context)
                            : kitSub(context).withValues(alpha: 0.65),
                        width: 1.6,
                      ),
                    ),
                    child: checked
                        ? Icon(Icons.check_rounded,
                            size: 15, color: kKitAccent.on(context))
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