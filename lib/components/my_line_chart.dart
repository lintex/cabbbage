import 'dart:math' as math;

import 'package:flutter/material.dart';

class LineSeries {
  final String name;
  final Color color;
  final List<double> values;

  const LineSeries({required this.name, required this.color, required this.values});
}

/// 轻量自绘折线图（Cardio / 体重 / 饮食曲线共用）。
/// - [normalizeEach] true 时每条线按自身最大值归一化（锻炼多指标对比）
/// - [showAvg] true 时绘制各线均值虚线
class MyLineChart extends StatelessWidget {
  const MyLineChart({
    super.key,
    required this.series,
    required this.labels,
    this.height = 150,
    this.minY,
    this.maxY,
    this.normalizeEach = false,
    this.showAvg = false,
    this.showDots = true,
    this.showYAxis = true,
  });

  final List<LineSeries> series;
  final List<String> labels;
  final double height;
  final double? minY;
  final double? maxY;
  final bool normalizeEach;
  final bool showAvg;
  final bool showDots;
  final bool showYAxis;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    if (series.isEmpty || labels.isEmpty) {
      return SizedBox(height: height);
    }
    return SizedBox(
      height: height,
      width: double.infinity,
      child: CustomPaint(
        painter: _LineChartPainter(
          series: series,
          labels: labels,
          minY: minY,
          maxY: maxY,
          normalizeEach: normalizeEach,
          showAvg: showAvg,
          showDots: showDots,
          showYAxis: showYAxis,
          gridColor: scheme.outline.withValues(alpha: 0.45),
          labelColor: scheme.tertiary,
        ),
      ),
    );
  }
}

class _LineChartPainter extends CustomPainter {
  final List<LineSeries> series;
  final List<String> labels;
  final double? minY;
  final double? maxY;
  final bool normalizeEach;
  final bool showAvg;
  final bool showDots;
  final bool showYAxis;
  final Color gridColor;
  final Color labelColor;

  _LineChartPainter({
    required this.series,
    required this.labels,
    required this.minY,
    required this.maxY,
    required this.normalizeEach,
    required this.showAvg,
    required this.showDots,
    required this.showYAxis,
    required this.gridColor,
    required this.labelColor,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    if (w <= 0 || h <= 0) return;

    final left = showYAxis ? 34.0 : 10.0;
    final right = 12.0;
    final top = 12.0;
    final bottom = 22.0;
    final cw = math.max(1.0, w - left - right);
    final ch = math.max(1.0, h - top - bottom);

    // 计算 Y 轴范围
    double minV = 0;
    double maxV = 1;
    if (!normalizeEach) {
      var lo = double.infinity;
      var hi = double.negativeInfinity;
      for (final s in series) {
        for (final v in s.values) {
          if (!v.isFinite) continue;
          if (v < lo) lo = v;
          if (v > hi) hi = v;
        }
      }
      if (lo.isFinite && hi.isFinite) {
        minV = lo;
        maxV = hi;
      }
      if (minY != null) minV = minY!;
      if (maxY != null) maxV = maxY!;
      if (minV == maxV) {
        minV -= 1;
        maxV += 1;
      }
    }
    final range = maxV - minV;

    double yAt(double v) {
      final ratio = (v - minV) / range;
      return top + ch * (1 - ratio);
    }

    double xAt(int i, int n) {
      if (n <= 1) return left + cw / 2;
      return left + cw * i / (n - 1);
    }

    // 网格 + Y 轴刻度
    const rows = 4;
    final gridPaint = Paint()
      ..color = gridColor
      ..strokeWidth = 0.8;
    for (var i = 0; i <= rows; i++) {
      final y = top + ch * i / rows;
      canvas.drawLine(Offset(left, y), Offset(left + cw, y), gridPaint);

      if (showYAxis && !normalizeEach) {
        final v = maxV - range * i / rows;
        final text = (v - v.round()).abs() < 0.05
            ? v.round().toString()
            : v.toStringAsFixed(1);
        _drawText(canvas, text, 2, y - 5, labelColor, 9);
      }
    }

    final n = labels.length;

    // 折线、数据点、均值虚线
    for (final s in series) {
      final values = s.values;
      if (values.isEmpty) continue;

      double seriesMax = 0;
      if (normalizeEach) {
        for (final v in values) {
          if (v.isFinite && v > seriesMax) seriesMax = v;
        }
      }

      double valueToY(double v) {
        if (!v.isFinite) return yAt(minV);
        if (normalizeEach) {
          if (seriesMax <= 0) return top + ch;
          return top + ch * (1 - v / seriesMax);
        }
        return yAt(v);
      }

      final linePaint = Paint()
        ..color = s.color
        ..strokeWidth = 2
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round;
      final path = Path();
      var started = false;
      final count = math.min(values.length, n);
      for (var i = 0; i < count; i++) {
        final x = xAt(i, n);
        final y = valueToY(values[i]);
        if (!started) {
          path.moveTo(x, y);
          started = true;
        } else {
          path.lineTo(x, y);
        }
      }
      if (started) canvas.drawPath(path, linePaint);

      if (showDots) {
        final dotPaint = Paint()..color = s.color;
        final innerPaint = Paint()..color = Colors.white;
        for (var i = 0; i < count; i++) {
          final x = xAt(i, n);
          final y = valueToY(values[i]);
          canvas.drawCircle(Offset(x, y), 2.8, dotPaint);
          canvas.drawCircle(Offset(x, y), 1.2, innerPaint);
        }
      }

      if (showAvg && values.isNotEmpty) {
        var sum = 0.0;
        var cnt = 0;
        for (final v in values) {
          if (!v.isFinite) continue;
          sum += v;
          cnt++;
        }
        if (cnt > 0) {
          final avg = sum / cnt;
          final yAvg = valueToY(avg);
          final dashPaint = Paint()
            ..color = s.color.withValues(alpha: 0.6)
            ..strokeWidth = 1
            ..style = PaintingStyle.stroke;
          var x = left;
          while (x < left + cw) {
            final x2 = math.min(x + 4, left + cw);
            canvas.drawLine(Offset(x, yAvg), Offset(x2, yAvg), dashPaint);
            x += 7;
          }
        }
      }
    }

    // X 轴日期标签（最多约 6 个）
    final step = math.max(1, (n / 6).ceil());
    for (var i = 0; i < n; i++) {
      if (i % step != 0 && i != n - 1) continue;
      final x = xAt(i, n);
      final text = labels[i];
      final tp = TextPainter(
        text: TextSpan(
          text: text,
          style: TextStyle(fontSize: 9, color: labelColor),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      final dx = (x - tp.width / 2)
          .clamp(0.0, math.max(0.0, w - tp.width))
          .toDouble();
      tp.paint(canvas, Offset(dx, h - 12));
    }
  }

  void _drawText(
      Canvas canvas, String text, double x, double y, Color color, double size) {
    final tp = TextPainter(
      text: TextSpan(text: text, style: TextStyle(fontSize: size, color: color)),
      textDirection: TextDirection.ltr,
    )..layout();
    tp.paint(canvas, Offset(x, y));
  }

  @override
  bool shouldRepaint(covariant _LineChartPainter oldDelegate) => true;
}
