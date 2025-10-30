class Client {
  final String id;
  final String name;
  final DateTime createdAt;
  final double? lat;
  final double? lng;
  final bool isSynced; // for offline sync tracking

  Client({
    required this.id,
    required this.name,
    required this.createdAt,
    this.lat,
    this.lng,
    this.isSynced = true, // default true for Supabase-loaded clients
  });

  factory Client.fromMap(Map<String, dynamic> map) {
    return Client(
      id: map['id'].toString(),
      name: map['name'],
      createdAt: DateTime.parse(map['created_at']),
      lat: map['lat'] != null ? (map['lat'] as num).toDouble() : null,
      lng: map['lng'] != null ? (map['lng'] as num).toDouble() : null,
      isSynced: (map['is_synced'] ?? 1) == 1,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'name': name,
      'lat': lat,
      'lng': lng,
      'created_at': createdAt.toIso8601String(),
      'is_synced': isSynced ? 1 : 0,
    };
  }

  @override
  String toString() => 'Client(id: $id, name: $name, lat: $lat, lng: $lng, created_at: $createdAt, is_synced: $isSynced)';
}
