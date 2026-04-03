import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:latlong2/latlong.dart';

import '../models/route_compute_result.dart';

/// Сервис маршрутов по образцу методички: OSRM API.
/// GET …/route/v1/driving/LON1,LAT1;LON2,LAT2?overview=full&geometries=geojson
class OsrmService {
  OsrmService({http.Client? client}) : _client = client ?? http.Client();

  final http.Client _client;

  static const _base =
      'https://router.project-osrm.org/route/v1/driving';

  Future<RouteComputeResult> fetchRoute(LatLng from, LatLng to) async {
    final uri = Uri.parse(
      '$_base/${from.longitude},${from.latitude};'
      '${to.longitude},${to.latitude}?overview=full&geometries=geojson',
    );

    final response = await _client.get(uri).timeout(
          const Duration(seconds: 30),
          onTimeout: () => throw OsrmException('Превышено время ожидания маршрута'),
        );

    if (response.statusCode != 200) {
      throw OsrmException(
        'Сервис маршрутов недоступен (код ${response.statusCode})',
      );
    }

    final dynamic decoded = jsonDecode(response.body);
    if (decoded is! Map<String, dynamic>) {
      throw OsrmException('Некорректный ответ маршрутизатора');
    }

    final code = decoded['code'];
    if (code != 'Ok') {
      final msg = decoded['message']?.toString() ?? 'Маршрут не найден';
      throw OsrmException(msg);
    }

    final routes = decoded['routes'];
    if (routes is! List || routes.isEmpty) {
      throw OsrmException('Не удалось построить маршрут между точками');
    }

    final first = routes.first;
    if (first is! Map<String, dynamic>) {
      throw OsrmException('Некорректные данные маршрута');
    }

    final distance = first['distance'];
    final duration = first['duration'];
    final geometry = first['geometry'];

    if (distance is! num || duration is! num) {
      throw OsrmException('В ответе нет расстояния или времени');
    }

    final points = _parseGeometry(geometry);
    if (points.length < 2) {
      throw OsrmException('Геометрия маршрута пуста или слишком короткая');
    }

    return RouteComputeResult(
      points: points,
      distanceMeters: distance.toDouble(),
      durationSeconds: duration.toDouble(),
    );
  }

  List<LatLng> _parseGeometry(dynamic geometry) {
    if (geometry is! Map<String, dynamic>) return [];
    final type = geometry['type'];
    final coords = geometry['coordinates'];
    if (type != 'LineString' || coords is! List) return [];

    final out = <LatLng>[];
    for (final c in coords) {
      if (c is List && c.length >= 2) {
        final lon = c[0];
        final lat = c[1];
        if (lon is num && lat is num) {
          out.add(LatLng(lat.toDouble(), lon.toDouble()));
        }
      }
    }
    return out;
  }

  void dispose() {
    _client.close();
  }
}

class OsrmException implements Exception {
  OsrmException(this.message);

  final String message;

  @override
  String toString() => message;
}
