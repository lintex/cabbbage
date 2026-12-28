import 'package:cabbbage/theme/app_colors.dart';
import 'package:flutter/material.dart';

class MyRegTextButton extends StatelessWidget {
  const MyRegTextButton({super.key});

  @override
  Widget build(BuildContext context) {
    return TextButton(
      onPressed: () {
        // 处理按钮点击事件
        debugPrint('Button Clicked');
      },
      child: RichText(
        text: TextSpan(
          children: <TextSpan>[
            TextSpan(
              text: '没有账号？',
              style: TextStyle(
                color: appSub(context),
                fontWeight: FontWeight.bold,
              ),
            ),
            TextSpan(
              text: '立即注册',
              style: TextStyle(
                color: kAccentGreen.ink(context),
                fontWeight: FontWeight.normal,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
