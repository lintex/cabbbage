import 'package:cabbbage/models/rank_standard.dart';
import 'package:cabbbage/pages/about_page.dart';
import 'package:cabbbage/theme/theme.dart';
import 'package:cabbbage/tools/app_version.dart';
import 'package:cabbbage/tools/pace_math.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('配速计算 pace_math', () {
    test('全马 3:30 的配速、时速与显示', () {
      final info = paceFromTotalSeconds(42.195, 3 * 3600 + 30 * 60);
      expect(info, isNotNull);
      expect(info!.paceSecondsPerKm, closeTo(12600 / 42.195, 0.001));
      expect(info.speedKmh, closeTo(12.06, 0.05));
      expect(formatPace(info.paceSecondsPerKm), '4:59');
    });

    test('配速反推用时', () {
      final info = paceFromPaceSeconds(21.0975, 300);
      expect(info, isNotNull);
      expect(info!.totalSeconds, closeTo(21.0975 * 300, 0.001));
      expect(formatCumulative(info.totalSeconds.round()), '1:45:29');
    });

    test('非法输入返回 null', () {
      expect(paceFromTotalSeconds(0, 3600), isNull);
      expect(paceFromTotalSeconds(42.195, 0), isNull);
      expect(paceFromPaceSeconds(10, 0), isNull);
      expect(paceFromSpeedKmh(10, 0), isNull);
    });

    test('时钟格式化跨天取模', () {
      expect(formatClockTime(23 * 3600 + 30 * 60 + 45), '23:30:45');
      expect(formatClockTime(24 * 3600 + 1 * 60 + 2), '00:01:02');
    });

    test('配速员分段表：43 行、5km 加粗、终点行', () {
      final rows = buildPacerSplits(
        distanceKm: 42.195,
        finishSeconds: 12600,
        startSeconds: 7 * 3600 + 30 * 60,
      );
      expect(rows.length, 43);
      expect(rows.last.isFinish, isTrue);
      expect(rows.last.cumulative, '3:30:00');
      expect(rows[4].bold, isTrue);
      expect(rows.first.arrival.startsWith('07:3'), isTrue);
    });
  });

  group('田协大众等级 rank_standard', () {
    test('马拉松男子 34 岁以下精英级', () {
      final r = evaluateRank(
          event: '马拉松', gender: '男', age: 30, timeSeconds: 10800);
      expect(r, isNotNull);
      expect(r!.grade, '精英级');
      expect(r.ageLabel, '34岁以下');
    });

    test('等级边界：一级 / 未达标', () {
      expect(
          evaluateRank(
                  event: '马拉松', gender: '男', age: 42, timeSeconds: 13500)!
              .grade,
          '一级');
      expect(
          evaluateRank(
                  event: '马拉松', gender: '男', age: 42, timeSeconds: 15301)!
              .grade,
          '未达标');
    });

    test('半马女子 40-44 岁组', () {
      final r = evaluateRank(
          event: '半程马拉松', gender: '女', age: 42, timeSeconds: 6120);
      expect(r, isNotNull);
      expect(r!.grade, '精英级');
      expect(r.ageLabel, '40-44');
    });

    test('非法年龄或项目返回 null', () {
      expect(
          evaluateRank(
              event: '马拉松', gender: '男', age: 0, timeSeconds: 10000),
          isNull);
      expect(
          evaluateRank(
              event: 'unknown', gender: '男', age: 30, timeSeconds: 10000),
          isNull);
    });

    test('时间格式', () {
      expect(formatRankTime(3661), '1:01:01');
      expect(formatRankTime(61), '01:01');
    });
  });

  group('关于页版本号格式', () {
    test('两位年份.月日.时分 三段式版本号直接展示，不追加 buildNumber', () {
      expect(formatAppVersion('26.1223.1958', '26122319'), '26.1223.1958');
      expect(formatAppVersion('26.0803.1501', '26080315'), '26.0803.1501');
      expect(formatAppVersion('26.1223.1958', ''), '26.1223.1958');
    });

    test('build-name 已含 buildNumber 时不重复追加', () {
      expect(formatAppVersion('0.2.1.061222', '61222'), '0.2.1.061222');
      expect(formatAppVersion('0.2.1.061223', '61223'), '0.2.1.061223');
    });

    test('build-name 不含 buildNumber 时追加', () {
      expect(formatAppVersion('0.2.1', '61223'), '0.2.1.61223');
      expect(formatAppVersion('0.2.1', ''), '0.2.1');
    });
  });

  group('主题按钮可见性', () {
    double contrast(Color a, Color b) {
      final l1 = a.computeLuminance();
      final l2 = b.computeLuminance();
      final hi = l1 > l2 ? l1 : l2;
      final lo = l1 > l2 ? l2 : l1;
      return (hi + 0.05) / (lo + 0.05);
    }

    for (final entry in {'浅色': lightMode, '深色': darkMode}.entries) {
      test('${entry.key}模式弹窗、日期与时间选择器的按钮清晰可见', () {
        final theme = entry.value;
        final bg = theme.dialogTheme.backgroundColor ??
            theme.colorScheme.surfaceContainerHigh;

        Color resolve(ButtonStyle? style) =>
            style!.foregroundColor!.resolve(<WidgetState>{})!;

        // 通用 TextButton（自定义 AlertDialog 的取消/确定）
        expect(
          contrast(resolve(theme.textButtonTheme.style), bg),
          greaterThan(3.0),
        );
        // 日期选择器
        expect(
          contrast(resolve(theme.datePickerTheme.cancelButtonStyle), bg),
          greaterThan(3.0),
        );
        expect(
          contrast(resolve(theme.datePickerTheme.confirmButtonStyle), bg),
          greaterThan(3.0),
        );
        // 时间选择器
        expect(
          contrast(resolve(theme.timePickerTheme.cancelButtonStyle), bg),
          greaterThan(3.0),
        );
        expect(
          contrast(resolve(theme.timePickerTheme.confirmButtonStyle), bg),
          greaterThan(3.0),
        );
      });
    }
  });
}
