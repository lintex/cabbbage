import 'package:cabbbage/services/weather_service.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:get_storage/get_storage.dart';

/// 顶部天气图标：优先手动设置的城市，否则按网络 IP 自动定位；
/// 数据来自 Open-Meteo 免费接口，结果本地缓存 30 分钟，离线时沿用上次结果。
class WeatherController extends GetxController with WidgetsBindingObserver {
  static const String _kCache = 'weather_cache';
  static const String _kCity = 'weather_city';
  static const Duration _refreshInterval = Duration(minutes: 30);

  final GetStorage _box = GetStorage();

  /// 顶部标题里的天气图标（默认值与旧版写死的图标一致）
  final RxString icon = '🌤️'.obs;

  /// 天气描述（晴 / 多云 / 小雨…）
  final RxString description = ''.obs;

  /// 当前天气对应的城市
  final RxString city = ''.obs;

  /// 实时温度（℃），未获取到时为 null
  final RxnDouble temperature = RxnDouble();

  bool _loading = false;

  /// 用户手动设置的城市（为空表示自动定位）
  String get manualCity => (_box.read(_kCity) ?? '').toString().trim();

  @override
  void onInit() {
    super.onInit();
    WidgetsBinding.instance.addObserver(this);
    final cached = _readCache();
    if (cached != null) _apply(cached);
    refreshWeather();
  }

  @override
  void onClose() {
    WidgetsBinding.instance.removeObserver(this);
    super.onClose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // 回到前台时，如果缓存已过期就顺手刷新
    if (state == AppLifecycleState.resumed) refreshWeather();
  }

  WeatherInfo? _readCache() {
    final raw = _box.read(_kCache);
    final info = WeatherInfo.fromJson(raw);
    if (info == null) return null;
    return info;
  }

  void _apply(WeatherInfo info) {
    icon.value = info.icon;
    description.value = info.description;
    city.value = info.city;
    temperature.value = info.temperature;
  }

  /// 手动设置城市；传空字符串表示恢复自动定位
  Future<void> setCity(String name) async {
    final value = name.trim();
    if (value.isEmpty) {
      await _box.remove(_kCity);
    } else {
      await _box.write(_kCity, value);
    }
    await refreshWeather(force: true);
  }

  Future<void> refreshWeather({bool force = false}) async {
    if (_loading) return;
    final cached = _readCache();
    if (!force &&
        cached != null &&
        DateTime.now().difference(cached.updatedAt) < _refreshInterval) {
      _apply(cached);
      return;
    }
    _loading = true;
    try {
      WeatherLocation? loc;
      final manual = manualCity;
      if (manual.isNotEmpty) {
        loc = await WeatherService.geocodeCity(manual);
      }
      loc ??= await WeatherService.locateByIp();
      if (loc == null) {
        throw Exception('无法获取当前定位');
      }
      final info = await WeatherService.fetchCurrent(
        latitude: loc.latitude,
        longitude: loc.longitude,
        city: loc.city,
      );
      await _box.write(_kCache, info.toJson());
      _apply(info);
    } catch (e) {
      debugPrint('[Weather] 获取天气失败：$e');
      if (cached != null) _apply(cached);
    } finally {
      _loading = false;
    }
  }
}