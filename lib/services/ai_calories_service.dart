import 'package:cabbbage/services/cloud/cloud_api.dart';
import 'package:cabbbage/services/cloud/cloud_auth_service.dart';
import 'package:get/get.dart';

/// AI 饮食热量分析结果（单位：千卡）。
class AiCalorieResult {
  const AiCalorieResult({
    required this.breakfast,
    required this.lunch,
    required this.dinner,
  });

  final int breakfast;
  final int lunch;
  final int dinner;

  int get total => breakfast + lunch + dinner;
}

/// 饮食热量 AI 分析：调用云同步 Worker 的 `POST /api/ai/calories`
/// （服务端再调智谱 GLM Flash，只返回每餐整数千卡，Key 不下发客户端）。
class AiCaloriesService extends GetxService {
  CloudAuthService get _auth => Get.find<CloudAuthService>();

  Future<AiCalorieResult> analyze({
    required String date,
    required String breakfast,
    required String lunch,
    required String dinner,
  }) async {
    final token = _auth.api.token;
    if (!_auth.loggedIn.value || token == null || token.isEmpty) {
      throw CloudApiException(
        '登录云端同步后即可使用 AI 热量分析',
        code: 'NOT_LOGGED_IN',
      );
    }
    final res = await _auth.api.request(
      'POST',
      '/api/ai/calories',
      body: {
        'date': date,
        'meals': {
          'breakfast': breakfast,
          'lunch': lunch,
          'dinner': dinner,
        },
      },
    );
    int readKcal(String key) {
      final meals = res['meals'];
      if (meals is Map) {
        final v = meals[key];
        if (v is num) return v.round().clamp(0, 20000);
      }
      return 0;
    }

    return AiCalorieResult(
      breakfast: readKcal('breakfast'),
      lunch: readKcal('lunch'),
      dinner: readKcal('dinner'),
    );
  }
}
