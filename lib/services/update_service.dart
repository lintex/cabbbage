import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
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
    this.sha256 = '',
  });

  /// 规范化后的版本号，如 26.1223.1958。
  final String version;

  /// Release 的 tag，如 v26.1223.1958。
  final String tagName;

  /// Release 更新说明。
  final String notes;

  /// APK 下载地址。
  final String downloadUrl;

  /// 安装包大小（字节），未知时为 0。
  final int assetSize;

  /// 安装包 SHA-256（小写十六进制）；GitHub 未提供时为空串，此时仅校验大小。
  final String sha256;

  static String parseDigest(dynamic digest) {
    final raw = (digest ?? '').toString().trim().toLowerCase();
    if (raw.startsWith('sha256:')) {
      final hex = raw.substring('sha256:'.length);
      if (RegExp(r'^[0-9a-f]{64}$').hasMatch(hex)) return hex;
    }
    return '';
  }
}

/// 检查更新服务：从 GitHub Releases 获取最新版本并下载 APK。
class UpdateService {
  static const String repo = 'lintex/cabbbage';
  static const String apiLatestUrl =
      'https://api.github.com/repos/$repo/releases/latest';
  static const String releasesAtomUrl =
      'https://github.com/$repo/releases.atom';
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

  /// 获取 GitHub 上最新的 Release。
  ///
  /// 同时请求 GitHub API 与 Releases Atom 订阅源，谁先成功用谁：
  /// API 未登录时每个出口 IP 每小时只能请求 60 次，移动网络出口 IP 常被共享，
  /// 很容易被限流（403）或超时；Atom 订阅源没有这个限制，且同样带有完整的更新说明。
  /// 两者都失败时再回退到 releases/latest 重定向（只能拿到版本号，没有更新说明）。
  static Future<LatestRelease> fetchLatestRelease() async {
    final sources = <Future<LatestRelease>>[
      _fetchFromApi(),
      _fetchFromAtom(),
    ];
    final completer = Completer<LatestRelease>();
    Object? firstError;
    var remaining = sources.length;
    for (final source in sources) {
      source.then((release) {
        if (!completer.isCompleted) completer.complete(release);
      }, onError: (Object error) {
        firstError ??= error;
        remaining -= 1;
        if (remaining == 0 && !completer.isCompleted) {
          completer.completeError(firstError!);
        }
      });
    }
    try {
      return await completer.future;
    } catch (_) {
      try {
        return await _fetchFromRedirect();
      } catch (_) {
        final error = firstError;
        if (error is UpdateException) throw error;
        throw UpdateException('无法连接 GitHub 检查更新，请检查网络后重试');
      }
    }
  }

  /// 从 Releases Atom 订阅源获取最新版本及更新说明（无 API 限流）。
  static Future<LatestRelease> _fetchFromAtom() async {
    final client = HttpClient()
      ..connectionTimeout = const Duration(seconds: 15);
    try {
      final req = await client.getUrl(Uri.parse(releasesAtomUrl));
      req.headers.set(HttpHeaders.userAgentHeader, 'Cabbbage-App');
      final resp = await req.close().timeout(const Duration(seconds: 20));
      final body = await resp.transform(utf8.decoder).join();
      if (resp.statusCode != HttpStatus.ok) {
        throw UpdateException('更新日志订阅源返回 ${resp.statusCode}');
      }
      return parseAtomFeed(body);
    } on UpdateException {
      rethrow;
    } on TimeoutException {
      throw UpdateException('连接 GitHub 超时');
    } catch (e) {
      throw UpdateException('读取更新日志失败：$e');
    } finally {
      client.close(force: true);
    }
  }

  /// 解析 Atom 订阅源，取版本号最高的一条 Release 作为最新版本。
  static LatestRelease parseAtomFeed(String xml) {
    final entries = RegExp(r'<entry\b[^>]*>([\s\S]*?)</entry>').allMatches(xml);
    LatestRelease? best;
    String? bestVersion;
    for (final entryMatch in entries) {
      final entry = entryMatch.group(1)!;
      String? href;
      for (final link in RegExp(r'<link\b[^>]*>').allMatches(entry)) {
        final linkTag = link.group(0)!;
        final hrefMatch = RegExp(r'href="([^"]+)"').firstMatch(linkTag);
        if (hrefMatch == null) continue;
        final candidate = htmlUnescape(hrefMatch.group(1)!);
        if (linkTag.contains('rel="alternate"') ||
            candidate.contains('/tag/')) {
          href = candidate;
          break;
        }
      }
      var tag = '';
      if (href != null) {
        final tagMatch = RegExp(r'/tag/([^/?#]+)').firstMatch(href);
        if (tagMatch != null) {
          tag = Uri.decodeComponent(tagMatch.group(1)!);
        }
      }
      if (tag.isEmpty) continue;
      final version = normalizeVersion(tag);
      if (version.isEmpty) continue;
      if (bestVersion != null && compareVersions(version, bestVersion) <= 0) {
        continue;
      }
      final contentMatch =
          RegExp(r'<content\b[^>]*>([\s\S]*?)</content>').firstMatch(entry);
      final html =
          contentMatch == null ? '' : htmlUnescape(contentMatch.group(1)!);
      bestVersion = version;
      best = LatestRelease(
        version: version,
        tagName: tag,
        notes: htmlNotesToText(html),
        downloadUrl:
            'https://github.com/$repo/releases/download/$tag/Cabbbage.$version.apk',
        assetSize: 0,
      );
    }
    if (best == null) {
      throw UpdateException('未找到最新版本信息');
    }
    return best;
  }

  static final RegExp _htmlTag = RegExp(r'<[^>]*>');
  static final RegExp _htmlTagName = RegExp(r'^<\s*(/?)\s*([a-zA-Z0-9]+)');
  static final RegExp _htmlEntity =
      RegExp(r'&(#[xX][0-9a-fA-F]+|#\d+|[a-zA-Z][a-zA-Z0-9]+);');

  /// 解码 XML / HTML 实体（Atom 订阅源中的内容是转义后的 HTML）。
  static String htmlUnescape(String text) {
    if (!text.contains('&')) return text;
    return text.replaceAllMapped(_htmlEntity, (match) {
      final entity = match.group(1)!;
      if (entity.startsWith('#')) {
        final isHex =
            entity.length > 1 && (entity[1] == 'x' || entity[1] == 'X');
        final code = isHex
            ? int.tryParse(entity.substring(2), radix: 16)
            : int.tryParse(entity.substring(1));
        if (code == null || code <= 0) return match.group(0)!;
        try {
          return String.fromCharCode(code);
        } catch (_) {
          return match.group(0)!;
        }
      }
      switch (entity.toLowerCase()) {
        case 'nbsp':
          return ' ';
        case 'amp':
          return '&';
        case 'lt':
          return '<';
        case 'gt':
          return '>';
        case 'quot':
          return '"';
        case 'apos':
          return "'";
        case 'hellip':
          return '…';
        case 'mdash':
          return '—';
        case 'ndash':
          return '–';
        case 'ldquo':
          return '“';
        case 'rdquo':
          return '”';
        case 'lsquo':
          return '‘';
        case 'rsquo':
          return '’';
        case 'middot':
          return '·';
        case 'times':
          return '×';
        default:
          return match.group(0)!;
      }
    });
  }

  /// 把 Atom 订阅源里的 HTML 更新说明转成纯文本（标题、• 列表、段落）。
  static String htmlNotesToText(String html) {
    final source = html.replaceAll('\r\n', '\n').replaceAll('\r', '\n');
    final out = StringBuffer();
    var trailingNewlines = 0;
    var hasLineContent = false;
    var listDepth = 0;

    void breakLine({bool blank = false}) {
      if (out.isEmpty) return;
      final wanted = blank ? 2 : 1;
      while (trailingNewlines < wanted) {
        out.write('\n');
        trailingNewlines += 1;
      }
      hasLineContent = false;
    }

    void writeText(String raw) {
      if (raw.isEmpty) return;
      final collapsed = raw.replaceAll(RegExp(r'[ \t\n\f]+'), ' ');
      final text = hasLineContent ? collapsed : collapsed.trimLeft();
      if (text.isEmpty) return;
      out.write(text);
      trailingNewlines = 0;
      if (text.trim().isNotEmpty) hasLineContent = true;
    }

    void writeBullet() {
      breakLine();
      final depth = listDepth < 1 ? 1 : listDepth;
      out.write('${'  ' * (depth - 1)}• ');
      trailingNewlines = 0;
      hasLineContent = true;
    }

    var cursor = 0;
    for (final match in _htmlTag.allMatches(source)) {
      if (match.start > cursor) {
        writeText(htmlUnescape(source.substring(cursor, match.start)));
      }
      cursor = match.end;
      final info = _htmlTagName.firstMatch(match.group(0)!);
      if (info == null) continue;
      final closing = info.group(1) == '/';
      final tag = info.group(2)!.toLowerCase();
      switch (tag) {
        case 'br':
          breakLine();
          break;
        case 'h1':
        case 'h2':
        case 'h3':
        case 'h4':
        case 'h5':
        case 'h6':
          if (closing) {
            breakLine();
          } else {
            breakLine(blank: true);
          }
          break;
        case 'p':
        case 'blockquote':
        case 'pre':
        case 'div':
          if (closing) {
            breakLine();
          } else {
            breakLine(blank: true);
          }
          break;
        case 'ul':
        case 'ol':
          if (closing) {
            listDepth = listDepth > 0 ? listDepth - 1 : 0;
            breakLine();
          } else {
            breakLine();
            listDepth += 1;
          }
          break;
        case 'li':
          if (closing) {
            breakLine();
          } else {
            writeBullet();
          }
          break;
        default:
          break;
      }
    }
    if (cursor < source.length) {
      writeText(htmlUnescape(source.substring(cursor)));
    }
    return _normalizePlainText(out.toString());
  }

  static final RegExp _markdownHeading = RegExp(r'^\s{0,3}#{1,6}\s+(.*)$');
  static final RegExp _markdownBullet = RegExp(r'^(\s*)[-*+]\s+(.*)$');
  static final RegExp _markdownOrdered = RegExp(r'^(\s*)(\d+)[.)]\s+(.*)$');
  static final RegExp _markdownRule = RegExp(r'^\s*([-*_])(\s*\1){2,}\s*$');
  static final RegExp _markdownQuote = RegExp(r'^\s*>\s?(.*)$');

  /// 把 Release 的 Markdown 更新说明整理成与 Atom 订阅源一致的纯文本排版，
  /// 保证无论数据来自 API 还是订阅源，弹窗里看到的说明格式都一致。
  static String markdownNotesToText(String markdown) {
    if (markdown.trim().isEmpty) return '';
    final lines =
        markdown.replaceAll('\r\n', '\n').replaceAll('\r', '\n').split('\n');
    final out = <String>[];
    for (final raw in lines) {
      final line = raw.trimRight();
      if (_markdownRule.hasMatch(line)) {
        out.add('');
        continue;
      }
      final heading = _markdownHeading.firstMatch(line);
      if (heading != null) {
        var title = heading.group(1)!.trim();
        title = title.replaceFirst(RegExp(r'\s+#+\s*$'), '');
        out.add(_stripInlineMarkdown(title));
        continue;
      }
      final bullet = _markdownBullet.firstMatch(line);
      if (bullet != null) {
        final indent = bullet.group(1)!.replaceAll('\t', '  ');
        out.add('$indent• ${_stripInlineMarkdown(bullet.group(2)!)}');
        continue;
      }
      final ordered = _markdownOrdered.firstMatch(line);
      if (ordered != null) {
        final indent = ordered.group(1)!.replaceAll('\t', '  ');
        out.add('$indent${ordered.group(2)}. '
            '${_stripInlineMarkdown(ordered.group(3)!)}');
        continue;
      }
      final quote = _markdownQuote.firstMatch(line);
      if (quote != null) {
        out.add(_stripInlineMarkdown(quote.group(1)!));
        continue;
      }
      out.add(_stripInlineMarkdown(line));
    }
    return _normalizePlainText(out.join('\n'));
  }

  static String _stripInlineMarkdown(String text) {
    var s = text;
    s = s.replaceAllMapped(
        RegExp(r'!\[([^\]]*)\]\([^)]*\)'), (m) => m.group(1) ?? '');
    s = s.replaceAllMapped(
        RegExp(r'\[([^\]]+)\]\([^)]*\)'), (m) => m.group(1) ?? '');
    s = s.replaceAllMapped(RegExp(r'\*\*(.+?)\*\*'), (m) => m.group(1) ?? '');
    s = s.replaceAllMapped(RegExp(r'__(.+?)__'), (m) => m.group(1) ?? '');
    s = s.replaceAllMapped(RegExp(r'~~(.+?)~~'), (m) => m.group(1) ?? '');
    s = s.replaceAllMapped(RegExp(r'`([^`]+)`'), (m) => m.group(1) ?? '');
    return s;
  }

  static String _normalizePlainText(String text) {
    var s = text.replaceAll('\r\n', '\n').replaceAll('\r', '\n');
    s = s.replaceAll(RegExp(r'[ \t]+\n'), '\n');
    s = s.replaceAll(RegExp(r'\n{3,}'), '\n\n');
    return s.trim();
  }

  static Future<LatestRelease> _fetchFromApi() async {
    final client = HttpClient()
      ..connectionTimeout = const Duration(seconds: 15);
    try {
      final req = await client.getUrl(Uri.parse(apiLatestUrl));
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
      final digestValue = apkAsset == null ? null : apkAsset['digest'];
      return LatestRelease(
        version: version,
        tagName: tag.isNotEmpty ? tag : 'v$version',
        notes: markdownNotesToText((json['body'] ?? '').toString()),
        downloadUrl: downloadUrl,
        assetSize: sizeValue is num ? sizeValue.toInt() : 0,
        sha256: LatestRelease.parseDigest(digestValue),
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
  ///
  /// 下载过程中同步计算 SHA-256；[expectedBytes] > 0 时校验文件大小，
  /// [expectedSha256] 非空时校验摘要，不匹配会删除文件并抛 [UpdateException]。
  static Future<File> downloadApk(
    String url,
    File target, {
    required void Function(int received, int total) onProgress,
    required bool Function() isCanceled,
    int expectedBytes = 0,
    String expectedSha256 = '',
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
      final digestSink = _DigestSink();
      final digestInput = sha256.startChunkedConversion(digestSink);
      var received = 0;
      onProgress(0, total);
      await for (final chunk in resp.timeout(const Duration(seconds: 60))) {
        if (isCanceled()) throw UpdateCanceledException();
        sink.add(chunk);
        digestInput.add(chunk);
        received += chunk.length;
        onProgress(received, total);
      }
      digestInput.close();
      await sink.flush();
      await sink.close();
      sink = null;
      if (isCanceled()) throw UpdateCanceledException();
      if (total > 0 && received != total) {
        throw UpdateException('安装包下载不完整，请重试');
      }
      if (expectedBytes > 0 && received != expectedBytes) {
        throw UpdateException('安装包大小与发布信息不一致，已取消安装，请重试');
      }
      if (expectedSha256.isNotEmpty &&
          digestSink.value.toString().toLowerCase() !=
              expectedSha256.toLowerCase()) {
        throw UpdateException('安装包完整性校验失败（SHA-256 不匹配），已取消安装');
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
      final allowed = await _channel.invokeMethod<bool>('canInstallPackages');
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

/// 收集流式计算得到的 SHA-256 摘要
class _DigestSink implements Sink<Digest> {
  Digest? _digest;

  Digest get value => _digest ?? sha256.convert(const <int>[]);

  @override
  void add(Digest data) {
    _digest = data;
  }

  @override
  void close() {}
}
