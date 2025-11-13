import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

class AdminOrderScreen extends StatefulWidget {
  const AdminOrderScreen({super.key});

  @override
  State<AdminOrderScreen> createState() => _AdminOrderScreenState();
}

class _AdminOrderScreenState extends State<AdminOrderScreen> {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  Future<void> _updateOrderStatus(String orderId, String newStatus, String userId) async {
    try {
      final orderRef = _firestore.collection('orders').doc(orderId);
      final snap = await orderRef.get();
      final data = snap.data();
      final _userId = userId.isNotEmpty
          ? userId
          : (data != null ? data['userId'] as String? ?? '' : '');

      await orderRef.update({'status': newStatus});

      if (_userId.isNotEmpty) {
        await _firestore.collection('notifications').add({
          'userId': _userId,
          'title': 'Order Update',
          'message': 'Your order $orderId status changed to $newStatus',
          'type': 'order',
          'orderId': orderId,
          'read': false,
          'createdAt': FieldValue.serverTimestamp(),
        });
      }

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Order status updated!')),
      );
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Failed to update status: $e')),
      );
    }
  }

  void _showStatusDialog(String orderId, String currentStatus, String userId) {
    showDialog(
      context: context,
      builder: (dialogContext) {
        const statuses = [
          'Pending',
          'Processing',
          'Shipped',
          'Delivered',
          'Cancelled',
          'Cancellation Requested',
        ];
        return AlertDialog(
          title: const Text('Update Order Status'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (currentStatus == 'Cancellation Requested') ...[
                  ListTile(
                    leading: const Icon(Icons.check_circle, color: Colors.green),
                    title: const Text('Approve Cancellation'),
                    onTap: () {
                      _updateOrderStatus(orderId, 'Cancelled', userId);
                      Navigator.of(dialogContext).pop();
                    },
                  ),
                  ListTile(
                    leading: const Icon(Icons.cancel, color: Colors.red),
                    title: const Text('Deny Cancellation (set to Processing)'),
                    onTap: () {
                      _updateOrderStatus(orderId, 'Processing', userId);
                      Navigator.of(dialogContext).pop();
                    },
                  ),
                  const Divider(),
                ],
                ...statuses.map((status) {
                  return ListTile(
                    title: Text(status),
                    trailing: currentStatus == status ? const Icon(Icons.check) : null,
                    onTap: () {
                      _updateOrderStatus(orderId, status, userId);
                      Navigator.of(dialogContext).pop();
                    },
                  );
                }).toList(),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(),
              child: const Text('Close'),
            )
          ],
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Manage Orders'),
      ),
      body: StreamBuilder<QuerySnapshot>(
        stream: _firestore
            .collection('orders')
            .orderBy('createdAt', descending: true)
            .snapshots(),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snapshot.hasError) {
            return Center(child: Text('Error: ${snapshot.error}'));
          }
          if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
            return const Center(child: Text('No orders found.'));
          }

          final orders = snapshot.data!.docs;

          return ListView.builder(
            itemCount: orders.length,
            itemBuilder: (context, index) {
              final order = orders[index];
              final data = order.data() as Map<String, dynamic>;
              final Timestamp ts = data['createdAt'];
              final String formattedDate =
                  DateFormat('MM/dd/yyyy hh:mm a').format(ts.toDate());
              final String status = data['status'];
              final double total = (data['totalPrice'] as num).toDouble();
              final String userId = (data['userId'] ?? '') as String;

              return Card(
                margin: const EdgeInsets.all(8.0),
                child: ListTile(
                  title: Text(
                    'Order ID: ${order.id}',
                    style: const TextStyle(
                        fontWeight: FontWeight.bold, fontSize: 12),
                  ),
                  subtitle: Text(
                      'User: ${data['userId']}\nTotal: ₱${total.toStringAsFixed(2)} | Date: $formattedDate'),
                  isThreeLine: true,
                  trailing: Chip(
                    label: Text(
                      status,
                      style: const TextStyle(
                          color: Colors.white,
                          fontSize: 10,
                          fontWeight: FontWeight.bold),
                    ),
                    backgroundColor: status == 'Pending'
                        ? Colors.orange
                        : status == 'Processing'
                            ? Colors.blue
                            : status == 'Shipped'
                                ? Colors.deepPurple
                                : status == 'Delivered'
                                    ? Colors.green
                                    : Colors.red,
                  ),
                  onTap: () => _showStatusDialog(order.id, status, userId),
                ),
              );
            },
          );
        },
      ),
    );
  }
}
