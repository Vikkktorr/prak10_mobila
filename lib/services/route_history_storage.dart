import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../models/route_history_entry.dart';

const _prefsKey = 'route_history_json_v1';

class RouteHistoryStorage {
  Future<List<RouteHistoryEntry>> loadAll() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_prefsKey);
    if (raw == null || raw.isEmpty) return [];

    final decoded = jsonDecode(raw);
    if (decoded is! List) return [];

    return decoded
        .whereType<Map>()
        .map((e) => RouteHistoryEntry.fromJson(Map<String, dynamic>.from(e)))
        .toList();
  }

  Future<void> prepend(RouteHistoryEntry entry) async {
    final list = await loadAll();
    list.insert(0, entry);
    const maxItems = 200;
    while (list.length > maxItems) {
      list.removeLast();
    }
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      _prefsKey,
      jsonEncode(list.map((e) => e.toJson()).toList()),
    );
  }

  Future<void> clear() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_prefsKey);
  }
}
