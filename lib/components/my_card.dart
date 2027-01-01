import 'package:cabbbage/components/my_button.dart';
import 'package:cabbbage/components/my_card_content.dart';
import 'package:cabbbage/components/my_divider.dart';
import 'package:cabbbage/models/database.dart';
import 'package:cabbbage/models/note.dart';
import 'package:cabbbage/theme/app_colors.dart';
import 'package:cabbbage/theme/glass.dart';
import 'package:clipboard/clipboard.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:vibration/vibration.dart';

class MyCard extends StatelessWidget {
  const MyCard({
    super.key,
    required this.note,
    this.highlightQuery = '',
    this.highlightColor,
  });
  final Note note;

  /// 搜索关键词：非空时卡片正文中命中的文字高亮显示（搜索结果用）
  final String highlightQuery;
  final Color? highlightColor;

  // 图片笔记（旧版）/ 仅图片无文字的笔记没有可分享的文字内容
  bool get _canShare => note.cabId != 8 && note.text.trim().isNotEmpty;

  void _openShare() {
    Get.toNamed('/shareNote', arguments: note);
  }

  @override
  Widget build(BuildContext context) {
    // 平铺样式：不用液态玻璃着色器与描边，只保留半透明底色
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.fromLTRB(20, 10, 20, 10),
      padding: const EdgeInsets.fromLTRB(12, 10, 10, 10),
      decoration: BoxDecoration(
        color: glassFlatFill(context),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Stack(
        children: [
          // 只有标记为「喜欢」的笔记才显示右下角红心
          if (note.isLiked)
            Positioned(
              right: 0,
              bottom: 0,
              child: Transform.rotate(
                angle: -3.14 / 4,
                child: Icon(
                  Icons.favorite,
                  color: kAccentPink.base.withValues(alpha: 0.4),
                  size: 20,
                ),
              ),
            ),
          GestureDetector(
            behavior: HitTestBehavior.opaque,
            // 单击打开笔记详情页，双击直接进入编辑页
            onTap: () => Get.toNamed('/noteDetail', arguments: note),
            onDoubleTap: () => Get.toNamed('/editNote', arguments: note),
            // 长按弹出 bottomSheet
            onLongPress: () {
              Vibration.vibrate(duration: 100); // 震动一下
              showGlassSheet<void>(
                context: context,
                padding: const EdgeInsets.all(25),
                builder: (ctx) => Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (_canShare) ...[
                      SizedBox(
                          width: double.infinity,
                          child: MyButton(
                              text: "分享",
                              onPressed: () {
                                Get.back();
                                _openShare();
                              })),
                      const SizedBox(height: 10),
                    ],
                    SizedBox(
                        width: double.infinity,
                        child: MyButton(
                            text: "复制",
                            onPressed: () {
                              FlutterClipboard.copy(note.text).then((value) =>
                                  debugPrint(
                                      'The contents of the note have been copied！'));
                              Get.back();
                              Get.snackbar("success", "笔记内容已复制到剪贴板！");
                            })),
                    const SizedBox(height: 10),
                    SizedBox(
                        width: double.infinity,
                        child: MyButton(
                            text: "删除",
                            textColor: appDanger(context),
                            onPressed: () {
                              Get.find<Database>().deleteNote(note.id);
                              Get.back();
                              Get.snackbar("success", "笔记删除成功！");
                            })),
                    const MyDivider(),
                    SizedBox(
                        width: double.infinity,
                        child:
                            MyButton(text: "取消", onPressed: () => Get.back())),
                  ],
                ),
              );
            },
            // * 内容
            child: Padding(
              padding: const EdgeInsets.fromLTRB(0, 0, 15, 0),
              child: MyCardContent(
                note: note,
                highlightQuery: highlightQuery,
                highlightColor: highlightColor,
              ),
            ),
          ),
          // 显示右上角菜单（置顶 / 喜欢 / 分享）
          Align(
            alignment: Alignment.topRight,
            child: PopupMenuButton(
              itemBuilder: (BuildContext context) {
                return [
                  note.cabId == 255
                      ? const PopupMenuItem(
                          value: "cancelSetTop",
                          child: Row(
                            children: [
                              Icon(
                                Icons.get_app_rounded,
                                size: 18,
                              ),
                              SizedBox(
                                width: 5,
                              ),
                              Text("取消置顶"),
                            ],
                          ),
                        )
                      : const PopupMenuItem(
                          value: "setTop",
                          child: Row(
                            children: [
                              Icon(
                                Icons.publish_rounded,
                                size: 18,
                              ),
                              SizedBox(
                                width: 5,
                              ),
                              Text("置顶"),
                            ],
                          ),
                        ),
                  PopupMenuItem(
                    value: "like",
                    child: Row(
                      children: [
                        Icon(
                          note.isLiked
                              ? Icons.favorite_rounded
                              : Icons.favorite_border_rounded,
                          size: 18,
                          color: note.isLiked ? kAccentPink.ink(context) : null,
                        ),
                        const SizedBox(
                          width: 5,
                        ),
                        Text(note.isLiked ? "取消喜欢" : "标记喜欢"),
                      ],
                    ),
                  ),
                  if (_canShare)
                    const PopupMenuItem(
                      value: "share",
                      child: Row(
                        children: [
                          Icon(
                            Icons.share_rounded,
                            size: 18,
                          ),
                          SizedBox(
                            width: 5,
                          ),
                          Text("分享"),
                        ],
                      ),
                    ),
                ];
              },
              onSelected: (Object object) {
                switch (object) {
                  case "setTop":
                    Get.find<Database>().setTopNote(note.id);
                    Get.snackbar("success", "笔记置顶成功！");
                    break;
                  case "cancelSetTop":
                    Get.find<Database>().cancelTopNote(note.id);
                    Get.snackbar("success", "笔记取消置顶成功！");
                    break;
                  case "like":
                    final willLike = !note.isLiked;
                    Get.find<Database>().toggleLikeNote(note.id);
                    Get.snackbar("success", willLike ? "已标记喜欢！" : "已取消喜欢！",
                        duration: const Duration(seconds: 1));
                    break;
                  case "share":
                    // 分享笔记：进入图片模板分享页
                    _openShare();
                    break;
                  default:
                }
              },
              color: Theme.of(context).colorScheme.primary,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
                side: BorderSide.none,
              ),
              // 下面只能用child，不能用icon不然会有默认边距，而且去不掉
              child: note.cabId == 255
                  ? Icon(
                      Icons.push_pin,
                      color: appSub(context),
                      size: 15,
                    )
                  : Icon(
                      Icons.more_vert,
                      color: appSub(context),
                      size: 15,
                    ),
            ),
          ),
        ],
      ),
    );
  }
}