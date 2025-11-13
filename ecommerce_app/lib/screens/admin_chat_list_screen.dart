import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:ecommerce_app/screens/chat_screen.dart';
import 'package:flutter/material.dart';

class AdminChatListScreen extends StatelessWidget {
  const AdminChatListScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Active Chats')),
      body: StreamBuilder<QuerySnapshot>(
        stream: FirebaseFirestore.instance
            .collection('chats')
            .orderBy('lastMessageAt', descending: true)
            .snapshots(),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snapshot.hasError) {
            return Center(
              child: Text('Error: ${snapshot.error}\n\n(If index error, create index for chats.lastMessageAt)'),
            );
          }
          if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
            return const Center(child: Text('No active chats.'));
          }

          final chatDocs = snapshot.data!.docs;
          return ListView.builder(
            itemCount: chatDocs.length,
            itemBuilder: (context, index) {
              final chatDoc = chatDocs[index];
              final data = chatDoc.data() as Map<String, dynamic>;
              final userId = chatDoc.id;
              final displayName = (data['userName'] as String?)?.trim();
              final userEmail = (data['userEmail'] as String?)?.trim();
              final titleLabel = (displayName != null && displayName.isNotEmpty)
                  ? displayName
                  : (userEmail != null && userEmail.isNotEmpty)
                      ? userEmail
                      : 'User ID: $userId';
              final lastMessage = (data['lastMessage'] as String?) ?? '...';
              final unreadCount = (data['unreadByAdminCount'] as int?) ?? 0;

              final trailingIcon = unreadCount > 0
                  ? Badge(label: Text('$unreadCount'), child: const Icon(Icons.arrow_forward_ios))
                  : const Icon(Icons.arrow_forward_ios);

              return ListTile(
                leading: const Icon(Icons.person),
                title: Text(titleLabel, style: const TextStyle(fontWeight: FontWeight.bold)),
                subtitle: Text(lastMessage, maxLines: 1, overflow: TextOverflow.ellipsis),
                trailing: trailingIcon,
                onTap: () {
                  Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) => ChatScreen(chatRoomId: userId, userName: titleLabel),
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
