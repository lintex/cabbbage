/// 云同步配置：部署好 Cloudflare Worker 后，只需要改这里的 [baseUrl]。
class CloudConfig {
  CloudConfig._();

  /// Worker 地址（末尾不要带 /）。
  ///
  /// 例如：`https://cabbbage-sync.your-name.workers.dev`
  /// 本地 `wrangler dev` 调试：Android 模拟器用 `http://10.0.2.2:8787`，真机用电脑局域网 IP。
  static const String baseUrl = 'https://cabbbage-sync.ixxj.com';

  /// 尚未替换成自己的 Worker 地址时给出明确提示
  static bool get isConfigured =>
      baseUrl.isNotEmpty &&
      !baseUrl.contains('your-name') &&
      !baseUrl.contains('REPLACE');

  static const Duration connectTimeout = Duration(seconds: 10);
  static const Duration requestTimeout = Duration(seconds: 25);

  /// 单次同步最多推送条数（需与 Worker 端 MAX_RECORDS_PER_PUSH 保持一致）
  static const int maxPushPerRound = 20;

  /// 单条记录 data 大小上限（需与 Worker 端 MAX_RECORD_BYTES 保持一致）
  static const int maxRecordBytes = 256 * 1024;

  /// 单次 /api/sync 请求体大小上限（Worker 限制 1MB，这里留出安全余量）
  static const int maxPushBodyBytes = 900 * 1024;

  /// 单张图片附件大小上限（需与 Worker 端 MAX_FILE_BYTES 保持一致）
  static const int maxImageBytes = 10 * 1024 * 1024;

  /// 根据文件名推断图片 MIME 类型（Worker 只接受 image/*）
  static String imageContentType(String name) {
    final lower = name.toLowerCase();
    if (lower.endsWith('.png')) return 'image/png';
    if (lower.endsWith('.gif')) return 'image/gif';
    if (lower.endsWith('.webp')) return 'image/webp';
    if (lower.endsWith('.bmp')) return 'image/bmp';
    if (lower.endsWith('.heic')) return 'image/heic';
    if (lower.endsWith('.heif')) return 'image/heif';
    return 'image/jpeg';
  }

  /// 自动同步周期（前台运行时）
  static const Duration autoSyncInterval = Duration(seconds: 45);

  /// 网络失败 / 服务端异常后的重试退避：网络恢复后自动同步
  static const List<Duration> retryBackoff = [
    Duration(seconds: 10),
    Duration(seconds: 30),
    Duration(minutes: 1),
    Duration(minutes: 3),
    Duration(minutes: 5),
  ];

  // ---------------- 集合名（与 Worker / D1 records.collection 对应） ----------------
  static const String colNotes = 'notes';
  static const String colMarathons = 'marathons';
  static const String colRaceExtras = 'race_extras';
  static const String colHealthWeights = 'health_weights';
  static const String colHealthExercises = 'health_exercises';
  static const String colHealthDiets = 'health_diets';
  static const String colSexRecords = 'sex_records';
  static const String colSexPeriods = 'sex_periods';
  static const String colDrinkRecords = 'drink_records';
  static const String colRaceRecords = 'race_records';
  static const String colRefereeRecords = 'referee_records';
  static const String colKitPanels = 'kit_panels';
  static const String colTimetable = 'timetable';
  static const String colSettings = 'settings';

  /// 参与同步的集合（旧版 quotes 已迁移为普通笔记，不再同步）
  static const List<String> collections = [
    colNotes,
    colMarathons,
    colRaceExtras,
    colHealthWeights,
    colHealthExercises,
    colHealthDiets,
    colSexRecords,
    colSexPeriods,
    colDrinkRecords,
    colRaceRecords,
    colRefereeRecords,
    colKitPanels,
    colTimetable,
    colSettings,
  ];
}
