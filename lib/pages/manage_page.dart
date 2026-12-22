import 'package:cabbbage/controllers/settings_controller.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:get_storage/get_storage.dart';
import 'package:cabbbage/components/my_app_bar.dart';
import 'package:cabbbage/components/my_button.dart';
import 'package:cabbbage/components/my_textfield2.dart';

class ManagePage extends StatelessWidget {
  const ManagePage({super.key});

  @override
  Widget build(BuildContext context) {
    // 读取版本号
    GetStorage box = GetStorage();
    final SettingsController sc = Get.isRegistered<SettingsController>()
        ? Get.find<SettingsController>()
        : Get.put(SettingsController());

    final versionController = TextEditingController();
    versionController.text = (box.read('version') ?? '').toString();
    final buildNameController = TextEditingController();
    buildNameController.text = (box.read('buildName') ?? '').toString();
    final buildNumberController = TextEditingController();
    buildNumberController.text = (box.read('buildNumber') ?? 0).toString();

    return Scaffold(
        appBar: const MyAppBar(title: "管理页面"),
        body: Padding(
          padding: const EdgeInsets.all(20.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              MyTextFieldWithLabel(
                controller: versionController,
                hintText: '输入版本号',
                labelText: 'version',
              ),
              const SizedBox(
                height: 20,
              ),
              MyTextFieldWithLabel(
                controller: buildNameController,
                hintText: '输入版本号',
                labelText: 'buildName',
              ),
              const SizedBox(
                height: 20,
              ),
              MyTextFieldWithLabel(
                controller: buildNumberController,
                hintText: '输入版本号',
                labelText: 'buildNumber',
              ),
              const SizedBox(
                height: 20,
              ),
              Row(
                children: [
                  Expanded(
                    child: MyButton(
                        text: '保存',
                        color: Colors.lightGreen,
                        onPressed: () {
                          final buildNumber =
                              int.tryParse(buildNumberController.text.trim()) ?? 0;
                          box.write('version', versionController.text.trim());
                          box.write('buildName', buildNameController.text.trim());
                          box.write('buildNumber', buildNumber);
                          sc.setNewVersion(
                              versionController.text.trim(),
                              buildNameController.text.trim(),
                              buildNumber);
                          Get.snackbar('Success', "新版本号 写入成功！");
                        }),
                  ),
                  const SizedBox(
                    width: 20,
                  ),
                  Expanded(
                    child: MyButton(
                        text: '返回',
                        onPressed: () {
                          Get.back();
                        }),
                  ),
                ],
              )
            ],
          ),
        ));
  }
}
