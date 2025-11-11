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
          final capacity = (room['capacity'] ?? 10) as int;

          return FutureBuilder<int>(
            future: qp.countClientsInRoom(room['id'].toString()),
            builder: (context, snapshot) {
              if (!snapshot.hasData) {
                return const ListTile(
                  title: Text('Loading room info...'),
                );
              }
              final currentClients = snapshot.data!;
              final status =
              qp.getRoomStatus(currentClients, capacity);
              final color = qp.getStatusColor(status);

              return ListTile(
                title: Text(room['name']),
                subtitle: Text(
                  'Clients: $currentClients/$capacity • Status: $status',
                  style: TextStyle(color: color),
                ),
                trailing: Icon(Icons.circle, color: color, size: 14),
                onTap: () {
                  context
                      .read<QueueProvider>()
                      .subscribeToRoom(room['id']);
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
          );
        },
      ),
    );
  }
}
