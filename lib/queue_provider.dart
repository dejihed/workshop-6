import 'dart:async';
import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:uuid/uuid.dart';
import 'local_queue_service.dart';
import 'geolocation_service.dart';
import 'location_utils.dart';

class QueueProvider extends ChangeNotifier {
  final SupabaseClient _supabase = Supabase.instance.client;
  final LocalQueueService _localDb = LocalQueueService();
  final GeolocationService _geoService = GeolocationService();

  List<Map<String, dynamic>> _clients = [];
  List<Map<String, dynamic>> get clients => _clients;

  List<Map<String, dynamic>> _rooms = [];
  List<Map<String, dynamic>> get rooms => _rooms;

  RealtimeChannel? _channel;
  String? _currentRoomId;

  static const int averageMinutesPerClient = 5; // Waiting time per client

  Future<void> initialize() async {
    await _loadQueue();
    await _fetchRooms();
  }

  Future<void> _loadQueue() async {
    _clients = await _localDb.getClients();
    notifyListeners();
    await _syncLocalToRemote();
  }

  Future<void> _fetchRooms() async {
    try {
      final data = await _supabase.from('waiting_rooms').select();
      _rooms = List<Map<String, dynamic>>.from(data);
      notifyListeners();
    } catch (e) {
      print('Failed to fetch rooms: $e');
    }
  }

  Future<void> _syncLocalToRemote() async {
    final unsynced = await _localDb.getUnsyncedClients();
    for (var client in unsynced) {
      try {
        final remoteClient = Map<String, dynamic>.from(client)..remove('is_synced');
        await _supabase.from('clients').upsert(remoteClient);
        await _localDb.markClientAsSynced(client['id'].toString());
      } catch (e) {
        print('Sync failed for ${client['id']}: $e');
      }
    }

    _clients = await _localDb.getClients();
    notifyListeners();
  }

  Future<void> addClient(String name) async {
    final pos = await _geoService.getCurrentPosition();
    final lat = pos?.latitude ?? 0.0;
    final lng = pos?.longitude ?? 0.0;

    final roomId = await _findNearestRoom(lat, lng);
    if (roomId == null) {
      print('No room found near $lat, $lng');
      return;
    }

    final room = _rooms.firstWhere((r) => r['id'].toString() == roomId);
    final capacity = (room['capacity'] ?? 10) as int;
    final currentClients = await countClientsInRoom(roomId);
    if (currentClients >= capacity) {
      print('🚫 Room is full, cannot add client.');
      return;
    }

    final newClient = {
      'id': const Uuid().v4(),
      'name': name,
      'lat': lat,
      'lng': lng,
      'created_at': DateTime.now().toIso8601String(),
      'waiting_room_id': roomId,
      'is_synced': 0,
    };

    await _localDb.insertClientLocally(newClient);
    _clients.add(newClient);
    notifyListeners();

    try {
      await _supabase.from('clients').insert({
        'id': newClient['id'],
        'name': newClient['name'],
        'lat': lat,
        'lng': lng,
        'waiting_room_id': roomId,
        'created_at': newClient['created_at'],
      });
      await _localDb.markClientAsSynced(newClient['id'].toString());
      if (_currentRoomId == roomId) {
        await refreshRoomClients(roomId);
      }
    } catch (e) {
      print('Supabase insert failed: $e');
    }
  }

  Future<void> deleteClient(String id) async {
    try {
      await _supabase.from('clients').delete().eq('id', id);
      final db = await _localDb.database;
      await db.delete(LocalQueueService.tableName, where: 'id = ?', whereArgs: [id]);
      _clients.removeWhere((c) => c['id'].toString() == id);
      notifyListeners();
    } catch (e) {
      print('Delete failed: $e');
    }
  }

  Future<void> refreshRoomClients(String roomId) async {
    try {
      final data = await _supabase
          .from('clients')
          .select()
          .eq('waiting_room_id', roomId)
          .order('created_at');
      _clients = List<Map<String, dynamic>>.from(data);
      notifyListeners();
    } catch (e) {
      print('Refresh failed: $e');
    }
  }

  Future<String?> _findNearestRoom(double lat, double lng) async {
    if (_rooms.isEmpty) await _fetchRooms();
    double minDist = double.infinity;
    String? nearestRoomId;
    for (final room in _rooms) {
      final dist = calculateDistance(
        lat,
        lng,
        (room['latitude'] as num).toDouble(),
        (room['longitude'] as num).toDouble(),
      );
      if (dist < minDist) {
        minDist = dist;
        nearestRoomId = room['id'].toString();
      }
    }
    return nearestRoomId;
  }

  void subscribeToRoom(String roomId) {
    _channel?.unsubscribe();
    _currentRoomId = roomId;

    _channel = _supabase.channel('public:clients')
      ..onPostgresChanges(
        event: PostgresChangeEvent.all,
        schema: 'public',
        table: 'clients',
        filter: PostgresChangeFilter(
          type: PostgresChangeFilterType.eq,
          column: 'waiting_room_id',
          value: roomId,
        ),
        callback: (payload) async {
          await refreshRoomClients(roomId);
        },
      )
      ..subscribe();

    refreshRoomClients(roomId);
  }

  void unsubscribe() {
    _channel?.unsubscribe();
    _currentRoomId = null;
  }

  // ===== Capacity Feature =====
  Future<int> countClientsInRoom(String roomId) async {
    try {
      final data = await _supabase
          .from('clients')
          .select('id')
          .eq('waiting_room_id', roomId);
      return data.length;
    } catch (e) {
      print('Count query failed for room $roomId: $e');
      return 0;
    }
  }

  String getRoomStatus(int currentClients, int capacity) {
    final ratio = currentClients / capacity;
    if (ratio >= 1.0) return 'Full';
    if (ratio >= 0.7) return 'Almost Full';
    return 'Available';
  }

  Color getStatusColor(String status) {
    switch (status) {
      case 'Full':
        return Colors.red;
      case 'Almost Full':
        return Colors.orange;
      default:
        return Colors.green;
    }
  }

  // ===== Waiting Time Feature =====
  Future<int> estimateWaitTime(String roomId) async {
    try {
      final clientCount = await countClientsInRoom(roomId);
      return clientCount * averageMinutesPerClient;
    } catch (e) {
      print('Estimate wait time failed for room $roomId: $e');
      return 0;
    }
  }
}
