import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'queue_provider.dart';
import 'waiting_room_screen.dart';

class RoomListScreen extends StatelessWidget {
  const RoomListScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final qp = context.watch<QueueProvider>();

    return Scaffold(
      appBar: AppBar(title: const Text('Select Waiting Room')),
      body: qp.rooms.isEmpty
          ? const Center(child: CircularProgressIndicator())
          : ListView.builder(
        itemCount: qp.rooms.length,
        itemBuilder: (_, i) {
          final room = qp.rooms[i];
          return ListTile(
            title: Text(room['name']),
            subtitle: Text(
              'lat: ${room['latitude']}, lng: ${room['longitude']}',
            ),
            onTap: () {
              context.read<QueueProvider>().subscribeToRoom(room['id']);
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => WaitingRoomScreen(
                    roomId: room['id'],
                    roomName: room['name'],
                  ),
                ),
              );
            },
          );
        },
      ),
    );
  }
}
