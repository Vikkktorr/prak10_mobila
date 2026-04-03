import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

import '../models/route_history_entry.dart';
import '../services/geocoding_service.dart';
import '../services/location_service.dart';
import '../services/network_guard.dart';
import '../services/osrm_service.dart';
import '../services/route_history_storage.dart';
import 'history_screen.dart';

/// Главный экран: FlutterMap + TileLayer / MarkerLayer / PolylineLayer (как в методичке).
class MapScreen extends StatefulWidget {
  const MapScreen({super.key});

  @override
  State<MapScreen> createState() => _MapScreenState();
}

class _MapScreenState extends State<MapScreen> {
  final MapController _mapController = MapController();
  late final OsrmService _osrm;
  late final GeocodingService _geocoding;
  final NetworkGuard _network = NetworkGuard();
  final LocationService _locationService = LocationService();
  final RouteHistoryStorage _historyStorage = RouteHistoryStorage();

  /// Режим: две точки по тапам, или «от текущего местоположения до точки на карте».
  bool _startFromUserLocation = false;

  LatLng? _pointA;
  LatLng? _pointB;
  LatLng? _userLatLng;

  List<LatLng> _routePoints = [];

  String _addressA = '—';
  String _addressB = '—';
  double? _distanceM;
  double? _durationSec;

  bool _busy = false;

  static const _moscow = LatLng(55.75, 37.62);

  @override
  void initState() {
    super.initState();
    _osrm = OsrmService();
    _geocoding = GeocodingService();
  }

  @override
  void dispose() {
    _osrm.dispose();
    _geocoding.dispose();
    _mapController.dispose();
    super.dispose();
  }

  void _showError(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  Future<void> _ensureNetwork() async {
    final ok = await _network.hasInternet;
    if (!ok) {
      throw StateError('Нет подключения к интернету');
    }
  }

  void _resetRouteUi() {
    setState(() {
      _routePoints = [];
      _distanceM = null;
      _durationSec = null;
    });
  }

  void _resetAll() {
    setState(() {
      _pointA = null;
      _pointB = null;
      _routePoints = [];
      _addressA = '—';
      _addressB = '—';
      _distanceM = null;
      _durationSec = null;
    });
  }

  void _onMapTap(TapPosition tapPosition, LatLng point) {
    unawaited(_handleMapTap(tapPosition, point));
  }

  Future<void> _handleMapTap(TapPosition _, LatLng point) async {
    late final LatLng? newA;
    late final LatLng? newB;

    setState(() {
      _resetRouteUi();
      if (_startFromUserLocation) {
        _pointB = point;
        _pointA = null;
        _addressA = '—';
        _addressB = '—';
        newA = null;
        newB = point;
      } else {
        if (_pointA == null) {
          _pointA = point;
          _pointB = null;
        } else if (_pointB == null) {
          _pointB = point;
        } else {
          _pointA = point;
          _pointB = null;
        }
        _addressA = '—';
        _addressB = '—';
        newA = _pointA;
        newB = _pointB;
      }
    });

    if (_startFromUserLocation) {
      try {
        await _reverseGeocodeForB(point);
      } catch (_) {}
      await _buildRouteFromUserTo(point);
      return;
    }

    if (newA != null && newB == null) {
      try {
        await _reverseGeocodeForA(newA!);
      } catch (_) {}
      return;
    }
    if (newA != null && newB != null) {
      final a = newA!;
      final b = newB!;
      try {
        await _reverseGeocodeForA(a);
        await _reverseGeocodeForB(b);
      } catch (_) {}
      await _buildRouteBetween(a, b);
    }
  }

  Future<void> _reverseGeocodeForA(LatLng p) async {
    try {
      await _ensureNetwork();
      final addr = await _geocoding.reverse(p);
      if (!mounted) return;
      setState(() => _addressA = addr);
    } on GeocodingException catch (e) {
      if (!mounted) return;
      setState(() => _addressA = e.message);
      _showError('Адрес начала: $e');
    } catch (e) {
      if (!mounted) return;
      setState(() => _addressA = 'Не удалось получить адрес');
      _showError('$e');
    }
  }

  Future<void> _reverseGeocodeForB(LatLng p) async {
    try {
      await _ensureNetwork();
      final addr = await _geocoding.reverse(p);
      if (!mounted) return;
      setState(() => _addressB = addr);
    } on GeocodingException catch (e) {
      if (!mounted) return;
      setState(() => _addressB = e.message);
      _showError('Адрес конца: $e');
    } catch (e) {
      if (!mounted) return;
      setState(() => _addressB = 'Не удалось получить адрес');
      _showError('$e');
    }
  }

  Future<void> _buildRouteBetween(LatLng a, LatLng b) async {
    setState(() => _busy = true);
    try {
      await _ensureNetwork();
      final route = await _osrm.fetchRoute(a, b);
      if (!mounted) return;
      setState(() {
        _routePoints = route.points;
        _distanceM = route.distanceMeters;
        _durationSec = route.durationSeconds;
      });
      _fitCameraTo(route.points);
      await _saveHistory();
    } on OsrmException catch (e) {
      _showError('Маршрут: $e');
    } catch (e) {
      _showError('$e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _buildRouteFromUserTo(LatLng destination) async {
    setState(() => _busy = true);
    try {
      await _ensureNetwork();
      final origin = await _locationService.getCurrentLatLng();
      _userLatLng = origin;
      if (!mounted) return;
      setState(() {});

      try {
        final addr = await _geocoding.reverse(origin);
        if (mounted) setState(() => _addressA = addr);
      } on GeocodingException catch (e) {
        if (mounted) setState(() => _addressA = e.message);
      } catch (_) {
        if (mounted) setState(() => _addressA = 'Адрес не определён');
      }

      final route = await _osrm.fetchRoute(origin, destination);
      if (!mounted) return;
      setState(() {
        _routePoints = route.points;
        _distanceM = route.distanceMeters;
        _durationSec = route.durationSeconds;
      });
      _fitCameraTo([...route.points, origin]);
      await _saveHistory();
    } on LocationException catch (e) {
      _showError('$e');
    } on OsrmException catch (e) {
      _showError('Маршрут: $e');
    } catch (e) {
      _showError('$e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _saveHistory() async {
    final dist = _distanceM;
    final dur = _durationSec;
    if (dist == null || dur == null) return;
    if (_addressA == '—' && _addressB == '—') return;

    final entry = RouteHistoryEntry(
      id: DateTime.now().microsecondsSinceEpoch.toString(),
      fromAddress: _addressA,
      toAddress: _addressB,
      distanceMeters: dist,
      durationSeconds: dur,
      createdAt: DateTime.now().toUtc(),
    );
    try {
      await _historyStorage.prepend(entry);
    } catch (_) {
      /* не мешаем UX */
    }
  }

  void _fitCameraTo(List<LatLng> pts) {
    if (pts.length < 2) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final bounds = LatLngBounds.fromPoints(pts);
      _mapController.fitCamera(
        CameraFit.bounds(
          bounds: bounds,
          padding: const EdgeInsets.fromLTRB(48, 160, 48, 280),
        ),
      );
    });
  }

  Future<void> _goToMyLocation() async {
    setState(() => _busy = true);
    try {
      final p = await _locationService.getCurrentLatLng();
      _userLatLng = p;
      if (!mounted) return;
      _mapController.move(p, 15);
      setState(() {});
    } on LocationException catch (e) {
      _showError('$e');
    } catch (e) {
      _showError('$e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  String _distanceLabel() {
    final m = _distanceM;
    if (m == null) return '—';
    if (m >= 1000) return '${(m / 1000).toStringAsFixed(2)} км';
    return '${m.round()} м';
  }

  String _durationLabel() {
    final s = _durationSec;
    if (s == null) return '—';
    final d = Duration(seconds: s.round());
    final h = d.inHours;
    final min = d.inMinutes.remainder(60);
    if (h > 0) return '≈ $h ч $min мин';
    if (min > 0) return '≈ $min мин';
    return '≈ ${d.inSeconds} с';
  }

  @override
  Widget build(BuildContext context) {
    final polylines = <Polyline<Object>>[];
    if (_routePoints.length >= 2) {
      polylines.add(
        Polyline<Object>(
          points: _routePoints,
          strokeWidth: 5,
          color: Theme.of(context).colorScheme.primary,
        ),
      );
    }

    final markers = <Marker>[];
    if (_pointA != null && !_startFromUserLocation) {
      markers.add(
        Marker(
          width: 48,
          height: 48,
          point: _pointA!,
          alignment: Alignment.bottomCenter,
          child: const Icon(Icons.trip_origin, color: Colors.green, size: 40),
        ),
      );
    }
    if (_pointB != null) {
      markers.add(
        Marker(
          width: 48,
          height: 48,
          point: _pointB!,
          alignment: Alignment.bottomCenter,
          child: const Icon(Icons.place, color: Colors.red, size: 40),
        ),
      );
    }
    if (_userLatLng != null) {
      markers.add(
        Marker(
          width: 44,
          height: 44,
          point: _userLatLng!,
          alignment: Alignment.center,
          child: Icon(Icons.my_location, color: Colors.blue.shade700, size: 36),
        ),
      );
    }

    return Scaffold(
      appBar: AppBar(
        title: const Text('Маршруты OSM'),
        actions: [
          IconButton(
            icon: const Icon(Icons.history),
            tooltip: 'История',
            onPressed: () {
              Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => const HistoryScreen(),
                ),
              );
            },
          ),
        ],
      ),
      body: Stack(
        children: [
          FlutterMap(
            mapController: _mapController,
            options: MapOptions(
              initialCenter: _moscow,
              initialZoom: 12,
              onTap: _onMapTap,
            ),
            children: [
              TileLayer(
                urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                userAgentPackageName: 'com.prak10.prak10',
              ),
              PolylineLayer<Object>(polylines: polylines),
              MarkerLayer(markers: markers),
              RichAttributionWidget(
                attributions: const [
                  TextSourceAttribution('OpenStreetMap contributors'),
                ],
              ),
            ],
          ),
          if (_busy)
            const Positioned.fill(
              child: IgnorePointer(
                child: Center(
                  child: Card(
                    child: Padding(
                      padding: EdgeInsets.all(20),
                      child: CircularProgressIndicator(),
                    ),
                  ),
                ),
              ),
            ),
          Positioned(
            left: 12,
            right: 12,
            top: 8,
            child: Material(
              elevation: 2,
              borderRadius: BorderRadius.circular(12),
              color: Theme.of(context).colorScheme.surfaceContainerHigh,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    SegmentedButton<bool>(
                      segments: const [
                        ButtonSegment(
                          value: false,
                          label: Text('Две точки'),
                          icon: Icon(Icons.touch_app, size: 18),
                        ),
                        ButtonSegment(
                          value: true,
                          label: Text('От меня'),
                          icon: Icon(Icons.near_me, size: 18),
                        ),
                      ],
                      selected: {_startFromUserLocation},
                      onSelectionChanged: (s) {
                        setState(() {
                          _startFromUserLocation = s.first;
                          _resetAll();
                        });
                      },
                    ),
                    const SizedBox(height: 8),
                    Text(
                      _startFromUserLocation
                          ? 'Нажмите на карте точку назначения. Старт — ваше местоположение.'
                          : 'Первое нажатие — начало, второе — конец. Третье сбрасывает и задаёт новое начало.',
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ],
                ),
              ),
            ),
          ),
          Positioned(
            left: 12,
            right: 12,
            bottom: 12,
            child: Material(
              elevation: 4,
              borderRadius: BorderRadius.circular(12),
              color: Theme.of(context).colorScheme.surface,
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text('Начало', style: Theme.of(context).textTheme.labelLarge),
                    Text(_addressA, maxLines: 3, overflow: TextOverflow.ellipsis),
                    const Divider(height: 16),
                    Text('Конец', style: Theme.of(context).textTheme.labelLarge),
                    Text(_addressB, maxLines: 3, overflow: TextOverflow.ellipsis),
                    const Divider(height: 16),
                    Row(
                      children: [
                        Expanded(
                          child: Text('Расстояние: ${_distanceLabel()}'),
                        ),
                        Expanded(
                          child: Text('В пути: ${_durationLabel()}'),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
          Positioned(
            right: 16,
            bottom: 220,
            child: Column(
              children: [
                FloatingActionButton.small(
                  heroTag: 'loc',
                  onPressed: _busy ? null : _goToMyLocation,
                  tooltip: 'К моему местоположению',
                  child: const Icon(Icons.my_location),
                ),
                const SizedBox(height: 12),
                FloatingActionButton.small(
                  heroTag: 'reset',
                  onPressed: _busy ? null : _resetAll,
                  tooltip: 'Сбросить точки и маршрут',
                  child: const Icon(Icons.clear_all),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
