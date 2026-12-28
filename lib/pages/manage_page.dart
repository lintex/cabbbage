import 'package:cabbbage/components/my_app_bar.dart';
import 'package:cabbbage/components/my_button.dart';
import 'package:cabbbage/components/my_quote_footer.dart';
import 'package:cabbbage/theme/app_colors.dart';
import 'package:cabbbage/tools/app_version.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';
import 'package:get_storage/get_storage.dart';

/// 隐藏管理页：系统管理 / 测试相关（本地版本号、设备 UUID 等）。
class ManagePage extends StatefulWidget {
  const ManagePage({super.key});

  @override
  State<ManagePage> createState() => _ManagePageState();
}

class _ManagePageState extends State<ManagePage> {
  final GetStorage box = GetStorage();
  String _uuid = '';

  @override
  void initState() {
    super.initState();
    _uuid = (box.read('uuid') ?? '').toString();
  }

  Future<void> _copyUuid() async {
    if (_uuid.isEmpty) {
      Get.snackbar('提示', '暂无 UUID',
          duration: const Duration(seconds: 1),
          snackPosition: SnackPosition.BOTTOM);
      return;
    }
    await Clipboard.setData(ClipboardData(text: _uuid));
    Get.snackbar('已复制', 'UUID 已复制到剪贴板',
        duration: const Duration(seconds: 1),
        snackPosition: SnackPosition.BOTTOM);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final greyStyle =
        theme.textTheme.bodyMedium?.copyWith(color: appSub(context));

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
                    style: theme.textTheme.titleMedium,
                  );
                },
              ),
              const SizedBox(height: 12),
              Text(
                '版本号由安装包自动读取，无需手动设置。',
                style: greyStyle,
              ),
              const SizedBox(height: 24),
              Text(
                '设备 UUID',
                style: theme.textTheme.titleMedium,
              ),
              const SizedBox(height: 6),
              SelectableText(
                _uuid.isEmpty ? '暂无' : _uuid,
                style: theme.textTheme.bodyMedium,
              ),
              const SizedBox(height: 6),
              Text(
                '首次启动自动生成，仅保存在本机，用于排查问题时标识这台设备；不参与云端同步。',
                style: greyStyle,
              ),
              const SizedBox(height: 10),
              MyButton(
                text: '复制 UUID',
                onPressed: _copyUuid,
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