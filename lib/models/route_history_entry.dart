class RouteHistoryEntry {
  RouteHistoryEntry({
    required this.id,
    required this.fromAddress,
    required this.toAddress,
    required this.distanceMeters,
    required this.durationSeconds,
    required this.createdAt,
  });

  final String id;
  final String fromAddress;
  final String toAddress;
  final double distanceMeters;
  final double durationSeconds;
  final DateTime createdAt;

  Map<String, dynamic> toJson() => {
        'id': id,
        'fromAddress': fromAddress,
        'toAddress': toAddress,
        'distanceMeters': distanceMeters,
        'durationSeconds': durationSeconds,
        'createdAt': createdAt.toIso8601String(),
      };

  factory RouteHistoryEntry.fromJson(Map<String, dynamic> j) {
    return RouteHistoryEntry(
      id: j['id'] as String,
      fromAddress: j['fromAddress'] as String,
      toAddress: j['toAddress'] as String,
      distanceMeters: (j['distanceMeters'] as num).toDouble(),
      durationSeconds: (j['durationSeconds'] as num).toDouble(),
      createdAt: DateTime.parse(j['createdAt'] as String),
    );
  }
}
