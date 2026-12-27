import 'package:flutter/material.dart';
import 'package:get/get.dart';

class MyPaceCalculateTextField extends StatelessWidget {
  const MyPaceCalculateTextField(
      {super.key, required this.text, required this.controller});
  final String text;
  final TextEditingController controller;

  @override
  Widget build(BuildContext context) {
    return TextField(
      onTap: () {
        if (controller.text == "0") {
          controller.text = "";
        }
      },
      onTapOutside: (event) {
        if (controller.text == "") {
          controller.text = "0";
        }
      },
      onChanged: (value) {
        if (RegExp(r'^\d{1,2}$').hasMatch(value)) {
          final n = int.tryParse(value);
          if (n != null && n > 59) {
            controller.text = "59";
          }
        } else if (value.isNotEmpty) {
          controller.text = '';
          Get.snackbar("error", "只能输入 0-59 的两位数字！");
        }
      },
      controller: controller,
      keyboardType: TextInputType.number,
      textInputAction: TextInputAction.go,

      // errorText:_hourErrorText.isEmpty ? null : "6小时关门"

      decoration: InputDecoration(
        focusedBorder: OutlineInputBorder(
          borderSide: BorderSide(color: Theme.of(context).focusColor, width: 2),
          borderRadius: const BorderRadius.all(Radius.circular(10)),
        ),
        contentPadding: const EdgeInsets.fromLTRB(20, 5, 10, 5),
        // 直接设置border 不起作用
        border: const OutlineInputBorder(
            borderRadius: BorderRadius.all(Radius.circular(12))),
        enabledBorder: OutlineInputBorder(
            borderSide:
                BorderSide(color: Theme.of(context).focusColor, width: 1),
            borderRadius: const BorderRadius.all(Radius.circular(12))),
        labelText: text,
        labelStyle: TextStyle(color: Theme.of(context).focusColor),
        // hintStyle: const TextStyle(color: Colors.green),
      ),
    );
  }
}
