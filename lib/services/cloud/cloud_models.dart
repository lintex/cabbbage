/// 云端同步相关的数据模型（与 Worker 接口 JSON 一一对应）。
class CloudUser {
  const CloudUser({required this.id, required this.email, this.createdAt = 0});

  final String id;
  final String email;
  final int createdAt;

  factory CloudUser.fromJson(Map<String, dynamic> json) {
    return CloudUser(
      id: (json['id'] ?? '').toString(),
      email: (json['email'] ?? '').toString(),
      createdAt: (json['createdAt'] as num?)?.toInt() ?? 0,
    );
  }

  Map<String, dynamic> toJson() =>
      {'id': id, 'email': email, 'createdAt': createdAt};
}

/// 注册 / 登录接口返回值
class CloudAuthResult {
  const CloudAuthResult({
    required this.token,
    required this.expiresAt,
    required this.user,
  });

  final String token;
  final int expiresAt;
  final CloudUser user;

  factory CloudAuthResult.fromJson(Map<String, dynamic> json) {
    final rawUser = json['user'];
    return CloudAuthResult(
      token: (json['token'] ?? '').toString(),
      expiresAt: (json['expiresAt'] as num?)?.toInt() ?? 0,
      user: rawUser is Map
          ? CloudUser.fromJson(Map<String, dynamic>.from(rawUser))
          : const CloudUser(id: '', email: ''),
    );
  }
}

/// 一条云端变更记录（推送与拉取共用）
class CloudChange {
  const CloudChange({
    required this.collection,
    required this.id,
    required this.data,
    required this.updatedAt,
    this.deleted = false,
    this.seq = 0,
  });

  final String collection;

  /// 云端记录 id（见 CloudAdapters 中的映射规则）
  final String id;
  final Map<String, dynamic> data;

  /// 最后修改时间（毫秒时间戳），用于 Last-Write-Wins 冲突裁决
  final int updatedAt;
  final bool deleted;

  /// 服务端分配的变更序号（仅拉取时有值）
  final int seq;

  factory CloudChange.fromJson(Map<String, dynamic> json) {
    final rawData = json['data'];
    return CloudChange(
      collection: (json['collection'] ?? '').toString(),
      id: (json['id'] ?? '').toString(),
      data: rawData is Map
          ? Map<String, dynamic>.from(rawData)
          : <String, dynamic>{},
      updatedAt: (json['updatedAt'] as num?)?.toInt() ?? 0,
      deleted: json['deleted'] == true,
      seq: (json['seq'] as num?)?.toInt() ?? 0,
    );
  }

  Map<String, dynamic> toJson() => {
        'collection': collection,
        'id': id,
        'data': deleted ? <String, dynamic>{} : data,
        'updatedAt': updatedAt,
        'deleted': deleted,
      };
}

/// `/api/sync` 返回值
class SyncResponse {
  const SyncResponse({
    required this.cursor,
    required this.hasMore,
    required this.changes,
    required this.conflicts,
  });

  /// 服务端游标：下次同步以它作为 since
  final int cursor;

  /// 是否还有更多变更（拉取分页）
  final bool hasMore;

  /// 服务端返回的变更（包含自己刚推送记录的回声）
  final List<CloudChange> changes;

  /// 推送时被服务端拒绝（服务端版本更新）的记录，内容为服务端当前版本
  final List<CloudChange> conflicts;

  factory SyncResponse.fromJson(Map<String, dynamic> json) {
    List<CloudChange> parseList(dynamic raw) {
      final out = <CloudChange>[];
      if (raw is List) {
        for (final e in raw) {
          if (e is Map) {
            out.add(CloudChange.fromJson(Map<String, dynamic>.from(e)));
          }
        }
      }
      return out;
    }

    return SyncResponse(
      cursor: (json['cursor'] as num?)?.toInt() ?? 0,
      hasMore: json['hasMore'] == true,
      changes: parseList(json['changes']),
      conflicts: parseList(json['conflicts']),
    );
  }
}

/// 一次同步的结果
enum SyncOutcome {
  success,
  notLoggedIn,
  busy,
  unauthorized,
  notConfigured,
  failed,
}

/// R2 中的一个图片附件（GET /api/files 返回条目）
class CloudFileInfo {
  const CloudFileInfo({required this.name, this.size = 0, this.uploadedAt = 0});

  final String name;
  final int size;

  /// 上传时间（毫秒时间戳；服务端未返回时为 0）
  final int uploadedAt;

  factory CloudFileInfo.fromJson(Map<String, dynamic> json) {
    return CloudFileInfo(
      name: (json['name'] ?? '').toString(),
      size: (json['size'] as num?)?.toInt() ?? 0,
      uploadedAt: (json['uploaded'] as num?)?.toInt() ?? 0,
    );
  }
}

/// GET /api/files 返回值（当前账号自己的附件列表，支持分页）
class CloudFileList {
  const CloudFileList({
    required this.files,
    this.hasMore = false,
    this.nextCursor,
  });

  final List<CloudFileInfo> files;
  final bool hasMore;
  final String? nextCursor;

  factory CloudFileList.fromJson(Map<String, dynamic> json) {
    final out = <CloudFileInfo>[];
    final raw = json['files'];
    if (raw is List) {
      for (final e in raw) {
        if (e is Map) {
          out.add(CloudFileInfo.fromJson(Map<String, dynamic>.from(e)));
        }
      }
    }
    final cursor = json['nextCursor'];
    return CloudFileList(
      files: out,
      hasMore: json['hasMore'] == true,
      nextCursor: cursor == null ? null : cursor.toString(),
    );
  }
}

/// 清理云端孤儿图片附件的结果
class ImageCleanupResult {
  const ImageCleanupResult({
    this.deleted = 0,
    this.failed = 0,
    this.warnings = const <String>[],
  });

  /// 已删除的孤儿文件数
  final int deleted;

  /// 删除失败的文件数
  final int failed;

  /// 提示信息（如 R2 未绑定、部分删除失败）
  final List<String> warnings;

  bool get hasWarning => warnings.isNotEmpty;
}
