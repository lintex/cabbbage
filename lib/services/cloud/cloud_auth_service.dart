import 'package:cabbbage/services/cloud/cloud_api.dart';
import 'package:cabbbage/services/cloud/cloud_models.dart';
import 'package:get/get.dart';
import 'package:get_storage/get_storage.dart';

/// 登录态管理：token 与用户信息持久化在 GetStorage 中，App 重启后自动恢复，无需重复登录。
///
/// 使用方式：
/// ```dart
/// final auth = Get.find<CloudAuthService>();
/// await auth.login('me@example.com', '123456');
/// await auth.register('me@example.com', '123456');
/// await auth.logout();
/// ```
class CloudAuthService extends GetxController {
  static const String _kToken = 'cloud_token';
  static const String _kUser = 'cloud_user';
  static const String _kExpiresAt = 'cloud_expires_at';

  final GetStorage _box = GetStorage();
  final CloudApi api = CloudApi();

  /// 当前登录用户；未登录时为 null
  final Rxn<CloudUser> user = Rxn<CloudUser>();

  /// 是否已登录（token 有效且在有效期内）
  final RxBool loggedIn = false.obs;

  @override
  void onInit() {
    super.onInit();
    _restore();
  }

  /// 从本地恢复登录态
  void _restore() {
    final token = _box.read(_kToken);
    final rawUser = _box.read(_kUser);
    if (token is String && token.isNotEmpty && rawUser is Map) {
      final expiresAt = _toInt(_box.read(_kExpiresAt));
      if (expiresAt > 0 &&
          DateTime.now().millisecondsSinceEpoch >= expiresAt) {
        _clearSession(); // 本地 token 已过期，清理后重新登录
        return;
      }
      api.token = token;
      user.value = CloudUser.fromJson(Map<String, dynamic>.from(rawUser));
      loggedIn.value = true;
    }
  }

  static int _toInt(dynamic v) {
    if (v is num) return v.toInt();
    if (v is String) return int.tryParse(v) ?? 0;
    return 0;
  }

  /// 注册并自动登录
  Future<void> register(String email, String password) async {
    final res = await api.register(email.trim(), password);
    await _applySession(res);
  }

  /// 登录
  Future<void> login(String email, String password) async {
    final res = await api.login(email.trim(), password);
    await _applySession(res);
  }

  Future<void> _applySession(CloudAuthResult res) async {
    if (res.token.isEmpty || res.user.id.isEmpty) {
      throw CloudApiException('登录响应异常，请稍后重试');
    }
    api.token = res.token;
    user.value = res.user;
    loggedIn.value = true;
    await _box.write(_kToken, res.token);
    await _box.write(_kUser, res.user.toJson());
    await _box.write(_kExpiresAt, res.expiresAt);
  }

  /// 登出：通知服务端（轻量无状态接口）并清除本地登录态。
  ///
  /// [notifyServer] 为 false 时只清本地，例如取消切换账号、或 token 已失效时。
  Future<void> logout({bool notifyServer = true}) async {
    if (notifyServer && loggedIn.value) {
      try {
        await api.logout();
      } catch (_) {
        // 网络异常不影响本地登出
      }
    }
    _clearSession();
  }

  /// 服务端返回 401 时调用：本地登录态失效
  void handleUnauthorized() {
    _clearSession();
  }

  void _clearSession() {
    api.token = null;
    user.value = null;
    loggedIn.value = false;
    _box.remove(_kToken);
    _box.remove(_kUser);
    _box.remove(_kExpiresAt);
  }
}
