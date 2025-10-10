// lib/queue_provider.dart
import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:waiting_room_app/models/client.dart';

class QueueProvider extends ChangeNotifier {
  final List<Client> _clients = [];
  List<Client> get clients => List.unmodifiable(_clients);

  final SupabaseClient _supabase = Supabase.instance.client;
  StreamSubscription<List<Map<String, dynamic>>>? _subscription;

  QueueProvider() {
    _init();
  }

  Future<void> _init() async {
    await _fetchInitialClients();
    _setupRealtimeSubscription();
  }

  // --- Fetch initial rows from the clients table
  Future<void> _fetchInitialClients() async {
    try {
      final data = await _supabase
          .from('clients')
          .select()
          .order('created_at', ascending: true);

      debugPrint('Raw fetched data: $data');

      if (data is List) {
        _clients
          ..clear()
          ..addAll(data.map((e) => Client.fromMap(e as Map<String, dynamic>)));
        _clients.sort((a, b) => a.createdAt.compareTo(b.createdAt));
        debugPrint('Initial clients fetched: ${_clients.length}');
        notifyListeners();
      } else {
        debugPrint('Fetched data is not a List!');
      }
    } catch (e, st) {
      debugPrint('Error fetching clients: $e\n$st');
    }
  }

  // --- Realtime: listen to table changes as a stream
  void _setupRealtimeSubscription() {
    try {
      final stream = _supabase.from('clients').stream(primaryKey: ['id']);
      _subscription = stream.listen(
            (List<Map<String, dynamic>> data) {
          debugPrint('Realtime data received: $data');
          _clients
            ..clear()
            ..addAll(data.map((e) => Client.fromMap(e)));
          _clients.sort((a, b) => a.createdAt.compareTo(b.createdAt));
          notifyListeners();
        },
        onError: (err) => debugPrint('Realtime stream error: $err'),
      );
    } catch (e) {
      debugPrint('Failed to set up realtime: $e');
    }
  }

  Future<void> addClient(String name) async {
    final trimmed = name.trim();
    if (trimmed.isEmpty) return;

    try {
      await _supabase.from('clients').insert({
        'name': trimmed,
        'created_at': DateTime.now().toIso8601String(),
      });
      debugPrint('Client added: $trimmed');
    } catch (e) {
      debugPrint('addClient error: $e');
    }
  }

  Future<void> removeClient(String id) async {
    try {
      // Optimistically remove from local list
      _clients.removeWhere((client) => client.id == id);
      notifyListeners();

      // Delete from Supabase
      await _supabase.from('clients').delete().match({'id': id});
      debugPrint('Client removed: $id');
    } catch (e) {
      debugPrint('removeClient error: $e');
    }
  }


  Future<void> nextClient() async {
    if (_clients.isEmpty) return;
    await removeClient(_clients.first.id);
  }

  @override
  void dispose() {
    _subscription?.cancel();
    super.dispose();
  }
}
