import 'package:cabbbage/theme/app_colors.dart';
import 'package:cabbbage/theme/glass.dart';
import 'package:flutter/material.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';

/// 待办新增 / 编辑弹窗。
///
/// 视觉重点放在待办内容本身：小号灰色标题 + 大号输入框，
/// 底部「取消」为灰色按钮、「保存」为绿色强调按钮。
/// 保存时返回去掉首尾空白后的文字；取消或点遮罩关闭返回 null。
Future<String?> showTodoEditorDialog(
  BuildContext context, {
  String initialText = '',
  bool isEdit = false,
}) {
  return showDialog<String>(
    context: context,
    builder: (ctx) => _TodoEditorDialog(
      initialText: initialText,
      isEdit: isEdit,
    ),
  );
}

class _TodoEditorDialog extends StatefulWidget {
  const _TodoEditorDialog({
    required this.initialText,
    required this.isEdit,
  });

  final String initialText;
  final bool isEdit;

  @override
  State<_TodoEditorDialog> createState() => _TodoEditorDialogState();
}

class _TodoEditorDialogState extends State<_TodoEditorDialog> {
  late final TextEditingController _controller;
  String? _error;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(text: widget.initialText);
    // 编辑已有待办时光标放到文字末尾，方便直接修改
    _controller.selection =
        TextSelection.collapsed(offset: _controller.text.length);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _submit() {
    final text = _controller.text.trim();
    if (text.isEmpty) {
      setState(() => _error = '待办内容不能为空');
      return;
    }
    Navigator.pop(context, text);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    // 强调色统一取调色板的品牌绿：日间深绿底白字、夜间标准绿底深色字
    final saveBg = kAccentGreen.fill(context);
    final saveFg = kAccentGreen.on(context);
    // 取消按钮：中性灰、低存在感
    final cancelBg = scheme.primary;
    final cancelFg = appSub(context);
    final inputBg = glassFill(context);
    final borderGrey = glassStroke(context);
    final errorColor = appDanger(context);
    final ink = scheme.inversePrimary;

    final inputBorder = OutlineInputBorder(
      borderRadius: BorderRadius.circular(14),
      borderSide: BorderSide(color: borderGrey, width: 1.2),
    );

    return Dialog(
      backgroundColor: Colors.transparent,
      surfaceTintColor: Colors.transparent,
      shadowColor: Colors.transparent,
      elevation: 0,
      insetPadding: const EdgeInsets.symmetric(horizontal: 28),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 360),
        child: GlassContainer(
          shape: const LiquidRoundedSuperellipse(borderRadius: 28),
          padding: const EdgeInsets.fromLTRB(20, 20, 20, 18),
          // 弹窗底色用 90% 不透明，避免底层页面文字透出干扰输入
          settings: popupGlassSettings(context),
          useOwnLayer: true,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // 标题弱化：小字号、灰色，把视觉重点让给输入框
              Text(
                widget.isEdit ? '编辑待办' : '添加待办',
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w500,
                  color: scheme.tertiary,
                ),
              ),
              const SizedBox(height: 10),
              // 输入框放大强调：18 号字、宽裕的内边距，最多 4 行自动换行
              TextField(
                controller: _controller,
                autofocus: true,
                minLines: 1,
                maxLines: 4,
                textInputAction: TextInputAction.done,
                onSubmitted: (_) => _submit(),
                onChanged: (_) {
                  if (_error != null) setState(() => _error = null);
                },
                cursorColor: saveBg,
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w500,
                  height: 1.4,
                  color: ink,
                ),
                decoration: InputDecoration(
                  isDense: true,
                  filled: true,
                  fillColor: inputBg,
                  hintStyle: TextStyle(
                    fontSize: 18,
                    height: 1.4,
                    color: scheme.tertiary.withValues(alpha: 0.75),
                  ),
                  errorText: _error,
                  errorStyle: TextStyle(fontSize: 12, color: errorColor),
                  contentPadding:
                      const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                  border: inputBorder,
                  enabledBorder: inputBorder,
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14),
                    borderSide: BorderSide(color: saveBg, width: 1.8),
                  ),
                  errorBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14),
                    borderSide: BorderSide(color: errorColor, width: 1.2),
                  ),
                  focusedErrorBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14),
                    borderSide: BorderSide(color: errorColor, width: 1.8),
                  ),
                ),
              ),
              const SizedBox(height: 18),
              Row(
                children: [
                  Expanded(
                    child: _DialogButton(
                      text: '取消',
                      backgroundColor: cancelBg,
                      foregroundColor: cancelFg,
                      fontWeight: FontWeight.w500,
                      onPressed: () => Navigator.pop(context),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: _DialogButton(
                      text: widget.isEdit ? '保存' : '添加',
                      backgroundColor: saveBg,
                      foregroundColor: saveFg,
                      fontWeight: FontWeight.w700,
                      onPressed: _submit,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _DialogButton extends StatelessWidget {
  const _DialogButton({
    required this.text,
    required this.backgroundColor,
    required this.foregroundColor,
    required this.fontWeight,
    required this.onPressed,
  });

  final String text;
  final Color backgroundColor;
  final Color foregroundColor;
  final FontWeight fontWeight;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return FilledButton(
      onPressed: onPressed,
      style: FilledButton.styleFrom(
        backgroundColor: backgroundColor,
        foregroundColor: foregroundColor,
        elevation: 0,
        minimumSize: const Size.fromHeight(48),
        padding: const EdgeInsets.symmetric(horizontal: 12),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        textStyle: TextStyle(fontSize: 16, fontWeight: fontWeight),
      ),
      child: Text(text),
    );
  }
}
