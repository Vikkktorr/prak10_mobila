import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../models/route_history_entry.dart';
import '../services/route_history_storage.dart';

class HistoryScreen extends StatefulWidget {
  const HistoryScreen({super.key});

  @override
  State<HistoryScreen> createState() => _HistoryScreenState();
}

class _HistoryScreenState extends State<HistoryScreen> {
  final _storage = RouteHistoryStorage();
  late Future<List<RouteHistoryEntry>> _future;

  @override
  void initState() {
    super.initState();
    _future = _storage.loadAll();
  }

  Future<void> _reload() async {
    setState(() => _future = _storage.loadAll());
    await _future;
  }

  String _formatDistance(double meters) {
    if (meters >= 1000) {
      return '${(meters / 1000).toStringAsFixed(2)} км';
    }
    return '${meters.round()} м';
  }

  String _formatDuration(double seconds) {
    final dur = Duration(seconds: seconds.round());
    final h = dur.inHours;
    final m = dur.inMinutes.remainder(60);
    if (h > 0) {
      return '$h ч $m мин';
    }
    if (m > 0) {
      return '$m мин';
    }
    return '${dur.inSeconds} с';
  }

  @override
  Widget build(BuildContext context) {
    final dateFmt = DateFormat('dd.MM.yyyy HH:mm');

    return Scaffold(
      appBar: AppBar(
        title: const Text('История маршрутов'),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: _reload,
            tooltip: 'Обновить',
          ),
        ],
      ),
      body: FutureBuilder<List<RouteHistoryEntry>>(
        future: _future,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snapshot.hasError) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Text(
                  'Ошибка загрузки: ${snapshot.error}',
                  textAlign: TextAlign.center,
                ),
              ),
            );
          }
          final items = snapshot.data ?? [];
          if (items.isEmpty) {
            return const Center(
              child: Text('Пока нет сохранённых маршрутов'),
            );
          }
          return ListView.builder(
            padding: const EdgeInsets.symmetric(vertical: 8),
            itemCount: items.length,
            itemBuilder: (context, i) {
              final e = items[i];
              return Card(
                margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                child: ExpansionTile(
                  title: Text(
                    '${_formatDistance(e.distanceMeters)} · ${_formatDuration(e.durationSeconds)}',
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                  subtitle: Text(
                    dateFmt.format(e.createdAt.toLocal()),
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                      fontSize: 13,
                    ),
                  ),
                  children: [
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Откуда',
                            style: Theme.of(context).textTheme.labelLarge,
                          ),
                          Text(e.fromAddress),
                          const SizedBox(height: 12),
                          Text(
                            'Куда',
                            style: Theme.of(context).textTheme.labelLarge,
                          ),
                          Text(e.toAddress),
                        ],
                      ),
                    ),
                  ],
                ),
              );
            },
          );
        },
      ),
    );
  }
}
