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

  /// 圆形选择框（未完成：灰色空心圆；已完成：主题绿实心圆 + 对勾）。
  /// 点击区域固定 32×32，与下方文字首行的对齐基准 `_checkboxSize` 一致。
  static const double _checkboxSize = 32;
  static const double _circleSize = 20;
  static const double _fullTextLineHeight = 1.35;

  void _toggle() {
    Get.find<Database>().changeCabId(noteId, taskCompleted ? 0 : 1);
  }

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
        Semantics(
          button: true,
          checked: taskCompleted,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: _toggle,
            child: SizedBox(
              width: _checkboxSize,
              height: _checkboxSize,
              child: Center(
                child: AnimatedContainer(
                  key: const ValueKey('my-checkbox-circle'),
                  duration: const Duration(milliseconds: 180),
                  curve: Curves.easeOut,
                  width: _circleSize,
                  height: _circleSize,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: taskCompleted
                        ? kAccentGreen.fill(context)
                        : Colors.transparent,
                    border: Border.all(
                      width: 1.6,
                      color: taskCompleted
                          ? kAccentGreen.fill(context)
                          : appSub(context),
                    ),
                  ),
                  child: taskCompleted
                      ? Icon(
                          Icons.check_rounded,
                          size: 15,
                          color: kAccentGreen.on(context),
                        )
                      : null,
                ),
              ),
            ),
          ),
        ),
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