import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:ecommerce_app/widgets/chat_bubble.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

class ChatScreen extends StatefulWidget {
  final String chatRoomId;
  final String? userName;
  final String? initialText;

  const ChatScreen({super.key, required this.chatRoomId, this.userName, this.initialText});

  @override
  State<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends State<ChatScreen> {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final FirebaseAuth _auth = FirebaseAuth.instance;

  final TextEditingController _messageController = TextEditingController();
  final ScrollController _scrollController = ScrollController();
  bool _deleting = false;

  @override
  void initState() {
    super.initState();
    _markMessagesAsRead();
    if (widget.initialText != null && widget.initialText!.trim().isNotEmpty) {
      _sendSystemContext(widget.initialText!.trim());
    }
  }

  Future<void> _markMessagesAsRead() async {
    final user = _auth.currentUser;
    if (user == null) return;
    // If current user is the chat owner (normal user)
    if (user.uid == widget.chatRoomId) {
      await _firestore.collection('chats').doc(widget.chatRoomId).set({
        'unreadByUserCount': 0,
      }, SetOptions(merge: true));
    } else {
      // Admin resetting admin's unread count for this chat
      await _firestore.collection('chats').doc(widget.chatRoomId).set({
        'unreadByAdminCount': 0,
      }, SetOptions(merge: true));
    }
  }

  Future<void> _sendMessage() async {
    final text = _messageController.text.trim();
    if (text.isEmpty) return;
    final user = _auth.currentUser;
    if (user == null) return;

    _messageController.clear();
    final ts = FieldValue.serverTimestamp();

    try {
      String senderName = '';
      String ownerName = '';
      try {
        final u = await _firestore.collection('users').doc(user.uid).get();
        senderName = (u.data()?['name']?.toString() ?? '').trim();
      } catch (_) {}
      if (user.uid == widget.chatRoomId) {
        try {
          final owner = await _firestore.collection('users').doc(widget.chatRoomId).get();
          ownerName = (owner.data()?['name']?.toString() ?? '').trim();
        } catch (_) {}
      }
      await _firestore
          .collection('chats')
          .doc(widget.chatRoomId)
          .collection('messages')
          .add({
        'text': text,
        'createdAt': ts,
        'senderId': user.uid,
        'senderEmail': user.email,
        'senderName': senderName,
      });

      final Map<String, dynamic> parent = {
        'lastMessage': text,
        'lastMessageAt': ts,
        if (user.uid == widget.chatRoomId) 'userEmail': user.email,
        if (user.uid == widget.chatRoomId && ownerName.isNotEmpty) 'userName': ownerName,
      };

      if (user.uid == widget.chatRoomId) {
        parent['unreadByAdminCount'] = FieldValue.increment(1);
      } else {
        parent['unreadByUserCount'] = FieldValue.increment(1);
      }

      await _firestore
          .collection('chats')
          .doc(widget.chatRoomId)
          .set(parent, SetOptions(merge: true));

      if (user.uid != widget.chatRoomId) {
        try {
          await _firestore.collection('notifications').add({
            'userId': widget.chatRoomId,
            'title': 'New message from Admin',
            'message': text,
            'type': 'chat',
            'chatRoomId': widget.chatRoomId,
            'read': false,
            'createdAt': FieldValue.serverTimestamp(),
          });
        } catch (_) {}
      } else {
        try {
          await _firestore.collection('notifications').add({
            'userId': user.uid,
            'title': 'Message sent to Admin',
            'message': text,
            'type': 'chat',
            'chatRoomId': widget.chatRoomId,
            'read': false,
            'createdAt': FieldValue.serverTimestamp(),
          });
        } catch (_) {}
        try {
          final admins = await _firestore.collection('users').where('role', isEqualTo: 'admin').get();
          String senderLabel = senderName.isNotEmpty ? senderName : (user.email ?? user.uid);
          for (final a in admins.docs) {
            final adminId = a.id;
            await _firestore.collection('notifications').add({
              'userId': adminId,
              'title': 'New message from $senderLabel',
              'message': text,
              'type': 'chat',
              'chatRoomId': widget.chatRoomId,
              'read': false,
              'createdAt': FieldValue.serverTimestamp(),
            });
          }
        } catch (_) {}
      }

      if (mounted) {
        await Future.delayed(const Duration(milliseconds: 50));
        if (_scrollController.hasClients) {
          _scrollController.animateTo(
            _scrollController.position.maxScrollExtent + 80,
            duration: const Duration(milliseconds: 250),
            curve: Curves.easeOut,
          );
        }
      }
    } catch (e) {
      debugPrint('Error sending message: $e');
    }
  }

  Future<void> _sendSystemContext(String text) async {
    final user = _auth.currentUser;
    if (user == null) return;
    final ts = FieldValue.serverTimestamp();
    try {
      await _firestore
          .collection('chats')
          .doc(widget.chatRoomId)
          .collection('messages')
          .add({
        'text': text,
        'createdAt': ts,
        'senderId': user.uid,
        'senderEmail': user.email,
        'isContext': true,
      });
      String ownerName = '';
      try {
        final owner = await _firestore.collection('users').doc(widget.chatRoomId).get();
        ownerName = (owner.data()?['name']?.toString() ?? '').trim();
      } catch (_) {}
      await _firestore.collection('chats').doc(widget.chatRoomId).set({
        'lastMessage': text,
        'lastMessageAt': ts,
        if (ownerName.isNotEmpty) 'userName': ownerName,
        'userEmail': user.uid == widget.chatRoomId ? user.email : null,
        'unreadByAdminCount': FieldValue.increment(1),
      }, SetOptions(merge: true));
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    final currentUser = _auth.currentUser;
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.userName ?? 'Contact Admin'),
        actions: [
          IconButton(
            tooltip: 'Delete Chat',
            icon: const Icon(Icons.delete_outline),
            onPressed: _deleting
                ? null
                : () async {
                    final confirm = await showDialog<bool>(
                      context: context,
                      builder: (ctx) => AlertDialog(
                        title: const Text('Delete Chat'),
                        content: const Text('This will permanently delete all messages in this chat. Continue?'),
                        actions: [
                          TextButton(onPressed: () => Navigator.of(ctx).pop(false), child: const Text('Cancel')),
                          TextButton(onPressed: () => Navigator.of(ctx).pop(true), child: const Text('Delete')),
                        ],
                      ),
                    );
                    if (confirm == true) {
                      await _deleteChat();
                    }
                  },
          ),
        ],
      ),
      body: Column(
        children: [
          Expanded(
            child: StreamBuilder<QuerySnapshot>(
              stream: _firestore
                  .collection('chats')
                  .doc(widget.chatRoomId)
                  .collection('messages')
                  .orderBy('createdAt', descending: false)
                  .snapshots(),
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return const Center(child: CircularProgressIndicator());
                }
                if (snapshot.hasError) {
                  return Center(child: Text('Error: ${snapshot.error}'));
                }
                final msgs = snapshot.data?.docs ?? [];
                WidgetsBinding.instance.addPostFrameCallback((_) {
                  if (_scrollController.hasClients) {
                    _scrollController.jumpTo(_scrollController.position.maxScrollExtent);
                  }
                });
                return ListView.builder(
                  controller: _scrollController,
                  itemCount: msgs.length,
                  itemBuilder: (context, i) {
                    final data = msgs[i].data() as Map<String, dynamic>;
                    return ChatBubble(
                      message: (data['text'] ?? '') as String,
                      isCurrentUser: data['senderId'] == currentUser?.uid,
                    );
                  },
                );
              },
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(8.0),
            child: Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _messageController,
                    decoration: const InputDecoration(
                      hintText: 'Type your message...',
                      border: OutlineInputBorder(),
                    ),
                    onSubmitted: (_) => _sendMessage(),
                  ),
                ),
                const SizedBox(width: 8),
                IconButton(
                  icon: const Icon(Icons.send),
                  onPressed: _sendMessage,
                )
              ],
            ),
          )
        ],
      ),
    );
  }

  Future<void> _deleteChat() async {
    if (_deleting) return;
    setState(() => _deleting = true);
    try {
      final messagesRef = _firestore.collection('chats').doc(widget.chatRoomId).collection('messages');
      while (true) {
        final snap = await messagesRef.limit(200).get();
        if (snap.docs.isEmpty) break;
        final batch = _firestore.batch();
        for (final d in snap.docs) {
          batch.delete(d.reference);
        }
        await batch.commit();
      }
      await _firestore.collection('chats').doc(widget.chatRoomId).delete();
      if (!mounted) return;
      Navigator.of(context).pop();
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Chat deleted')));
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Failed to delete chat: $e')));
    } finally {
      if (mounted) setState(() => _deleting = false);
    }
  }
}
