import 'package:cabbbage/components/my_app_bar.dart';
import 'package:cabbbage/components/my_button.dart';
import 'package:cabbbage/tools/app_version.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';

class ManagePage extends StatelessWidget {
  const ManagePage({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
        appBar: const MyAppBar(title: "管理页面"),
        body: Padding(
          padding: const EdgeInsets.all(20.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              FutureBuilder<String>(
                future: readAppVersion(),
                builder: (context, snapshot) {
                  final text = snapshot.hasError
                      ? '读取失败'
                      : (snapshot.data ?? '读取中…');
                  return Text(
                    '当前版本：$text',
                    style: Theme.of(context).textTheme.titleMedium,
                  );
                },
              ),
              const SizedBox(height: 12),
              Text(
                '版本号由安装包自动读取，无需手动设置。',
                style: Theme.of(context)
                    .textTheme
                    .bodyMedium
                    ?.copyWith(color: Colors.grey),
              ),
              const SizedBox(height: 24),
              Row(
                children: [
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
