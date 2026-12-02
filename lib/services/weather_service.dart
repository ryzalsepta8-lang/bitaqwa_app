import 'dart:convert';
import 'package:http/http.dart' as http;

class WeatherData {
  final String city;
  final double temperature;
  final int humidity;
  final double windSpeed;
  final int weatherCode;
  final double? tempMin;
  final double? tempMax;

  const WeatherData({
    required this.city,
    required this.temperature,
    required this.humidity,
    required this.windSpeed,
    required this.weatherCode,
    this.tempMin,
    this.tempMax,
  });

  String get emoji => WeatherService.emojiFor(weatherCode);
  String get description => WeatherService.descriptionFor(weatherCode);
}

class WeatherService {
  /// Ambil cuaca saat ini untuk nama kota. Mengembalikan null jika gagal.
  static Future<WeatherData?> fetchWeather(String cityName) async {
    try {
      // 1. Cari koordinat kota
      final geoUri = Uri.https(
        'geocoding-api.open-meteo.com',
        '/v1/search',
        {'name': cityName, 'count': '1', 'language': 'id', 'format': 'json'},
      );
      final geoRes = await http.get(geoUri);
      if (geoRes.statusCode != 200) return null;

      final geoJson = jsonDecode(geoRes.body) as Map<String, dynamic>;
      final results = geoJson['results'] as List<dynamic>?;
      if (results == null || results.isEmpty) return null;

      final place = results.first as Map<String, dynamic>;
      final lat = place['latitude'];
      final lng = place['longitude'];
      final name = place['name'] as String? ?? cityName;

      // 2. Ambil data cuaca
      final weatherUri = Uri.https(
        'api.open-meteo.com',
        '/v1/forecast',
        {
          'latitude': '$lat',
          'longitude': '$lng',
          'current':
              'temperature_2m,relative_humidity_2m,weather_code,wind_speed_10m',
          'daily': 'temperature_2m_max,temperature_2m_min',
          'timezone': 'auto',
          'forecast_days': '1',
        },
      );
      final weatherRes = await http.get(weatherUri);
      if (weatherRes.statusCode != 200) return null;

      final json = jsonDecode(weatherRes.body) as Map<String, dynamic>;
      final cur = json['current'] as Map<String, dynamic>;
      final daily = json['daily'] as Map<String, dynamic>;

      return WeatherData(
        city: name,
        temperature: (cur['temperature_2m'] as num).toDouble(),
        humidity: (cur['relative_humidity_2m'] as num).toInt(),
        windSpeed: (cur['wind_speed_10m'] as num).toDouble(),
        weatherCode: (cur['weather_code'] as num).toInt(),
        tempMax: (daily['temperature_2m_max'] as List).first?.toDouble(),
        tempMin: (daily['temperature_2m_min'] as List).first?.toDouble(),
      );
    } catch (_) {
      return null;
    }
  }

  /// Kode cuaca WMO -> emoji
  static String emojiFor(int code) {
    if (code == 0) return '☀️';
    if (code <= 2) return '⛅';
    if (code == 3) return '☁️';
    if (code == 45 || code == 48) return '🌫️';
    if (code >= 51 && code <= 57) return '🌦️';
    if (code >= 61 && code <= 67) return '🌧️';
    if (code >= 71 && code <= 77) return '❄️';
    if (code >= 80 && code <= 82) return '🌧️';
    if (code >= 85 && code <= 86) return '🌨️';
    if (code >= 95) return '⛈️';
    return '🌡️';
  }

  /// Kode cuaca WMO -> deskripsi Bahasa Indonesia
  static String descriptionFor(int code) {
    if (code == 0) return 'Cerah';
    if (code <= 2) return 'Cerah Berawan';
    if (code == 3) return 'Berawan';
    if (code == 45 || code == 48) return 'Berkabut';
    if (code >= 51 && code <= 57) return 'Gerimis';
    if (code >= 61 && code <= 67) return 'Hujan';
    if (code >= 71 && code <= 77) return 'Salju';
    if (code >= 80 && code <= 82) return 'Hujan Lebat';
    if (code >= 85 && code <= 86) return 'Hujan Salju';
    if (code >= 95) return 'Badai Petir';
    return 'Tidak Diketahui';
  }
}