import 'package:cabbbage/components/my_button.dart';
import 'package:cabbbage/components/my_textfield.dart';
import 'package:cabbbage/theme/glass.dart';
import 'package:cabbbage/theme/app_colors.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';

class MyBottomSheet extends StatelessWidget {
  const MyBottomSheet(
      {super.key,
      required this.title,
      required this.text,
      required this.onPressed,
      required this.controller});
  final String title, text;
  final void Function() onPressed;
  final TextEditingController controller;
  @override
  Widget build(BuildContext context) {
    return GlassPanel(
      padding: const EdgeInsets.all(25),
      margin: const EdgeInsets.fromLTRB(16, 16, 16, 24),
      borderRadius: 32,
      // 底部弹窗底色用 90% 不透明，避免底层页面文字透出干扰阅读
      settings: popupGlassSettings(context),
      useOwnLayer: true,
      child: Column(
        mainAxisSize: MainAxisSize.min, //Column根据子控件自动调高度
        children: [
          Text(
            title,
            style: const TextStyle(fontSize: 18),
          ),
          const SizedBox(
            height: 20,
          ),
          MyTextField(
            controller: controller,
            text: text,
          ),
          const SizedBox(
            height: 20,
          ),
          Row(
            children: [
              Expanded(
                  child: MyButton(text: "取消", onPressed: () => Get.back())),
              const SizedBox(
                width: 15,
              ),
              Expanded(
                  child: MyButton(
                      text: "确定",
                      color: kAccentGreen.fill(context),
                      textColor: kAccentGreen.on(context),
                      onPressed: onPressed)),
            ],
          ),
        ],
      ),
    );
  }
}
