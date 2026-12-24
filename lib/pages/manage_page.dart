import 'package:cabbbage/components/my_app_bar.dart';
import 'package:cabbbage/components/my_button.dart';
import 'package:cabbbage/components/my_quote_footer.dart';
import 'package:cabbbage/tools/app_version.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';

class ManagePage extends StatelessWidget {
  const ManagePage({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
        appBar: const MyAppBar(title: "管理页面"),
        body: SingleChildScrollView(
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
              ),
              // 随机语录：页面内容最后一项，随页面滚动
              const MyQuoteFooter(padding: EdgeInsets.fromLTRB(0, 28, 0, 0)),
            ],
          ),
        ));
  }
}
