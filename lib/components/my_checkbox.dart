import 'dart:math' as math;

import 'package:cabbbage/models/database.dart';
import 'package:cabbbage/theme/app_colors.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';

class MyCheckbox extends StatelessWidget {
  const MyCheckbox({
    super.key,
    required this.taskCompleted,
    required this.noteId,
    required this.text,
    this.fullText = false,
    this.onTap,
  });

  final bool taskCompleted;
  final int noteId;
  final String text;

  /// true 时完整展示全部文字（自动换行，不限制行数、不省略）；
  /// 默认 false 保持仪表盘等处单行省略的紧凑样式。
  final bool fullText;

  /// 点击文字区域的回调（待办页点击文字进入编辑）。
  /// 为 null 时文字区域不响应点击。
  final VoidCallback? onTap;

  /// 主题中 materialTapTargetSize: shrinkWrap + visualDensity: compact
  /// 决定了 Checkbox 的布局尺寸为 32×32，可见方框 18×18 居中绘制。
  static const double _checkboxSize = 32;
  static const double _fullTextLineHeight = 1.35;

  @override
  Widget build(BuildContext context) {
    // 计算首行文字的实际高度（跟字体档位 / textScaler 同步变化），
    // 让选择框与第一行文字垂直居中对齐，不再用固定 top 偏移硬凑。
    final baseStyle = DefaultTextStyle.of(context).style;
    final fontSize = baseStyle.fontSize ?? 14;
    final scaledFontSize = MediaQuery.textScalerOf(context).scale(fontSize);
    final lineHeight = scaledFontSize * _fullTextLineHeight;
    final textTopPadding =
        fullText ? math.max(0.0, (_checkboxSize - lineHeight) / 2) : 0.0;

    final textWidget = Padding(
      padding: EdgeInsets.only(top: textTopPadding),
      child: Text(
        fullText ? text : text.replaceAll('\n', ' '),
        style: TextStyle(
          decoration: taskCompleted
              ? TextDecoration.lineThrough //显示删除线
              : TextDecoration.none,
          height: fullText ? _fullTextLineHeight : null,
        ),
        softWrap: fullText ? true : null,
        maxLines: fullText ? null : 1,
        overflow: fullText ? TextOverflow.visible : TextOverflow.ellipsis,
      ),
    );

    return Row(
      crossAxisAlignment:
          fullText ? CrossAxisAlignment.start : CrossAxisAlignment.center,
      children: [
        Checkbox(
            // 显式锁定为 shrinkWrap + compact：Checkbox 的命中尺寸 40-8=32，
            // 与下面 _checkboxSize=32 的对齐基准一致。否则浅色主题里配了、深色
            // 主题没配时会退回 48×48，选择框中心比文字低 8dp 变成不对齐。
            materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
            visualDensity: VisualDensity.compact,
            activeColor: kAccentGreen.fill(context),
            checkColor: kAccentGreen.on(context),
            side: WidgetStateBorderSide.resolveWith(
              (Set<WidgetState> states) {
                if (states.contains(WidgetState.selected)) {
                  //修改勾选时边框颜色
                  return BorderSide(
                      width: 2, color: kAccentGreen.fill(context));
                }
                //修改默认边框颜色
                return BorderSide(width: 2, color: appSub(context));
              },
            ),
            value: taskCompleted,
            onChanged: (b) {
              Get.find<Database>().changeCabId(noteId, taskCompleted ? 0 : 1);
            }),
        Expanded(
          child: onTap == null
              ? textWidget
              : GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: onTap,
                  child: textWidget,
                ),
        ),
      ],
    );
  }
}