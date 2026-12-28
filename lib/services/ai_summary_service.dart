import 'dart:convert';

import 'package:cabbbage/services/cloud/cloud_api.dart';
import 'package:cabbbage/services/cloud/cloud_auth_service.dart';
import 'package:crypto/crypto.dart';
import 'package:get/get.dart';
import 'package:get_storage/get_storage.dart';

/// 某一天 AI 总结的本地缓存。
class AiSummaryCache {
  const AiSummaryCache({
    required this.hash,
    required this.text,
    required this.savedAt,
  });

  /// 生成这条总结时日记内容的指纹（SHA-1），用于判断内容是否已变化
  final String hash;

  /// AI 生成的总结正文
  final String text;

  /// 保存时间（毫秒时间戳）
  final int savedAt;
}

/// 日记 AI 总结：调用云同步 Worker 的 `POST /api/ai/summary`（服务端再调智谱 GLM Flash），
/// 总结结果按日期缓存在本地 GetStorage，避免同一天重复请求消耗免费额度。
class AiSummaryService extends GetxService {
  static const String _keyPrefix = 'ai_summary_v1_';

  final GetStorage _box = GetStorage();

  CloudAuthService get _auth => Get.find<CloudAuthService>();

  /// 计算日记内容指纹
  String hashContent(String content) =>
      sha1.convert(utf8.encode(content)).toString();

  static String _key(String date) => '$_keyPrefix$date';

  /// 读取某一天缓存的总结；没有缓存或缓存损坏时返回 null
  AiSummaryCache? read(String date) {
    final raw = _box.read(_key(date));
    if (raw is! Map) return null;
    final hash = (raw['hash'] ?? '').toString();
    final text = (raw['text'] ?? '').toString().trim();
    if (hash.isEmpty || text.isEmpty) return null;
    final savedAt = raw['savedAt'];
    return AiSummaryCache(
      hash: hash,
      text: text,
      savedAt: savedAt is num ? savedAt.toInt() : 0,
    );
  }

  /// 保存某一天的总结（同一天覆盖旧值）
  Future<void> save(String date, String hash, String text) {
    return _box.write(_key(date), {
      'hash': hash,
      'text': text,
      'savedAt': DateTime.now().millisecondsSinceEpoch,
    });
  }

  /// 请求 Worker 生成总结。需要已登录云端同步（Worker 用登录态鉴权并限流）。
  Future<String> generate({
    required String date,
    required String content,
  }) async {
    final token = _auth.api.token;
    if (!_auth.loggedIn.value || token == null || token.isEmpty) {
      throw CloudApiException(
        '登录云端同步后即可使用 AI 总结',
        code: 'NOT_LOGGED_IN',
      );
    }
    final res = await _auth.api.request(
      'POST',
      '/api/ai/summary',
      body: {'date': date, 'content': content},
    );
    final summary = (res['summary'] ?? '').toString().trim();
    if (summary.isEmpty) {
      throw CloudApiException('AI 没有返回总结内容，请稍后重试');
    }
    return summary;
  }
}