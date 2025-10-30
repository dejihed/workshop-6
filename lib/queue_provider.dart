import 'dart:async' show unawaited;
import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:uuid/uuid.dart';
import 'local_queue_service.dart';
import 'geolocation_service.dart';

class QueueProvider extends ChangeNotifier {
  final SupabaseClient _supabase = Supabase.instance.client;
  final LocalQueueService _localDb = LocalQueueService();
  final GeolocationService _geoService = GeolocationService();

  List<Map<String, dynamic>> _clients = [];
  List<Map<String, dynamic>> get clients => _clients;

  Future<void> initialize() async {
    await _loadQueue();
  }

  Future<void> _loadQueue() async {
    _clients = await _localDb.getClients();
    notifyListeners();
    await _syncLocalToRemote();
    _setupRealtimeSubscription();
  }

  Future<void> _syncLocalToRemote() async {
    final unsynced = await _localDb.getUnsyncedClients();
    for (var client in unsynced) {
      try {
        final remoteClient = Map<String, dynamic>.from(client)
          ..remove('is_synced');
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
    final position = await _geoService.getCurrentPosition();
    final newClient = {
      'id': const Uuid().v4(),
      'name': name,
      'lat': position?.latitude,
      'lng': position?.longitude,
      'created_at': DateTime.now().toIso8601String(),
      'is_synced': 0,
    };

    await _localDb.insertClientLocally(newClient);
    _clients.add(newClient);
    _clients.sort((a, b) => a['created_at'].compareTo(b['created_at']));
    notifyListeners();

    try {
      await _supabase.from('clients').insert({
        'id': newClient['id'],
        'name': newClient['name'],
        'lat': newClient['lat'],
        'lng': newClient['lng'],
        'created_at': newClient['created_at'],
      });
      await _localDb.markClientAsSynced(newClient['id'].toString());
      await _refreshFromSupabase();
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

  Future<void> _refreshFromSupabase() async {
    try {
      final data = await _supabase.from('clients').select().order('created_at');
      _clients = List<Map<String, dynamic>>.from(data);
      notifyListeners();
    } catch (e) {
      print('Refresh failed: $e');
    }
  }

  void _setupRealtimeSubscription() {
    _supabase.from('clients').stream(primaryKey: ['id']).listen((data) async {
      _clients = data.map((row) => Map<String, dynamic>.from(row)).toList();
      for (final client in _clients) {
        await _localDb.insertClientLocally({...client, 'is_synced': 1});
      }
      notifyListeners();
    });
  }
}
