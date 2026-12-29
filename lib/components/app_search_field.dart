import 'package:cabbbage/theme/app_colors.dart';
import 'package:cabbbage/theme/glass.dart';
import 'package:flutter/material.dart';

/// 全局统一的液态玻璃搜索框（仪表盘全局搜索 / 笔记页搜索共用）：
/// 左侧搜索图标 + 输入区 + 输入后出现的清空按钮（44dp 触控区）。
/// 按全 App 约定不显示占位提示文字，无障碍名称通过 Semantics 提供。
class AppSearchField extends StatelessWidget {
  const AppSearchField({
    super.key,
    required this.controller,
    required this.onChanged,
    this.focusNode,
    this.accent = kAccentGreen,
    this.semanticLabel = '搜索',
    this.autofocus = false,
  });

  final TextEditingController controller;
  final ValueChanged<String> onChanged;
  final FocusNode? focusNode;
  final AppAccent accent;
  final String semanticLabel;
  final bool autofocus;

  @override
  Widget build(BuildContext context) {
    final ink = appInk(context);
    final sub = appSub(context);
    final radius = BorderRadius.circular(16);
    return ValueListenableBuilder<TextEditingValue>(
      valueListenable: controller,
      builder: (context, value, _) {
        final hasText = value.text.isNotEmpty;
        return Container(
          height: 48,
          decoration: BoxDecoration(
            color: glassFill(context),
            borderRadius: radius,
            border: Border.all(color: glassStroke(context), width: 1),
          ),
          child: Row(
            children: [
              const SizedBox(width: 12),
              Icon(Icons.search_rounded, size: 20, color: sub),
              const SizedBox(width: 8),
              Expanded(
                child: Semantics(
                  label: semanticLabel,
                  textField: true,
                  child: TextField(
                    controller: controller,
                    focusNode: focusNode,
                    autofocus: autofocus,
                    onChanged: onChanged,
                    textInputAction: TextInputAction.search,
                    style: TextStyle(fontSize: 15, color: ink),
                    cursorColor: accent.ink(context),
                    decoration: const InputDecoration(
                      isCollapsed: true,
                      border: InputBorder.none,
                      contentPadding: EdgeInsets.symmetric(vertical: 12),
                    ),
                  ),
                ),
              ),
              if (hasText)
                Semantics(
                  button: true,
                  label: '清空搜索',
                  excludeSemantics: true,
                  child: Material(
                    color: Colors.transparent,
                    shape: const CircleBorder(),
                    clipBehavior: Clip.antiAlias,
                    child: InkWell(
                      onTap: () {
                        controller.clear();
                        onChanged('');
                      },
                      child: SizedBox(
                        width: 44,
                        height: 44,
                        child: Icon(Icons.close_rounded, size: 19, color: sub),
                      ),
                    ),
                  ),
                )
              else
                const SizedBox(width: 8),
            ],
          ),
        );
      },
    );
  }
}