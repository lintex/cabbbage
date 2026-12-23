import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:cabbbage/services/cloud/cloud_config.dart';
import 'package:cabbbage/services/cloud/cloud_models.dart';

/// 云同步接口异常。[code] 为服务端错误码或本地网络错误标记（NETWORK / NOT_CONFIGURED）。
class CloudApiException implements Exception {
  CloudApiException(this.message, {this.statusCode, this.code});

  final String message;
  final int? statusCode;
  final String? code;

  bool get isUnauthorized => statusCode == 401;
  bool get isNetworkError => code == 'NETWORK';
  bool get isNotConfigured => code == 'NOT_CONFIGURED';

  @override
  String toString() => message;
}

/// Cloudflare Worker HTTP 客户端（使用 dart:io HttpClient，不额外引入依赖）。
class CloudApi {
  CloudApi({this.baseUrl = CloudConfig.baseUrl});

  final String baseUrl;
  String? _token;

  set token(String? value) => _token = value;
  String? get token => _token;

  /// 通用 JSON 请求；非 2xx 抛出 [CloudApiException]
  Future<Map<String, dynamic>> request(
    String method,
    String path, {
    Map<String, dynamic>? body,
    Map<String, String>? query,
    bool auth = true,
  }) async {
    if (!CloudConfig.isConfigured) {
      throw CloudApiException(
        '尚未配置云同步服务地址，请修改 lib/services/cloud/cloud_config.dart 中的 baseUrl',
        code: 'NOT_CONFIGURED',
      );
    }
    final client = HttpClient()
      ..connectionTimeout = CloudConfig.connectTimeout;
    try {
      var uri = Uri.parse('$baseUrl$path');
      if (query != null && query.isNotEmpty) {
        uri = uri.replace(queryParameters: {...uri.queryParameters, ...query});
      }
      final req = await client
          .openUrl(method, uri)
          .timeout(CloudConfig.requestTimeout);
      req.headers.set(HttpHeaders.acceptHeader, 'application/json');
      req.headers.set(HttpHeaders.userAgentHeader, 'Cabbbage-App');
      if (auth && _token != null && _token!.isNotEmpty) {
        req.headers.set(HttpHeaders.authorizationHeader, 'Bearer ${_token!}');
      }
      if (body != null) {
        final bytes = utf8.encode(jsonEncode(body));
        req.headers.contentType = ContentType.json;
        req.contentLength = bytes.length;
        req.add(bytes);
      }
      final resp = await req.close().timeout(CloudConfig.requestTimeout);
      final text = await resp
          .transform(utf8.decoder)
          .join()
          .timeout(CloudConfig.requestTimeout);

      var decoded = <String, dynamic>{};
      if (text.isNotEmpty) {
        try {
          final parsed = jsonDecode(text);
          if (parsed is Map) decoded = Map<String, dynamic>.from(parsed);
        } catch (_) {
          // 非 JSON 响应按空对象处理，下面按状态码报错
        }
      }
      if (resp.statusCode >= 200 && resp.statusCode < 300) {
        return decoded;
      }
      var message = '请求失败（HTTP ${resp.statusCode}）';
      String? code;
      final err = decoded['error'];
      if (err is Map) {
        code = err['code']?.toString();
        final m = (err['message'] ?? '').toString();
        if (m.isNotEmpty) message = m;
      }
      throw CloudApiException(message, statusCode: resp.statusCode, code: code);
    } on CloudApiException {
      rethrow;
    } on TimeoutException {
      throw CloudApiException('连接云同步服务超时，请检查网络后重试', code: 'NETWORK');
    } on HandshakeException {
      throw CloudApiException('安全连接失败，请检查网络或系统时间', code: 'NETWORK');
    } on SocketException {
      throw CloudApiException('网络不可用，请检查网络连接', code: 'NETWORK');
    } on HttpException catch (e) {
      throw CloudApiException('网络请求失败：${e.message}', code: 'NETWORK');
    } catch (e) {
      throw CloudApiException('网络请求失败：$e', code: 'NETWORK');
    } finally {
      client.close(force: true);
    }
  }

  // ---------------- 账号相关 ----------------

  /// 注册：POST /api/auth/register
  Future<CloudAuthResult> register(String email, String password) async {
    final json = await request(
      'POST',
      '/api/auth/register',
      body: {'email': email, 'password': password},
      auth: false,
    );
    return CloudAuthResult.fromJson(json);
  }

  /// 登录：POST /api/auth/login
  Future<CloudAuthResult> login(String email, String password) async {
    final json = await request(
      'POST',
      '/api/auth/login',
      body: {'email': email, 'password': password},
      auth: false,
    );
    return CloudAuthResult.fromJson(json);
  }

  /// 登出：POST /api/auth/logout（轻量无状态，客户端丢弃 token 即可）
  Future<void> logout() async {
    await request('POST', '/api/auth/logout', body: const <String, dynamic>{});
  }

  /// 当前登录用户：GET /api/me
  Future<CloudUser> me() async {
    final json = await request('GET', '/api/me');
    final raw = json['user'];
    if (raw is Map) {
      return CloudUser.fromJson(Map<String, dynamic>.from(raw));
    }
    throw CloudApiException('用户信息解析失败');
  }

  /// 健康检查（不鉴权），可用于测试连通性
  Future<Map<String, dynamic>> health() =>
      request('GET', '/api/health', auth: false);

  // ---------------- 同步 / 记录 CRUD ----------------

  /// 增量同步：POST /api/sync（推送本地变更 + 拉取服务端变更）
  Future<SyncResponse> sync({
    required int since,
    required List<CloudChange> changes,
  }) async {
    final json = await request(
      'POST',
      '/api/sync',
      body: {
        'since': since,
        'changes': changes.map((e) => e.toJson()).toList(),
      },
    );
    return SyncResponse.fromJson(json);
  }

  /// 查询记录列表：GET /api/records?collection=&since=&limit=&includeDeleted=
  Future<List<CloudChange>> listRecords({
    String? collection,
    int since = 0,
    int limit = 500,
  }) async {
    final json = await request('GET', '/api/records', query: {
      if (collection != null) 'collection': collection,
      'since': '$since',
      'limit': '$limit',
    });
    final raw = json['records'];
    final out = <CloudChange>[];
    if (raw is List) {
      for (final e in raw) {
        if (e is Map) out.add(CloudChange.fromJson(Map<String, dynamic>.from(e)));
      }
    }
    return out;
  }

  /// 查询单条记录：GET /api/records/:collection/:id
  Future<CloudChange?> getRecord(String collection, String id) async {
    final json = await request(
      'GET',
      '/api/records/${Uri.encodeComponent(collection)}/${Uri.encodeComponent(id)}',
    );
    final raw = json['record'];
    if (raw is Map) return CloudChange.fromJson(Map<String, dynamic>.from(raw));
    return null;
  }

  /// 新增或修改单条记录：PUT /api/records/:collection/:id
  Future<Map<String, dynamic>> putRecord(
    String collection,
    String id,
    Map<String, dynamic> data, {
    int? updatedAt,
  }) {
    return request(
      'PUT',
      '/api/records/${Uri.encodeComponent(collection)}/${Uri.encodeComponent(id)}',
      body: {
        'data': data,
        'updatedAt': updatedAt ?? DateTime.now().millisecondsSinceEpoch,
      },
    );
  }

  /// 软删除单条记录：DELETE /api/records/:collection/:id
  Future<Map<String, dynamic>> deleteRecord(
    String collection,
    String id, {
    int? updatedAt,
  }) {
    final ts = updatedAt ?? DateTime.now().millisecondsSinceEpoch;
    return request(
      'DELETE',
      '/api/records/${Uri.encodeComponent(collection)}/${Uri.encodeComponent(id)}',
      query: {'updatedAt': '$ts'},
    );
  }
}
