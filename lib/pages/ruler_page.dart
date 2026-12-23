import 'dart:math';

import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:get_storage/get_storage.dart';

import 'rulerPage/display_metrics.dart';

class RulerPage extends StatefulWidget {
  const RulerPage({super.key});

  @override
  State<RulerPage> createState() => _RulerPageState();
}

class _RulerPageState extends State<RulerPage> {
  static const String _scaleStorageKey = 'rulerScaleFactor';
  // 仅在拿不到真实物理 DPI 时兜底：按 6.36 英寸对角线估算
  static const double _fallbackDiagonalInches = 6.36;
  static const double _minScale = 0.85;
  static const double _maxScale = 1.15;

  final GetStorage _box = GetStorage();

  /// 1 毫米对应的逻辑像素（dp），由设备真实物理 DPI 换算得到
  double _baseDpPerMm = 6.3;
  /// 用户对照真实尺子做的微调倍率
  double _scale = 1.0;
  bool _initialized = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_initialized) return;
    _initialized = true;

    final MediaQueryData media = MediaQuery.of(context);
    final Object? storedScale = _box.read(_scaleStorageKey);
    _scale = (storedScale is num ? storedScale.toDouble() : 1.0)
        .clamp(_minScale, _maxScale)
        .toDouble();
    _baseDpPerMm = _fallbackDpPerMm(media.size);
    _loadPhysicalMetrics(media.devicePixelRatio);
  }

  double _fallbackDpPerMm(Size size) {
    final double diagonal =
        sqrt(size.width * size.width + size.height * size.height);
    return diagonal / _fallbackDiagonalInches / 25.4;
  }

  Future<void> _loadPhysicalMetrics(double devicePixelRatio) async {
    final double? dpPerMm =
        await DisplayMetricsService.physicalDpPerMm(devicePixelRatio);
    if (!mounted || dpPerMm == null) return;
    setState(() => _baseDpPerMm = dpPerMm);
  }

  void _persistScale(double value) {
    _box.write(_scaleStorageKey, value);
  }

  Future<void> _openCalibration() async {
    final ColorScheme colors = Theme.of(context).colorScheme;
    await showModalBottomSheet<void>(
      context: context,
      barrierColor: Colors.transparent,
      backgroundColor: Colors.transparent,
      builder: (sheetContext) {
        return StatefulBuilder(
          builder: (context, setSheetState) {
            void updateScale(double value) {
              setState(() => _scale = value);
              setSheetState(() {});
            }

            return SafeArea(
              child: Container(
                margin: const EdgeInsets.all(12),
                padding: const EdgeInsets.fromLTRB(16, 14, 16, 10),
                decoration: BoxDecoration(
                  color: colors.surface,
                  borderRadius: BorderRadius.circular(20),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withOpacity(0.18),
                      blurRadius: 16,
                      offset: const Offset(0, 4),
                    ),
                  ],
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(Icons.tune_rounded,
                            color: colors.primary, size: 20),
                        const SizedBox(width: 8),
                        Text(
                          '校准尺子',
                          style: TextStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.bold,
                            color: colors.onSurface,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Text(
                      '拿一把真实尺子贴在屏幕上，对照左侧 0–10 cm 刻度，拖动滑块微调，直到两者一致。',
                      style: TextStyle(
                          fontSize: 13, color: colors.onSurfaceVariant),
                    ),
                    const SizedBox(height: 4),
                    Row(
                      children: [
                        Expanded(
                          child: Slider(
                            value: _scale,
                            min: _minScale,
                            max: _maxScale,
                            onChanged: updateScale,
                            onChangeEnd: _persistScale,
                          ),
                        ),
                        SizedBox(
                          width: 62,
                          child: Text(
                            '${((_scale - 1) * 100).toStringAsFixed(1)}%',
                            textAlign: TextAlign.end,
                            style: TextStyle(
                              fontSize: 13,
                              color: colors.onSurfaceVariant,
                            ),
                          ),
                        ),
                      ],
                    ),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.end,
                      children: [
                        TextButton(
                          onPressed: () {
                            updateScale(1.0);
                            _persistScale(1.0);
                          },
                          child: const Text('恢复默认'),
                        ),
                        const SizedBox(width: 8),
                        FilledButton(
                          onPressed: () => Navigator.of(sheetContext).pop(),
                          child: const Text('完成'),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final Size screenSize = MediaQuery.of(context).size;
    final double height = screenSize.height;
    final double width = screenSize.width;

    // 每毫米 / 每 0.1 英寸对应的逻辑像素
    final double mmGap = _baseDpPerMm * _scale;
    final double inchTenthGap = mmGap * 2.54;

    final Color textColor = Theme.of(context).colorScheme.inversePrimary;

    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.only(top: 8, bottom: 8),
          child: Stack(
            children: [
              // 画刻度与刻度数字
              Positioned.fill(
                child: CustomPaint(
                  painter: RulerPainter(
                    mmGap: mmGap,
                    inchTenthGap: inchTenthGap,
                    textColor: textColor,
                  ),
                ),
              ),
              // 显示 cm 两个字母
              Positioned(
                left: 90,
                top: height / 2,
                child: RotatedBox(
                  quarterTurns: 3,
                  child: Text("cm",
                      style: TextStyle(
                          fontSize: 30, color: textColor, fontFamily: "方正大标宋")),
                ),
              ),
              // 显示 inch 字样
              Positioned(
                right: 90,
                top: height / 2,
                child: RotatedBox(
                  quarterTurns: 1,
                  child: Text("inch",
                      style: TextStyle(
                          fontSize: 30, color: textColor, fontFamily: "方正大标宋")),
                ),
              ),
              // 校准按钮
              Positioned(
                right: 24,
                bottom: 68,
                child: MaterialButton(
                  elevation: 0,
                  onPressed: _openCalibration,
                  color: Theme.of(context).colorScheme.primary,
                  textColor: textColor,
                  padding: const EdgeInsets.all(12),
                  shape: const CircleBorder(),
                  child: const Icon(Icons.tune_rounded, size: 32),
                ),
              ),
              // 关闭按钮
              Positioned(
                left: width / 2 - 43.5,
                bottom: 60,
                child: MaterialButton(
                  elevation: 0,
                  onPressed: () => Get.back(),
                  color: Theme.of(context).colorScheme.primary,
                  textColor: textColor,
                  padding: const EdgeInsets.all(16),
                  shape: const CircleBorder(),
                  child: const Icon(Icons.close, size: 55),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// 尺子画笔：左侧 cm 刻度（0 在底部），右侧 inch 刻度（0 在顶部），
/// 刻度数字直接在同一画布上旋转绘制，保证任何屏幕尺寸下都对准对应刻度。
class RulerPainter extends CustomPainter {
  RulerPainter({
    required this.mmGap,
    required this.inchTenthGap,
    required this.textColor,
  });

  /// 1 毫米对应的逻辑像素
  final double mmGap;
  /// 0.1 英寸对应的逻辑像素
  final double inchTenthGap;
  final Color textColor;

  static const double _majorTickLength = 50;
  static const double _halfTickLength = 40;
  static const double _minorTickLength = 30;
  static const double _labelInset = 60;
  static const double _labelFontSize = 16;

  @override
  void paint(Canvas canvas, Size size) {
    final Paint minorPaint = Paint()
      ..color = textColor
      ..strokeWidth = 1;
    final Paint halfPaint = Paint()
      ..color = textColor
      ..strokeWidth = 2;
    final Paint majorPaint = Paint()
      ..color = textColor
      ..strokeWidth = 3;
    final TextStyle labelStyle =
        TextStyle(fontSize: _labelFontSize, color: textColor);

    // 左侧厘米刻度：0 在底部，向上递增
    final int mmCount = (size.height / mmGap).floor();
    for (int i = 0; i <= mmCount; i++) {
      final double y = size.height - i * mmGap;
      final Paint paint;
      final double length;
      if (i % 10 == 0) {
        paint = majorPaint;
        length = _majorTickLength;
      } else if (i % 5 == 0) {
        paint = halfPaint;
        length = _halfTickLength;
      } else {
        paint = minorPaint;
        length = _minorTickLength;
      }
      canvas.drawLine(Offset(0, y), Offset(length, y), paint);
    }
    for (int cm = 0; cm * 10 * mmGap <= size.height; cm++) {
      final double y = size.height - cm * 10 * mmGap;
      _paintRotatedLabel(
        canvas,
        '$cm',
        size: size,
        tickY: y,
        fromLeft: true,
        style: labelStyle,
      );
    }

    // 右侧英寸刻度：0 在顶部，每 0.1 英寸一格
    final int tenthCount = (size.height / inchTenthGap).floor();
    for (int j = 0; j <= tenthCount; j++) {
      final double y = j * inchTenthGap;
      final Paint paint;
      final double length;
      if (j % 10 == 0) {
        paint = majorPaint;
        length = _majorTickLength;
      } else if (j % 5 == 0) {
        paint = halfPaint;
        length = _halfTickLength;
      } else {
        paint = minorPaint;
        length = _minorTickLength;
      }
      canvas.drawLine(
          Offset(size.width - length, y), Offset(size.width, y), paint);
    }
    for (int inch = 0; inch * 10 * inchTenthGap <= size.height; inch++) {
      final double y = inch * 10 * inchTenthGap;
      _paintRotatedLabel(
        canvas,
        '$inch',
        size: size,
        tickY: y,
        fromLeft: false,
        style: labelStyle,
      );
    }
  }

  /// 在刻度线旁绘制旋转 90° 的数字，沿刻度方向居中，并避免超出屏幕边缘
  void _paintRotatedLabel(
    Canvas canvas,
    String text, {
    required Size size,
    required double tickY,
    required bool fromLeft,
    required TextStyle style,
  }) {
    final TextPainter textPainter = TextPainter(
      text: TextSpan(text: text, style: style),
      textDirection: TextDirection.ltr,
    )..layout();

    final double halfTextWidth = textPainter.width / 2;
    final double centerY =
        tickY.clamp(halfTextWidth, size.height - halfTextWidth).toDouble();
    // 旋转 90° 后，文字的字高占据屏幕的水平方向
    final double halfTextHeight = textPainter.height / 2;
    final double centerX = fromLeft
        ? _labelInset + halfTextHeight
        : size.width - _labelInset - halfTextHeight;

    canvas.save();
    canvas.translate(centerX, centerY);
    canvas.rotate(fromLeft ? -pi / 2 : pi / 2);
    textPainter.paint(
        canvas, Offset(-textPainter.width / 2, -textPainter.height / 2));
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant RulerPainter oldDelegate) {
    return oldDelegate.mmGap != mmGap ||
        oldDelegate.inchTenthGap != inchTenthGap ||
        oldDelegate.textColor != textColor;
  }
}
