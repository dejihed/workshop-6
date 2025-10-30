import 'package:flutter_test/flutter_test.dart';
import 'package:mockito/annotations.dart';
import 'package:mockito/mockito.dart';
import 'package:geolocator/geolocator.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:waiting_room_app/queue_provider.dart';
import 'package:waiting_room_app/geolocation_service.dart';
import 'package:waiting_room_app/local_queue_service.dart';

import 'queue_provider_geolocation_test.mocks.dart';

@GenerateMocks([GeolocationService])
void main() {
  test('addClient saves client with geolocation', () async {
    final mockGeo = MockGeolocationService();
    final mockPos = Position(
      latitude: 37.7749,
      longitude: -122.4194,
      timestamp: DateTime.now(),
      accuracy: 5.0,
    );
    when(mockGeo.getCurrentPosition()).thenAnswer((_) async => mockPos);
    final provider = QueueProvider();
// Inject mock (you may need to refactor QueueProvider to accept
    geoService in constructor)
    provider._geoService = mockGeo; // Or use dependency injection
    await provider.addClient('Test User');
    final client = provider.clients.last;
    expect(client['lat'], 37.7749);
    expect(client['lng'], -122.4194);
  });
}
