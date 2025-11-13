import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

class OrderCard extends StatefulWidget {
  final String orderId;
  final Map<String, dynamic> orderData;

  const OrderCard({super.key, required this.orderId, required this.orderData});

  @override
  State<OrderCard> createState() => _OrderCardState();
}

class _OrderCardState extends State<OrderCard> {
  final _commentCtrl = TextEditingController();
  int _rating = 0;
  final _reviewCtrl = TextEditingController();
  bool _saving = false;
  String _status = 'Pending';

  @override
  void initState() {
    super.initState();
    final existingComment = widget.orderData['userComment']?.toString() ?? '';
    final existingRating = (widget.orderData['userRating'] as num?)?.toInt() ?? 0;
    final existingReview = widget.orderData['userReview']?.toString() ?? '';
    _commentCtrl.text = existingComment;
    _rating = existingRating;
    _reviewCtrl.text = existingReview;
    _status = widget.orderData['status']?.toString() ?? 'Pending';
  }

  @override
  void dispose() {
    _commentCtrl.dispose();
    _reviewCtrl.dispose();
    super.dispose();
  }

  Future<void> _saveComment() async {
    setState(() => _saving = true);
    try {
      await FirebaseFirestore.instance.collection('orders').doc(widget.orderId).set({
        'userComment': _commentCtrl.text.trim(),
        'updatedAt': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Comment saved'), backgroundColor: Colors.green));
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Failed to save comment: $e'), backgroundColor: Colors.red));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _saveRating() async {
    if (_rating <= 0) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Select a rating'), backgroundColor: Colors.red));
      return;
    }
    setState(() => _saving = true);
    try {
      await FirebaseFirestore.instance.collection('orders').doc(widget.orderId).set({
        'userRating': _rating,
        'userReview': _reviewCtrl.text.trim(),
        'updatedAt': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));
      if (!mounted) return;
      setState(() {});
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Thank you for your rating'), backgroundColor: Colors.green));
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Failed to save rating: $e'), backgroundColor: Colors.red));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final data = widget.orderData;
    final Timestamp? timestamp = data['createdAt'];
    final String formattedDate = timestamp != null ? DateFormat('MM/dd/yyyy - hh:mm a').format(timestamp.toDate()) : 'Date not available';
    final double total = (data['totalPrice'] as num).toDouble();
    final canFeedback = ['delivered', 'cancelled'].contains(_status.toLowerCase());
    final adminReply = (data['adminReply'] ?? '').toString();

    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      elevation: 3,
      child: Padding(
        padding: const EdgeInsets.all(12.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            ListTile(
              title: Text('Total: ₱${total.toStringAsFixed(2)}', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 18)),
              subtitle: Text('Items: ${data['itemCount']}\nStatus: $_status'),
              trailing: Text(formattedDate, style: const TextStyle(fontSize: 12, color: Colors.grey)),
              isThreeLine: true,
            ),
            if (adminReply.isNotEmpty) ...[
              const SizedBox(height: 8),
              ListTile(
                leading: const Icon(Icons.admin_panel_settings_outlined),
                title: const Text('Admin Reply'),
                subtitle: Text(adminReply),
              ),
            ],
            if (canFeedback) ...[
              const SizedBox(height: 8),
              const Text('Rate your purchase'),
              const SizedBox(height: 6),
              Row(
                children: List.generate(5, (i) {
                  final idx = i + 1;
                  final filled = idx <= _rating;
                  return IconButton(
                    icon: Icon(filled ? Icons.star : Icons.star_border, color: Colors.amber[700]),
                    onPressed: () => setState(() => _rating = idx),
                  );
                }),
              ),
              TextField(
                controller: _reviewCtrl,
                maxLines: 2,
                decoration: const InputDecoration(labelText: 'Write a short review (optional)', border: OutlineInputBorder()),
              ),
              const SizedBox(height: 8),
              Align(
                alignment: Alignment.centerRight,
                child: ElevatedButton(
                  onPressed: _saving ? null : _saveRating,
                  child: _saving ? const SizedBox(height: 16, width: 16, child: CircularProgressIndicator(strokeWidth: 2)) : const Text('Submit Review'),
                ),
              ),
              if (_rating > 0 || _reviewCtrl.text.trim().isNotEmpty) ...[
                const SizedBox(height: 12),
                ListTile(
                  leading: const Icon(Icons.person_outline),
                  title: const Text('Your Review'),
                  subtitle: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(children: List.generate(5, (i) => Icon(i < _rating ? Icons.star : Icons.star_border, size: 16, color: Colors.amber[700]))),
                      if (_reviewCtrl.text.trim().isNotEmpty) Text(_reviewCtrl.text.trim()),
                    ],
                  ),
                ),
              ],
            ],
            if (_status.toLowerCase() == 'pending' || _status.toLowerCase() == 'processing') ...[
              const SizedBox(height: 8),
              Align(
                alignment: Alignment.centerRight,
                child: OutlinedButton(
                  onPressed: _saving
                      ? null
                      : () async {
                          final confirm = await showDialog<bool>(
                            context: context,
                            builder: (ctx) => AlertDialog(
                              title: const Text('Cancel Order'),
                              content: const Text('Do you want to request cancellation for this order?'),
                              actions: [
                                TextButton(onPressed: () => Navigator.of(ctx).pop(false), child: const Text('No')),
                                TextButton(onPressed: () => Navigator.of(ctx).pop(true), child: const Text('Yes')),
                              ],
                            ),
                          );
                          if (confirm == true) {
                            setState(() => _saving = true);
                            try {
                              await FirebaseFirestore.instance.collection('orders').doc(widget.orderId).set({
                                'status': 'Cancellation Requested',
                                'updatedAt': FieldValue.serverTimestamp(),
                              }, SetOptions(merge: true));
                              try {
                                final userId = (widget.orderData['userId'] ?? '').toString();
                                if (userId.isNotEmpty) {
                                  await FirebaseFirestore.instance.collection('notifications').add({
                                    'userId': userId,
                                    'title': 'Cancellation Requested',
                                    'message': 'Your cancellation request for order ${widget.orderId} was submitted.',
                                    'type': 'order',
                                    'orderId': widget.orderId,
                                    'read': false,
                                    'createdAt': FieldValue.serverTimestamp(),
                                  });
                                }
                              } catch (_) {}
                              if (!mounted) return;
                              setState(() => _status = 'Cancellation Requested');
                              ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Cancellation requested'), backgroundColor: Colors.orange));
                            } catch (e) {
                              if (!mounted) return;
                              ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Failed to request cancellation: $e'), backgroundColor: Colors.red));
                            } finally {
                              if (mounted) setState(() => _saving = false);
                            }
                          }
                        },
                  child: const Text('Request Cancellation'),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
