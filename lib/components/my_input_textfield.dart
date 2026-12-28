import 'package:clipboard/clipboard.dart';
import 'package:cabbbage/theme/glass.dart';
import 'package:cabbbage/theme/app_colors.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';

class MyInputTextField extends StatelessWidget {
  const MyInputTextField({
    super.key,
    required this.controller,
    this.hintText = '',
    this.text = '',
    this.focusNode,
    this.header,
    // this.labelText = ''
  });
  final TextEditingController controller;
  final String hintText;
  final String text;
  final FocusNode? focusNode;

  /// 输入框内部的顶部内容（例如日记的添加时间），显示在输入框内左上角
  final Widget? header;
  // final String labelText;

  @override
  Widget build(BuildContext context) {
    // var roundBorder = OutlineInputBorder(
    //   borderSide: BorderSide(color: Theme.of(context).focusColor, width: 1),
    //   borderRadius: BorderRadius.circular(16),
    //   // borderSide: const BorderSide(style: BorderStyle.none)
    // );
    var noneBorder = OutlineInputBorder(
      borderSide: BorderSide.none,
      borderRadius: BorderRadius.circular(16),
    );
    // 设置初始文本
    if (text != '') {
      controller.text = text;
      // 将光标移动到文本的末尾
      controller.selection = TextSelection.fromPosition(TextPosition(
        affinity: TextAffinity.downstream,
        offset: controller.text.length,
      ));
    }

    final field = TextField(
      controller: controller,
      focusNode: focusNode,
      // autofocus: true,
      minLines: 1,
      maxLines: 5,
      cursorColor: kAccentGreen.ink(context),
      // enableInteractiveSelection: false, //不允许复制粘贴，避免安卓出现水滴状图标

      decoration: InputDecoration(
        isCollapsed: true, //根据文字大小调整输入框高度
        contentPadding: EdgeInsets.fromLTRB(
            15, header == null ? 10 : 3, 15, 10),
        // * border 和 enabledBorder都配置才能实现圆角无边框
        border: noneBorder,
        enabledBorder: noneBorder,
        filled: header == null, // * 有 header 时由外层容器统一填充底色
        fillColor: glassFill(context),
        focusedBorder: noneBorder,
        suffixIcon: GestureDetector(
            child: const Icon(Icons.paste_rounded),
            onTap: () {
              FlutterClipboard.paste().then((value) {
                if (value.trim() == '') {
                  Get.snackbar("error", "剪贴板内容为空！");
                } else {
                  controller.text = value.trim();
                  Get.snackbar("success", "笔记快捷添加成功！",
                      duration: const Duration(seconds: 1));
                }
              });
            }),
        // hitText 和 labelText 同时存在有些问题
        hintText: hintText,
        hintStyle:
            TextStyle(color: Theme.of(context).colorScheme.tertiary),
        // labelText: labelText,
        // labelStyle:
        //     TextStyle(color: Theme.of(context).colorScheme.inversePrimary),
      ),
    );

    if (header == null) return field;
    return Container(
      decoration: BoxDecoration(
        color: glassFill(context),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          header!,
          field,
        ],
      ),
    );
  }
}
