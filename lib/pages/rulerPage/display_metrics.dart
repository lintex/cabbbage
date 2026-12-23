import 'dart:math' as math;

import 'package:flutter/services.dart';

/// 读取屏幕真实物理尺寸信息，供尺子刻度使用。
class DisplayMetricsService {
  static const MethodChannel _channel = MethodChannel('cabbbage/display');

  /// 返回 1 毫米对应的逻辑像素（dp）数量。
  ///
  /// 通过 Android 上报的真实物理 DPI（xdpi/ydpi）换算，而不是依赖固定的屏幕尺寸。
  /// 非 Android 平台、通道不可用或机型上报的数据明显异常时返回 null。
  static Future<double?> physicalDpPerMm(double devicePixelRatio) async {
    if (devicePixelRatio <= 0) return null;
    try {
      final Map<String, dynamic>? metrics =
          await _channel.invokeMapMethod<String, dynamic>('getScreenMetrics');
      if (metrics == null) return null;

      final double xdpi = (metrics['xdpi'] as num?)?.toDouble() ?? 0;
      final double ydpi = (metrics['ydpi'] as num?)?.toDouble() ?? 0;
      final double widthPx = (metrics['widthPx'] as num?)?.toDouble() ?? 0;
      final double heightPx = (metrics['heightPx'] as num?)?.toDouble() ?? 0;

      // 刻度沿竖直方向排布，优先采用纵向物理 DPI；通常 xdpi 与 ydpi 相同。
      final bool validY = ydpi >= 60 && ydpi <= 1200;
      final bool validX = xdpi >= 60 && xdpi <= 1200;
      final double dpi = validY ? ydpi : (validX ? xdpi : 0);
      if (dpi <= 0) return null;

      // 用真实像素与 DPI 反推对角线英寸数，过滤个别机型上报的离谱 DPI。
      if (widthPx > 0 && heightPx > 0 && validX && validY) {
        final double diagonalInches = math.sqrt(
          math.pow(widthPx / xdpi, 2) + math.pow(heightPx / ydpi, 2),
        );
        if (diagonalInches < 2.5 || diagonalInches > 20) return null;
      }

      // 1 个物理像素 = 1/dpi 英寸；1 个逻辑像素 = devicePixelRatio 个物理像素。
      return dpi / (devicePixelRatio * 25.4);
    } catch (_) {
      return null;
    }
  }
}
