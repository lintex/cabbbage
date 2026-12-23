import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';

/// 检查更新 / 下载安装包相关异常。
class UpdateException implements Exception {
  UpdateException(this.message);

  final String message;

  @override
  String toString() => message;
}

/// 用户取消下载。
class UpdateCanceledException implements Exception {}

/// GitHub Release 最新版本信息。
class LatestRelease {
  LatestRelease({
    required this.version,
    required this.tagName,
    required this.notes,
    required this.downloadUrl,
    required this.assetSize,
  });

  /// 规范化后的版本号，如 2026.12.23.1501。
  final String version;

  /// Release 的 tag，如 v2026.12.23.1501。
  final String tagName;

  /// Release 更新说明。
  final String notes;

  /// APK 下载地址。
  final String downloadUrl;

  /// 安装包大小（字节），未知时为 0。
  final int assetSize;
}

/// 检查更新服务：从 GitHub Releases 获取最新版本并下载 APK。
class UpdateService {
  static const String repo = 'lintex/cabbbage';
  static const String apiLatestUrl =
      'https://api.github.com/repos/$repo/releases/latest';
  static const String releasesPageUrl =
      'https://github.com/$repo/releases/latest';

  /// 复用 MainActivity 中已有的原生通道，用于调起系统安装器与授权设置。
  static const MethodChannel _channel = MethodChannel('cabbbage/export');

  /// 去掉可能存在的 v 前缀。
  static String normalizeVersion(String raw) {
    var v = raw.trim();
    while (v.startsWith('v') || v.startsWith('V')) {
      v = v.substring(1);
    }
    return v;
  }

  static List<int> _parts(String raw) {
    final normalized = normalizeVersion(raw);
    if (normalized.isEmpty) return const [];
    return normalized
        .split('.')
        .map((e) => int.tryParse(e.trim()) ?? 0)
        .toList();
  }

  /// 逐段比较版本号：a > b 返回 1，相等返回 0，a < b 返回 -1。
  static int compareVersions(String a, String b) {
    final pa = _parts(a);
    final pb = _parts(b);
    final len = pa.length > pb.length ? pa.length : pb.length;
    for (var i = 0; i < len; i++) {
      final x = i < pa.length ? pa[i] : 0;
      final y = i < pb.length ? pb[i] : 0;
      if (x != y) return x > y ? 1 : -1;
    }
    return 0;
  }

  /// latest 是否比 current 新。
  static bool isNewer(String latest, String current) =>
      compareVersions(latest, current) > 0;

  /// 获取 GitHub 上最新的 Release，优先走 API，失败时回退到 releases/latest 重定向。
  static Future<LatestRelease> fetchLatestRelease() async {
    Object? apiError;
    try {
      return await _fetchFromApi();
    } catch (e) {
      apiError = e;
    }
    try {
      return await _fetchFromRedirect();
    } catch (_) {
      if (apiError is UpdateException) throw apiError;
      throw UpdateException('无法连接 GitHub 检查更新，请检查网络后重试');
    }
  }

  static Future<LatestRelease> _fetchFromApi() async {
    final client = HttpClient()
      ..connectionTimeout = const Duration(seconds: 15);
    try {
      final req =
          await client.getUrl(Uri.parse(apiLatestUrl));
      req.headers.set(HttpHeaders.acceptHeader, 'application/vnd.github+json');
      req.headers.set(HttpHeaders.userAgentHeader, 'Cabbbage-App');
      final resp = await req.close().timeout(const Duration(seconds: 20));
      final body = await resp.transform(utf8.decoder).join();
      if (resp.statusCode != HttpStatus.ok) {
        throw UpdateException('GitHub 接口返回 ${resp.statusCode}');
      }
      final json = jsonDecode(body);
      if (json is! Map<String, dynamic>) {
        throw UpdateException('最新版本信息解析失败');
      }
      final tag = (json['tag_name'] ?? '').toString().trim();
      final name = (json['name'] ?? '').toString().trim();
      final version = normalizeVersion(tag.isNotEmpty ? tag : name);
      if (version.isEmpty) {
        throw UpdateException('未找到最新版本信息');
      }

      Map<String, dynamic>? apkAsset;
      final assets = json['assets'];
      if (assets is List) {
        for (final item in assets) {
          if (item is! Map) continue;
          final asset = Map<String, dynamic>.from(item);
          final assetName = (asset['name'] ?? '').toString();
          if (!assetName.toLowerCase().endsWith('.apk')) continue;
          if (assetName.contains(version)) {
            apkAsset = asset;
            break;
          }
          apkAsset ??= asset;
        }
      }

      final downloadUrl = apkAsset != null
          ? (apkAsset['browser_download_url'] ?? '').toString()
          : 'https://github.com/$repo/releases/download/$tag/Cabbbage.$version.apk';
      if (downloadUrl.isEmpty) {
        throw UpdateException('未找到可下载的安装包');
      }

      final sizeValue = apkAsset == null ? null : apkAsset['size'];
      return LatestRelease(
        version: version,
        tagName: tag.isNotEmpty ? tag : 'v$version',
        notes: (json['body'] ?? '').toString().trim(),
        downloadUrl: downloadUrl,
        assetSize: sizeValue is num ? sizeValue.toInt() : 0,
      );
    } on UpdateException {
      rethrow;
    } on TimeoutException {
      throw UpdateException('连接 GitHub 超时');
    } catch (e) {
      throw UpdateException('检查更新失败：$e');
    } finally {
      client.close(force: true);
    }
  }

  static Future<LatestRelease> _fetchFromRedirect() async {
    final client = HttpClient()
      ..connectionTimeout = const Duration(seconds: 15);
    try {
      final req = await client.getUrl(Uri.parse(releasesPageUrl));
      req.followRedirects = false;
      req.headers.set(HttpHeaders.userAgentHeader, 'Cabbbage-App');
      final resp = await req.close().timeout(const Duration(seconds: 20));
      final location = resp.headers.value(HttpHeaders.locationHeader) ?? '';
      await resp.drain<void>();
      final match = RegExp(r'/tag/([^/?#]+)').firstMatch(location);
      if (match == null) {
        throw UpdateException('无法获取最新版本信息');
      }
      final tag = Uri.decodeComponent(match.group(1)!);
      final version = normalizeVersion(tag);
      if (version.isEmpty) {
        throw UpdateException('无法获取最新版本信息');
      }
      return LatestRelease(
        version: version,
        tagName: tag,
        notes: '',
        downloadUrl:
            'https://github.com/$repo/releases/download/$tag/Cabbbage.$version.apk',
        assetSize: 0,
      );
    } finally {
      client.close(force: true);
    }
  }

  /// 下载安装包到 [target]，通过 [onProgress] 回报进度。
  static Future<File> downloadApk(
    String url,
    File target, {
    required void Function(int received, int total) onProgress,
    required bool Function() isCanceled,
  }) async {
    final client = HttpClient()
      ..connectionTimeout = const Duration(seconds: 20);
    IOSink? sink;
    try {
      if (isCanceled()) throw UpdateCanceledException();
      final req = await client.getUrl(Uri.parse(url));
      req.headers.set(HttpHeaders.userAgentHeader, 'Cabbbage-App');
      final resp = await req.close().timeout(const Duration(seconds: 30));
      if (resp.statusCode != HttpStatus.ok) {
        throw UpdateException('下载失败（HTTP ${resp.statusCode}）');
      }
      final total = resp.contentLength > 0 ? resp.contentLength : 0;
      await target.parent.create(recursive: true);
      if (await target.exists()) {
        await target.delete();
      }
      sink = target.openWrite();
      var received = 0;
      onProgress(0, total);
      await for (final chunk in resp.timeout(const Duration(seconds: 60))) {
        if (isCanceled()) throw UpdateCanceledException();
        sink.add(chunk);
        received += chunk.length;
        onProgress(received, total);
      }
      await sink.flush();
      await sink.close();
      sink = null;
      if (isCanceled()) throw UpdateCanceledException();
      if (total > 0 && received != total) {
        throw UpdateException('安装包下载不完整，请重试');
      }
      return target;
    } on UpdateException {
      await _cleanup(sink, target);
      rethrow;
    } on UpdateCanceledException {
      await _cleanup(sink, target);
      rethrow;
    } on TimeoutException {
      await _cleanup(sink, target);
      throw UpdateException('下载超时，请检查网络后重试');
    } on SocketException {
      await _cleanup(sink, target);
      throw UpdateException('网络连接失败，请检查网络后重试');
    } catch (e) {
      await _cleanup(sink, target);
      throw UpdateException('下载失败：$e');
    } finally {
      client.close(force: true);
    }
  }

  static Future<void> _cleanup(IOSink? sink, File target) async {
    try {
      await sink?.close();
    } catch (_) {}
    try {
      if (await target.exists()) await target.delete();
    } catch (_) {}
  }

  /// 是否已允许安装未知来源应用（Android 8+）。
  static Future<bool> canInstallPackages() async {
    if (!Platform.isAndroid) return false;
    try {
      final allowed =
          await _channel.invokeMethod<bool>('canInstallPackages');
      return allowed ?? true;
    } on MissingPluginException {
      return true;
    }
  }

  /// 打开系统的「安装未知应用」授权页。
  static Future<void> openInstallPermissionSettings() async {
    if (!Platform.isAndroid) return;
    await _channel.invokeMethod('openInstallPermissionSettings');
  }

  /// 调起系统安装器安装 APK。
  static Future<void> installApk(String path) async {
    await _channel.invokeMethod('installApk', {'path': path});
  }

  static String describeError(Object error) {
    if (error is UpdateException) return error.message;
    if (error is PlatformException) {
      return error.message ?? error.code;
    }
    return error.toString();
  }
}
