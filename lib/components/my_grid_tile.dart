import 'package:cabbbage/theme/app_colors.dart';
import 'package:flutter/material.dart';

//全部功能页面自定义GridTile：圆角色块图标 + 标题，带按压反馈与无障碍语义。
class MyGridTile extends StatelessWidget {
  const MyGridTile(
      {super.key,
      required this.title,
      required this.onPressed,
      required this.icon,
      this.accent = kAccentGreen});

  final void Function()? onPressed;
  final String title; //按钮下方文字及提示
  final IconData icon; //默认图标

  /// 模块强调色（与抽屉、仪表盘保持同一套映射）。
  final AppAccent accent;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: title,
      excludeSemantics: true,
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(14),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onPressed,
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: accent.tint(context, lightAlpha: 0.12, darkAlpha: 0.20),
                  borderRadius: BorderRadius.circular(13),
                ),
                child: Icon(icon, size: 22, color: accent.ink(context)),
              ),
              const SizedBox(height: 6),
              Text(
                title,
                style: TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w500,
                  color: appInk(context),
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              )
            ],
          ),
        ),
      ),
    );
  }
}
