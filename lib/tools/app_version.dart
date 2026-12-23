import 'package:package_info_plus/package_info_plus.dart';

/// 拼装用于展示的完整版本号。
/// 现行版本号为「两位年份.月日.时分」三段式（如 26.1223.1958），发版构建的
/// build-name 已是完整版本号，此时直接使用，不再追加 buildNumber（26122319），
/// 避免出现 26.1223.1958.26122319 这样的重复尾号。
final RegExp _dateVersionPattern = RegExp(r'^\d{2}\.\d{4}\.\d{4}$');

String formatAppVersion(String version, String buildNumber) {
  if (_dateVersionPattern.hasMatch(version) ||
      version.split('.').length >= 4) {
    return version;
  }
  final lastPart = version.split('.').last;
  final buildNum = int.tryParse(buildNumber);
  if (buildNum != null && int.tryParse(lastPart) == buildNum) {
    return version;
  }
  return buildNumber.isEmpty ? version : '$version.$buildNumber';
}

/// 读取当前安装包的真实版本号（以 PackageInfo 为准，不再依赖本地缓存）。
Future<String> readAppVersion() async {
  final info = await PackageInfo.fromPlatform();
  return formatAppVersion(info.version, info.buildNumber);
}
