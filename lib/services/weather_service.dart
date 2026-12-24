import 'dart:async';
import 'dart:convert';
import 'dart:io';

/// 当前位置（经纬度 + 城市名）
class WeatherLocation {
  final double latitude;
  final double longitude;
  final String city;

  const WeatherLocation({
    required this.latitude,
    required this.longitude,
    required this.city,
  });
}

/// 实时天气（Open-Meteo 免费接口，无需 API Key）
class WeatherInfo {
  final double temperature;
  final int weatherCode;
  final bool isDay;
  final String city;
  final DateTime updatedAt;

  const WeatherInfo({
    required this.temperature,
    required this.weatherCode,
    required this.isDay,
    required this.city,
    required this.updatedAt,
  });

  /// 对应的天气 emoji 图标
  String get icon => WeatherService.iconOf(weatherCode, isDay: isDay);

  /// 中文天气描述
  String get description => WeatherService.descOf(weatherCode);

  Map<String, dynamic> toJson() => {
        'temperature': temperature,
        'weatherCode': weatherCode,
        'isDay': isDay,
        'city': city,
        'updatedAt': updatedAt.millisecondsSinceEpoch,
      };

  static WeatherInfo? fromJson(dynamic raw) {
    if (raw is! Map) return null;
    try {
      final m = Map<String, dynamic>.from(raw);
      return WeatherInfo(
        temperature: (m['temperature'] as num).toDouble(),
        weatherCode: (m['weatherCode'] as num).toInt(),
        isDay: m['isDay'] == true,
        city: (m['city'] ?? '').toString(),
        updatedAt: DateTime.fromMillisecondsSinceEpoch(
            (m['updatedAt'] as num).toInt()),
      );
    } catch (_) {
      return null;
    }
  }
}

/// 天气查询服务：IP 定位 + Open-Meteo 实时天气，全部为免费 HTTPS 接口。
class WeatherService {
  WeatherService._();

  static const Duration _timeout = Duration(seconds: 8);

  static Future<String> _get(String url) async {
    final client = HttpClient()..connectionTimeout = _timeout;
    try {
      final req = await client.getUrl(Uri.parse(url)).timeout(_timeout);
      req.headers.set(HttpHeaders.acceptHeader, 'application/json');
      req.headers.set(HttpHeaders.userAgentHeader, 'Cabbbage-App');
      final resp = await req.close().timeout(_timeout);
      final text =
          await resp.transform(utf8.decoder).join().timeout(_timeout);
      if (resp.statusCode < 200 || resp.statusCode >= 300) {
        throw HttpException('HTTP ${resp.statusCode}', uri: Uri.parse(url));
      }
      return text;
    } finally {
      client.close(force: true);
    }
  }

  static Future<Map<String, dynamic>?> _getJson(String url) async {
    try {
      final decoded = jsonDecode(await _get(url));
      if (decoded is Map) return Map<String, dynamic>.from(decoded);
    } catch (_) {
      // 网络异常 / 非 JSON 响应：交给调用方回退
    }
    return null;
  }

  /// 按网络出口 IP 粗略定位（免费、无需 Key）。按顺序尝试多个来源。
  static Future<WeatherLocation?> locateByIp() async {
    // 1) geojs.io
    final geo = await _getJson('https://get.geojs.io/v1/ip/geo.json');
    if (geo != null) {
      final lat = double.tryParse('${geo['latitude']}');
      final lon = double.tryParse('${geo['longitude']}');
      if (lat != null && lon != null) {
        return WeatherLocation(
          latitude: lat,
          longitude: lon,
          city: (geo['city'] ?? geo['region'] ?? '').toString(),
        );
      }
    }
    // 2) ipwho.is
    final who = await _getJson('https://ipwho.is/');
    if (who != null && who['success'] == true) {
      final lat = double.tryParse('${who['latitude']}');
      final lon = double.tryParse('${who['longitude']}');
      if (lat != null && lon != null) {
        return WeatherLocation(
          latitude: lat,
          longitude: lon,
          city: (who['city'] ?? who['region'] ?? '').toString(),
        );
      }
    }
    return null;
  }

  /// 城市名 -> 经纬度（Open-Meteo 地理编码接口）
  static Future<WeatherLocation?> geocodeCity(String name) async {
    final keyword = name.trim();
    if (keyword.isEmpty) return null;
    final url =
        'https://geocoding-api.open-meteo.com/v1/search?name=${Uri.encodeQueryComponent(keyword)}&count=1&language=zh&format=json';
    final json = await _getJson(url);
    final results = json?['results'];
    if (results is List && results.isNotEmpty && results.first is Map) {
      final r = Map<String, dynamic>.from(results.first as Map);
      final lat = double.tryParse('${r['latitude']}');
      final lon = double.tryParse('${r['longitude']}');
      if (lat != null && lon != null) {
        return WeatherLocation(
          latitude: lat,
          longitude: lon,
          city: (r['name'] ?? keyword).toString(),
        );
      }
    }
    return null;
  }

  /// 查询指定经纬度的实时天气（Open-Meteo 免费接口）
  static Future<WeatherInfo> fetchCurrent({
    required double latitude,
    required double longitude,
    String city = '',
  }) async {
    final url =
        'https://api.open-meteo.com/v1/forecast?latitude=$latitude&longitude=$longitude&current=temperature_2m,weather_code,is_day&timezone=auto';
    final json = await _getJson(url);
    final current = json?['current'];
    if (current is! Map) {
      throw const HttpException('天气接口返回异常');
    }
    final m = Map<String, dynamic>.from(current);
    return WeatherInfo(
      temperature: (m['temperature_2m'] as num?)?.toDouble() ?? 0,
      weatherCode: (m['weather_code'] as num?)?.toInt() ?? 0,
      isDay: (m['is_day'] as num?)?.toInt() != 0,
      city: city,
      updatedAt: DateTime.now(),
    );
  }

  /// WMO 天气码 -> emoji 图标（区分昼夜）
  static String iconOf(int code, {bool isDay = true}) {
    if (code == 0) return isDay ? '☀️' : '🌙';
    if (code == 1) return isDay ? '🌤️' : '🌙';
    if (code == 2) return isDay ? '⛅' : '☁️';
    if (code == 3) return '☁️';
    if (code == 45 || code == 48) return '🌫️';
    if (code >= 51 && code <= 57) return '🌦️';
    if ((code >= 61 && code <= 67) || (code >= 80 && code <= 82)) {
      return '🌧️';
    }
    if ((code >= 71 && code <= 77) || code == 85 || code == 86) {
      return '🌨️';
    }
    if (code >= 95) return '⛈️';
    return '🌤️';
  }

  /// WMO 天气码 -> 中文描述
  static String descOf(int code) {
    switch (code) {
      case 0:
        return '晴';
      case 1:
        return '少云';
      case 2:
        return '多云';
      case 3:
        return '阴';
      case 45:
      case 48:
        return '雾';
      case 51:
      case 53:
      case 55:
        return '毛毛雨';
      case 56:
      case 57:
        return '冻毛毛雨';
      case 61:
        return '小雨';
      case 63:
        return '中雨';
      case 65:
        return '大雨';
      case 66:
      case 67:
        return '冻雨';
      case 71:
        return '小雪';
      case 73:
        return '中雪';
      case 75:
        return '大雪';
      case 77:
        return '米雪';
      case 80:
        return '阵雨';
      case 81:
        return '强阵雨';
      case 82:
        return '暴雨';
      case 85:
        return '阵雪';
      case 86:
        return '强阵雪';
      case 95:
        return '雷阵雨';
      case 96:
      case 99:
        return '雷阵雨伴冰雹';
      default:
        return '多云';
    }
  }
}