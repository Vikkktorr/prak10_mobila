import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart';

class LocationService {
  Future<LatLng> getCurrentLatLng() async {
    final enabled = await Geolocator.isLocationServiceEnabled();
    if (!enabled) {
      throw LocationException('Службы геолокации выключены. Включите GPS в настройках.');
    }

    var permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
    }
    if (permission == LocationPermission.denied) {
      throw LocationException('Доступ к геолокации запрещён.');
    }
    if (permission == LocationPermission.deniedForever) {
      throw LocationException(
        'Геолокация заблокирована. Разрешите доступ в настройках приложения.',
      );
    }

    try {
      final pos = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
          timeLimit: Duration(seconds: 25),
        ),
      );
      return LatLng(pos.latitude, pos.longitude);
    } on Exception catch (e) {
      throw LocationException('Не удалось определить местоположение: $e');
    }
  }
}

class LocationException implements Exception {
  LocationException(this.message);

  final String message;

  @override
  String toString() => message;
}
