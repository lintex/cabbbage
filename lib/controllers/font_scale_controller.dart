import 'package:cabbbage/services/cloud/cloud_sync_service.dart';
import 'package:flutter/foundation.dart';
import 'package:get/get.dart';
import 'package:get_storage/get_storage.dart';

/// 全局字体档位（小 / 中 / 大），通过 MediaQuery.textScaler 缩放全应用文字。
class FontScaleController extends GetxController {
  final GetStorage _box = GetStorage();
  static const String _key = 'font_level';

  static const Map<String, double> levelScales = {
    'small': 0.88,
    'medium': 1.0,
    'large': 1.16,
  };

  static const List<String> levelKeys = ['small', 'medium', 'large'];

  final RxString level = 'medium'.obs;

  /// 供根 builder 的 ValueListenableBuilder 监听，避免依赖 Obx 刷新。
  final ValueNotifier<double> scaleNotifier = ValueNotifier<double>(1.0);

  @override
  void onInit() {
    super.onInit();
    final saved = _box.read(_key);
    if (saved is String && levelScales.containsKey(saved)) {
      level.value = saved;
    }
    scaleNotifier.value = scale;
  }

  double get scale => levelScales[level.value] ?? 1.0;

  /// 重新从 GetStorage 读取字体档位（云端同步写回本地后调用）
  void reload() {
    final saved = _box.read(_key);
    if (saved is String && levelScales.containsKey(saved)) {
      level.value = saved;
    } else {
      level.value = 'medium';
    }
    scaleNotifier.value = scale;
  }

  String get label {
    switch (level.value) {
      case 'small':
        return '小';
      case 'large':
        return '大';
      default:
        return '中';
    }
  }

  void setLevel(String key) {
    if (!levelScales.containsKey(key)) return;
    level.value = key;
    _box.write(_key, key);
    scaleNotifier.value = scale;
    notifyCloudLocalChanged();
  }

  @override
  void onClose() {
    scaleNotifier.dispose();
    super.onClose();
  }
}
