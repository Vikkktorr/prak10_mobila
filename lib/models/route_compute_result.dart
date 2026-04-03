import 'package:latlong2/latlong.dart';

/// Результат расчёта маршрута через OSRM (как в методичке: distance, duration, geometry).
class RouteComputeResult {
  const RouteComputeResult({
    required this.points,
    required this.distanceMeters,
    required this.durationSeconds,
  });

  final List<LatLng> points;
  final double distanceMeters;
  final double durationSeconds;
}
