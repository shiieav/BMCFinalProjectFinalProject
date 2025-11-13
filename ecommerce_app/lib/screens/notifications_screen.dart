import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'order_history_screen.dart';
import 'chat_screen.dart';

class NotificationsScreen extends StatelessWidget {
  const NotificationsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Notifications')),
        body: const Center(child: Text('Please sign in to view notifications.')),
      );
    }

    final query = FirebaseFirestore.instance
        .collection('notifications')
        .where('userId', isEqualTo: user.uid);

    return Scaffold(
      appBar: AppBar(title: const Text('Notifications')),
      body: StreamBuilder<QuerySnapshot>(
        stream: query.snapshots(),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          final docs = (snapshot.data?.docs ?? []).toList()
            ..sort((a, b) {
              final am = a.data() as Map<String, dynamic>;
              final bm = b.data() as Map<String, dynamic>;
              final aTs = am['createdAt'];
              final bTs = bm['createdAt'];
              int aMs = 0;
              int bMs = 0;
              if (aTs is Timestamp) aMs = aTs.millisecondsSinceEpoch;
              if (bTs is Timestamp) bMs = bTs.millisecondsSinceEpoch;
              return bMs.compareTo(aMs);
            });
          if (docs.isEmpty) {
            return const Center(child: Text('No notifications'));
          }

          // Auto mark unread as read
          final batch = FirebaseFirestore.instance.batch();
          for (final d in docs) {
            final data = d.data() as Map<String, dynamic>;
            final read = (data['read'] ?? false) as bool;
            if (!read) {
              batch.update(d.reference, {'read': true});
            }
          }
          if ((snapshot.data?.docs.length ?? 0) > 0) {
            batch.commit();
          }

          return ListView.separated(
            itemCount: docs.length,
            separatorBuilder: (_, __) => const Divider(height: 0),
            itemBuilder: (context, index) {
              final data = docs[index].data() as Map<String, dynamic>;
              final title = (data['title'] ?? 'Notification') as String;
              final message = (data['message'] ?? data['body'] ?? '') as String;
              final read = (data['read'] ?? data['isRead'] ?? false) as bool;
              final ts = data['createdAt'];
              String when = '';
              if (ts is Timestamp) {
                when = DateFormat('MM/dd/yy hh:mm a').format(ts.toDate());
              }

              return ListTile(
                leading: Icon(
                  read ? Icons.mark_email_read : Icons.mark_email_unread,
                  color: read ? Colors.grey : Theme.of(context).colorScheme.primary,
                ),
                title: Text(title),
                subtitle: Text(when.isEmpty ? message : '$message\n$when'),
                onTap: () async {
                  try {
                    await docs[index].reference.update({'read': true});
                  } catch (_) {}
                  final type = (data['type'] ?? '').toString();
                  if (type == 'chat') {
                    final roomId = (data['chatRoomId'] ?? data['roomId'] ?? '').toString();
                    if (roomId.isNotEmpty && context.mounted) {
                      Navigator.of(context).push(
                        MaterialPageRoute(
                          builder: (_) => ChatScreen(chatRoomId: roomId),
                        ),
                      );
                      return;
                    }
                  }
                  if (context.mounted) {
                    Navigator.of(context).push(
                      MaterialPageRoute(builder: (_) => const OrderHistoryScreen()),
                    );
                  }
                },
                trailing: read
                    ? null
                    : TextButton(
                        child: const Text('Mark read'),
                        onPressed: () async {
                          await docs[index].reference.update({'read': true});
                        },
                      ),
              );
            },
          );
        },
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () async {
          // Mark all as read
          final batch = FirebaseFirestore.instance.batch();
          final unread = await query.where('read', isEqualTo: false).get();
          for (var d in unread.docs) {
            batch.update(d.reference, {'read': true});
          }
          await batch.commit();
          if (context.mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(content: Text('All notifications marked as read')),
            );
          }
        },
        icon: const Icon(Icons.done_all),
        label: const Text('Mark all read'),
      ),
    );
  }
}
