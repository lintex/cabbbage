import 'package:cabbbage/models/database.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';

class MyCheckbox extends StatelessWidget {
  const MyCheckbox(
      {super.key,
      required this.taskCompleted,
      required this.noteId,
      required this.text,
      this.fullText = false});
  final bool taskCompleted;
  final int noteId;
  final String text;

  /// true 时完整展示全部文字（自动换行，不限制行数、不省略）；
  /// 默认 false 保持仪表盘等处单行省略的紧凑样式。
  final bool fullText;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment:
          fullText ? CrossAxisAlignment.start : CrossAxisAlignment.center,
      children: [
        Checkbox(
            // materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
            activeColor: Colors.lightGreen.shade400,
            // checkColor: Colors.lightGreen.shade800,
            side: WidgetStateBorderSide.resolveWith(
              (Set<WidgetState> states) {
                if (states.contains(WidgetState.selected)) {
                  //修改勾选时边框颜色
                  return BorderSide(
                      width: 2, color: Colors.lightGreen.shade400);
                }
                //修改默认边框颜色
                return const BorderSide(width: 2, color: Colors.grey);
              },
            ),
            value: taskCompleted,
            onChanged: (b) {
              Get.find<Database>().changeCabId(noteId, taskCompleted ? 0 : 1);
            }),
        Expanded(
            child: Padding(
          padding: EdgeInsets.only(top: fullText ? 13 : 0),
          child: Text(
            fullText ? text : text.replaceAll('\n', ' '),
            style: TextStyle(
              decoration: taskCompleted
                  ? TextDecoration.lineThrough //显示删除线
                  : TextDecoration.none,
              height: fullText ? 1.35 : null,
            ),
            softWrap: fullText ? true : null,
            maxLines: fullText ? null : 1,
            overflow: fullText ? TextOverflow.visible : TextOverflow.ellipsis,
          ),
        )),
      ],
    );
  }
}
