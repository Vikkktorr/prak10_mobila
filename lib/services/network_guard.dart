import 'package:connectivity_plus/connectivity_plus.dart';

/// Проверка сети перед запросами к OSRM / Nominatim.
class NetworkGuard {
  NetworkGuard({Connectivity? connectivity})
      : _connectivity = connectivity ?? Connectivity();

  final Connectivity _connectivity;

  Future<bool> get hasInternet async {
    final results = await _connectivity.checkConnectivity();
    return results.any((r) => r != ConnectivityResult.none);
  }
}
