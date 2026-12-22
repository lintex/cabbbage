// 配速相关纯计算函数（不依赖 Flutter，便于单元测试）
// 与 cabbbage 配速工具页、配速员分段表共用。

class PaceInfo {
  /// 总用时（秒）
  final double totalSeconds;

  /// 每公里配速（秒/公里）
  final double paceSecondsPerKm;

  /// 时速（公里/小时）
  final double speedKmh;

  const PaceInfo({
    required this.totalSeconds,
    required this.paceSecondsPerKm,
    required this.speedKmh,
  });
}

/// 由「距离 + 总用时」计算配速与时速。非法输入返回 null。
PaceInfo? paceFromTotalSeconds(double distanceKm, double totalSeconds) {
  if (distanceKm <= 0 || totalSeconds <= 0) return null;
  final pace = totalSeconds / distanceKm;
  final speed = distanceKm / (totalSeconds / 3600);
  if (!pace.isFinite || !speed.isFinite) return null;
  return PaceInfo(
    totalSeconds: totalSeconds,
    paceSecondsPerKm: pace,
    speedKmh: speed,
  );
}

/// 由「距离 + 每公里配速（秒）」计算。
PaceInfo? paceFromPaceSeconds(double distanceKm, double paceSecondsPerKm) {
  if (distanceKm <= 0 || paceSecondsPerKm <= 0) return null;
  return paceFromTotalSeconds(distanceKm, paceSecondsPerKm * distanceKm);
}

/// 由「距离 + 时速（km/h）」计算。
PaceInfo? paceFromSpeedKmh(double distanceKm, double speedKmh) {
  if (distanceKm <= 0 || speedKmh <= 0) return null;
  return paceFromTotalSeconds(distanceKm, distanceKm / speedKmh * 3600);
}

/// 把秒数格式化为 "m:ss" 配速（例如 299 秒 -> "4:59"）。
String formatPace(double secondsPerKm) {
  final total = secondsPerKm.round();
  final m = total ~/ 60;
  final s = total % 60;
  return '$m:${s.toString().padLeft(2, '0')}';
}

/// 把秒数格式化为累计用时：>=1 小时为 "h:mm:ss"，否则 "m:ss"。
String formatCumulative(int seconds) {
  final s = seconds < 0 ? 0 : seconds.round();
  if (s >= 3600) {
    final h = s ~/ 3600;
    final m = (s % 3600) ~/ 60;
    final ss = s % 60;
    return '$h:${m.toString().padLeft(2, '0')}:${ss.toString().padLeft(2, '0')}';
  }
  final m = s ~/ 60;
  final ss = s % 60;
  return '$m:${ss.toString().padLeft(2, '0')}';
}

/// 把自 0 点起的秒数格式化为时钟时间 "HH:mm:ss"（自动对 24 小时取模）。
String formatClockTime(int secondsSinceMidnight) {
  var s = secondsSinceMidnight.round() % 86400;
  if (s < 0) s += 86400;
  final h = s ~/ 3600;
  final m = (s % 3600) ~/ 60;
  final ss = s % 60;
  return '${h.toString().padLeft(2, '0')}:'
      '${m.toString().padLeft(2, '0')}:'
      '${ss.toString().padLeft(2, '0')}';
}

/// 把时/分/秒安全拼接为总秒数（入参越界会被忽略，非法返回 0）。
int totalSecondsFromHms(int h, int m, int s) {
  if (h < 0 || m < 0 || s < 0) return 0;
  if (m > 59 || s > 59) return 0;
  return h * 3600 + m * 60 + s;
}

class PacerSplit {
  /// 公里数标签（整数公里或终点 42.195）
  final String km;

  /// 累计用时（m:ss 或 h:mm:ss）
  final String cumulative;

  /// 到达时刻（HH:mm:ss）
  final String arrival;

  /// 是否加粗（每 5 公里与终点）
  final bool bold;

  /// 是否终点行
  final bool isFinish;

  const PacerSplit({
    required this.km,
    required this.cumulative,
    required this.arrival,
    this.bold = false,
    this.isFinish = false,
  });
}

/// 生成配速员分段表：匀速假设下，每公里累计用时与到达时刻，最后一行为终点。
List<PacerSplit> buildPacerSplits({
  required double distanceKm,
  required int finishSeconds,
  required int startSeconds,
}) {
  if (distanceKm <= 0 || finishSeconds <= 0) return [];
  final paceSec = finishSeconds / distanceKm;
  final wholeKm = distanceKm.floor();
  final rows = <PacerSplit>[];
  for (var k = 1; k <= wholeKm; k++) {
    final cumSec = (k * paceSec).round();
    rows.add(PacerSplit(
      km: '$k',
      cumulative: formatCumulative(cumSec),
      arrival: formatClockTime(startSeconds + cumSec),
      bold: k % 5 == 0,
    ));
  }
  rows.add(PacerSplit(
    km: distanceKm.toStringAsFixed(3),
    cumulative: formatCumulative(finishSeconds),
    arrival: formatClockTime(startSeconds + finishSeconds),
    bold: true,
    isFinish: true,
  ));
  return rows;
}
