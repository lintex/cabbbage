import 'dart:io' show Platform;

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/services.dart';

/// 一次读取手机步数的结果。
class StepReadResult {
  const StepReadResult({this.steps, this.code, this.message});

  final int? steps;
  final String? code;
  final String? message;

  bool get ok => steps != null;
}

/// 读取安卓手机每日步数（原生 MethodChannel：Sensor.TYPE_STEP_COUNTER）。
///
/// 只统计「今天」的步数：原生侧在每天第一次读取时建立当天起点，
/// 当天后续读取都基于同一个起点计算增量，并同步保存到本地锻炼记录。
class StepCounterService {
  StepCounterService._();

  static const MethodChannel _channel = MethodChannel('cabbbage/steps');

  /// 目前只有安卓端实现了手机计步传感器读取
  static bool get supported => !kIsWeb && Platform.isAndroid;

  static Future<bool> hasPermission() async {
    if (!supported) return false;
    try {
      return await _channel.invokeMethod<bool>('hasPermission') ?? false;
    } catch (_) {
      return false;
    }
  }

  static Future<bool> hasSensor() async {
    if (!supported) return false;
    try {
      return await _channel.invokeMethod<bool>('hasSensor') ?? false;
    } catch (_) {
      return false;
    }
  }

  static Future<bool> requestPermission() async {
    if (!supported) return false;
    try {
      return await _channel.invokeMethod<bool>('requestPermission') ?? false;
    } catch (_) {
      return false;
    }
  }

  static Future<StepReadResult> readTodaySteps() async {
    if (!supported) {
      return const StepReadResult(
        code: 'UNSUPPORTED',
        message: '当前设备不支持读取手机步数',
      );
    }
    try {
      final steps = await _channel.invokeMethod<int>('getTodaySteps');
      return StepReadResult(steps: steps ?? 0);
    } on PlatformException catch (e) {
      return StepReadResult(
        code: e.code,
        message: e.message ?? '读取步数失败',
      );
    } on MissingPluginException {
      return const StepReadResult(
        code: 'UNSUPPORTED',
        message: '当前设备不支持读取手机步数',
      );
    } catch (_) {
      return const StepReadResult(code: 'ERROR', message: '读取步数失败');
    }
  }

  /// 校准今日步数：把当前显示值设为 [steps]，之后继续在手机上累加计步增量。
  static Future<StepReadResult> calibrateTodaySteps(int steps) async {
    if (!supported) {
      return const StepReadResult(
        code: 'UNSUPPORTED',
        message: '当前设备不支持读取手机步数',
      );
    }
    try {
      final result = await _channel.invokeMethod<int>(
        'calibrateTodaySteps',
        {'steps': steps},
      );
      return StepReadResult(steps: result ?? steps);
    } on PlatformException catch (e) {
      return StepReadResult(
        code: e.code,
        message: e.message ?? '校准步数失败',
      );
    } on MissingPluginException {
      return const StepReadResult(
        code: 'UNSUPPORTED',
        message: '当前设备不支持读取手机步数',
      );
    } catch (_) {
      return const StepReadResult(code: 'ERROR', message: '校准步数失败');
    }
  }

  static Future<void> openAppSettings() async {
    if (!supported) return;
    try {
      await _channel.invokeMethod('openAppSettings');
    } catch (_) {
      // 打不开系统设置时忽略，界面会保留提示文字
    }
  }
}