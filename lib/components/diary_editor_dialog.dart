import 'package:cabbbage/theme/app_colors.dart';
import 'package:cabbbage/theme/glass.dart';
import 'package:flutter/material.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';

/// 新建日记弹窗的返回值：正文 + 添加时间（默认当前时间）。
class DiaryEditorResult {
  const DiaryEditorResult({required this.text, required this.time});

  final String text;
  final DateTime time;
}

/// 新建日记弹窗。
///
/// 视觉与「添加待办」弹窗保持一致：小号灰色标题 + 大号输入框，
/// 底部「取消」为灰色按钮、「添加」为绿色强调按钮。
/// 输入框左上角显示添加时间（默认当前时间），点击可修改时间。
/// 保存时返回去掉首尾空白后的正文与时间；取消或点遮罩关闭返回 null。
Future<DiaryEditorResult?> showDiaryEditorDialog(BuildContext context) {
  return showDialog<DiaryEditorResult>(
    context: context,
    builder: (ctx) => const _DiaryEditorDialog(),
  );
}

class _DiaryEditorDialog extends StatefulWidget {
  const _DiaryEditorDialog();

  @override
  State<_DiaryEditorDialog> createState() => _DiaryEditorDialogState();
}

class _DiaryEditorDialogState extends State<_DiaryEditorDialog> {
  final TextEditingController _controller = TextEditingController();
  late TimeOfDay _time;
  String? _error;

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    _time = TimeOfDay(hour: now.hour, minute: now.minute);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  String get _hm =>
      '${_time.hour.toString().padLeft(2, '0')}:${_time.minute.toString().padLeft(2, '0')}';

  Future<void> _pickTime() async {
    final picked = await showTimePicker(
      context: context,
      initialTime: _time,
      helpText: '选择日记时间',
      cancelText: '取消',
      confirmText: '确定',
    );
    if (picked != null && mounted) {
      setState(() => _time = picked);
    }
  }

  void _submit() {
    final text = _controller.text.trim();
    if (text.isEmpty) {
      setState(() => _error = '日记内容不能为空');
      return;
    }
    final now = DateTime.now();
    final time =
        DateTime(now.year, now.month, now.day, _time.hour, _time.minute);
    Navigator.pop(context, DiaryEditorResult(text: text, time: time));
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    // 强调色统一取调色板的品牌绿：日间深绿底白字、夜间标准绿底深色字
    final saveBg = kAccentGreen.fill(context);
    final saveFg = kAccentGreen.on(context);
    final accent = kAccentGreen.ink(context);
    // 取消按钮：中性灰、低存在感
    final cancelBg = scheme.primary;
    final cancelFg = appSub(context);
    final inputBg = glassFill(context);
    final borderGrey = glassStroke(context);
    final errorColor = appDanger(context);
    final ink = scheme.inversePrimary;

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
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // 标题弱化：小字号、灰色，把视觉重点让给输入框
                Text(
                  '新建日记',
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w500,
                    color: scheme.tertiary,
                  ),
                ),
                const SizedBox(height: 10),
                // 输入框：左上角为添加时间（点击可修改），下方为多行正文
                Container(
                  decoration: BoxDecoration(
                    color: inputBg,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: borderGrey, width: 1.2),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      GestureDetector(
                        onTap: _pickTime,
                        behavior: HitTestBehavior.opaque,
                        child: Padding(
                          padding: const EdgeInsets.fromLTRB(16, 11, 16, 0),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(Icons.schedule_rounded,
                                  size: 13, color: accent),
                              const SizedBox(width: 4),
                              Text(
                                _hm,
                                style: TextStyle(
                                  fontSize: 11.5,
                                  height: 1.2,
                                  fontWeight: FontWeight.w600,
                                  fontFeatures: const [
                                    FontFeature.tabularFigures()
                                  ],
                                  color: accent,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      TextField(
                        controller: _controller,
                        autofocus: true,
                        minLines: 3,
                        maxLines: 8,
                        cursorColor: saveBg,
                        onChanged: (_) {
                          if (_error != null) setState(() => _error = null);
                        },
                        style: TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.w500,
                          height: 1.45,
                          color: ink,
                        ),
                        decoration: InputDecoration(
                          isCollapsed: true,
                          contentPadding:
                              const EdgeInsets.fromLTRB(16, 6, 16, 13),
                          border: InputBorder.none,
                          enabledBorder: InputBorder.none,
                          focusedBorder: InputBorder.none,
                          hintStyle: TextStyle(
                            fontSize: 17,
                            height: 1.45,
                            color: scheme.tertiary.withValues(alpha: 0.75),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                if (_error != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 8, left: 4),
                    child: Text(
                      _error!,
                      style: TextStyle(fontSize: 12, color: errorColor),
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
                        text: '添加',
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
