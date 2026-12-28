import 'dart:math' as math;

import 'package:cabbbage/theme/app_colors.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

/// 计算两个颜色的 WCAG 对比度（1 ~ 21）。
double _contrast(Color a, Color b) {
  double channel(double c) =>
      c <= 0.04045 ? c / 12.92 : math.pow((c + 0.055) / 1.055, 2.4).toDouble();
  double luminance(Color c) =>
      0.2126 * channel(c.r) + 0.7152 * channel(c.g) + 0.0722 * channel(c.b);
  final la = luminance(a);
  final lb = luminance(b);
  final hi = math.max(la, lb);
  final lo = math.min(la, lb);
  return (hi + 0.05) / (lo + 0.05);
}

const Color _lightBg = Color(0xFFF4F5F7);
const Color _darkBg = Color(0xFF101722);

void main() {
  group('统一调色板对比度守护', () {
    test('8 个标准色系齐全且 name/base 唯一', () {
      expect(kAppAccents.length, 8);
      expect(kAppAccents.map((a) => a.name).toSet().length, 8);
      expect(kAppAccents.map((a) => a.base).toSet().length, 8);
    });

    test('日间模式：文字色（light）对浅色底对比度 ≥ 4.5:1', () {
      for (final a in kAppAccents) {
        final ratio = _contrast(a.light, _lightBg);
        expect(ratio, greaterThanOrEqualTo(4.5),
            reason: '${a.name}.light=${a.light} 对日间底色的对比度为 ${ratio.toStringAsFixed(2)}');
      }
    });

    test('夜间模式：文字色（dark）对深色底对比度 ≥ 4.5:1', () {
      for (final a in kAppAccents) {
        final ratio = _contrast(a.dark, _darkBg);
        expect(ratio, greaterThanOrEqualTo(4.5),
            reason: '${a.name}.dark=${a.dark} 对夜间底色的对比度为 ${ratio.toStringAsFixed(2)}');
        // 夜间强调文字还要落在深色卡片/弹窗（#242424）上可读
        final onCard = _contrast(a.dark, const Color(0xFF242424));
        expect(onCard, greaterThanOrEqualTo(4.5),
            reason: '${a.name}.dark 对夜间卡片底的对比度为 ${onCard.toStringAsFixed(2)}');
      }
    });

    test('实心强调底上的前景色对比度 ≥ 4.5:1（日间白字 / 夜间深字）', () {
      for (final a in kAppAccents) {
        // 日间实心底 = light，前景 = 白
        final day = _contrast(kAccentOnLight, a.light);
        expect(day, greaterThanOrEqualTo(4.5),
            reason: '${a.name}: 日间实心底 ${a.light} 配白字对比度 ${day.toStringAsFixed(2)}');
        // 夜间实心底 = base，前景 = 深色
        final night = _contrast(kAccentOnDark, a.base);
        expect(night, greaterThanOrEqualTo(4.5),
            reason: '${a.name}: 夜间实心底 ${a.base} 配深字对比度 ${night.toStringAsFixed(2)}');
      }
    });
  });
}
