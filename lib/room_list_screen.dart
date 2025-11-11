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

          return FutureBuilder<int>(
            future: qp.estimateWaitTime(room['id'].toString()),
            builder: (context, snapshot) {
              final waitTime = snapshot.data ?? 0;
              return ListTile(
                title: Text(room['name']),
                subtitle: Text(
                  'Estimated wait time: $waitTime min',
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
          );
        },
      ),
    );
  }
}
