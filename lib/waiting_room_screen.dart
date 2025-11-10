import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'queue_provider.dart';
import 'connectivity_service.dart';

class WaitingRoomScreen extends StatelessWidget {
  final String roomId;
  final String roomName;

  const WaitingRoomScreen({
    super.key,
    required this.roomId,
    required this.roomName,
  });

  @override
  Widget build(BuildContext context) {
    final qp = context.watch<QueueProvider>();
    final conn = context.watch<ConnectivityService>();
    final controller = TextEditingController();

    return Scaffold(
      appBar: AppBar(title: Text(roomName)),
      body: Column(
        children: [
          if (!conn.isOnline)
            Container(
              width: double.infinity,
              color: Colors.redAccent,
              padding: const EdgeInsets.all(8),
              child: const Text(
                '⚠ Offline Mode: data will sync when reconnected.',
                textAlign: TextAlign.center,
                style: TextStyle(color: Colors.white),
              ),
            ),
          Expanded(
            child: qp.clients.isEmpty
                ? const Center(child: Text('No clients yet'))
                : ListView.builder(
              itemCount: qp.clients.length,
              itemBuilder: (_, i) {
                final client = qp.clients[i];
                return ListTile(
                  leading: const Icon(Icons.person),
                  title: Text(client['name'] ?? 'Unnamed'),
                  subtitle: Text(
                      'Added: ${client['created_at']?.substring(0, 19) ?? ''}'),
                  trailing: IconButton(
                    icon: const Icon(Icons.delete, color: Colors.red),
                    onPressed: () async {
                      // Call provider to delete client
                      await context.read<QueueProvider>()
                          .deleteClient(client['id'].toString());
                    },
                  ),
                );
              },
            ),
          ),

          Padding(
            padding: const EdgeInsets.all(8),
            child: Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: controller,
                    decoration: const InputDecoration(
                      hintText: 'Enter client name',
                    ),
                  ),
                ),
                ElevatedButton(
                  onPressed: () async {
                    final name = controller.text.trim();
                    if (name.isEmpty) return;
                    await context.read<QueueProvider>().addClient(name);
                    controller.clear();
                  },
                  child: const Text('Add'),
                )
              ],
            ),
          )
        ],
      ),
    );
  }
}
