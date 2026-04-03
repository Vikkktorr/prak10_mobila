import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:latlong2/latlong.dart';

/// Обратное геокодирование через Nominatim (OpenStreetMap) — реальные адреса.
class GeocodingService {
  GeocodingService({http.Client? client}) : _client = client ?? http.Client();

  final http.Client _client;

  static const _userAgent = 'Prak10StudentApp/1.0 (Flutter; practice)';

  Future<String> reverse(LatLng point) async {
    final uri = Uri.https('nominatim.openstreetmap.org', '/reverse', {
      'lat': point.latitude.toString(),
      'lon': point.longitude.toString(),
      'format': 'json',
      'accept-language': 'ru',
    });

    final response = await _client.get(
      uri,
      headers: {'User-Agent': _userAgent},
    ).timeout(
      const Duration(seconds: 15),
      onTimeout: () => throw GeocodingException('Таймаут при запросе адреса'),
    );

    if (response.statusCode != 200) {
      throw GeocodingException('Адрес не получен (HTTP ${response.statusCode})');
    }

    final dynamic decoded = jsonDecode(response.body);
    if (decoded is! Map<String, dynamic>) {
      throw GeocodingException('Некорректный ответ геокодера');
    }

    final display = decoded['display_name'] as String?;
    if (display == null || display.isEmpty) {
      throw GeocodingException('Для этих координат нет адреса');
    }
    return display;
  }

  void dispose() {
    _client.close();
  }
}

class GeocodingException implements Exception {
  GeocodingException(this.message);

  final String message;

  @override
  String toString() => message;
}
