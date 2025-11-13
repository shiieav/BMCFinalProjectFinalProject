import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'admin_panel_screen.dart';
import '../widgets/product_card.dart';
import 'product_detail_screen.dart';
import '../providers/cart_provider.dart';
import 'cart_screen.dart';
import 'package:provider/provider.dart';
import 'order_history_screen.dart';
import 'profile_screen.dart';
import '../widgets/notification_icon.dart';
import 'chat_screen.dart';
import 'notifications_screen.dart';
import 'auth_wrapper.dart';
import 'package:firebase_auth/firebase_auth.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  String _userRole = 'user';
  final User? _currentUser = FirebaseAuth.instance.currentUser;
  bool _searchMode = false;
  String _searchQuery = '';
  double? _minPrice;
  double? _maxPrice;

  @override
  void initState() {
    super.initState();
    _fetchUserRole();
  }

  Future<void> _fetchUserRole() async {
    if (_currentUser == null) return;
    try {
      final doc = await FirebaseFirestore.instance.collection('users').doc(_currentUser!.uid).get();
      if (doc.exists && doc.data() != null) {
        setState(() {
          _userRole = doc.data()!['role'];
        });
      }
    } catch (e) {}
  }

  void _openFilters() async {
    final minCtrl = TextEditingController(text: _minPrice?.toString() ?? '');
    final maxCtrl = TextEditingController(text: _maxPrice?.toString() ?? '');
    await showModalBottomSheet(
      context: context,
      builder: (ctx) {
        return Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                const Text('Filters', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                IconButton(onPressed: () => Navigator.pop(ctx), icon: const Icon(Icons.close))
              ]),
              const SizedBox(height: 8),
              TextField(
                controller: minCtrl,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(labelText: 'Min Price', border: OutlineInputBorder(), prefixIcon: Icon(Icons.arrow_downward)),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: maxCtrl,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(labelText: 'Max Price', border: OutlineInputBorder(), prefixIcon: Icon(Icons.arrow_upward)),
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: () {
                        setState(() {
                          _minPrice = null;
                          _maxPrice = null;
                        });
                        Navigator.pop(ctx);
                      },
                      child: const Text('Clear'),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: ElevatedButton(
                      onPressed: () {
                        setState(() {
                          _minPrice = double.tryParse(minCtrl.text.trim());
                          _maxPrice = double.tryParse(maxCtrl.text.trim());
                        });
                        Navigator.pop(ctx);
                      },
                      child: const Text('Apply'),
                    ),
                  ),
                ],
              )
            ],
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: _searchMode
            ? TextField(
                autofocus: true,
                decoration: const InputDecoration(hintText: 'Search products...', border: InputBorder.none),
                onChanged: (v) => setState(() => _searchQuery = v.trim().toLowerCase()),
              )
            : Row(
                children: [
                  Image.asset('assets/images/splash_logo.png', height: 28),
                  const SizedBox(width: 8),
                  const Expanded(child: Text('Tsukimi Cellar')),
                ],
              ),
        actions: [
          IconButton(
            icon: const Icon(Icons.search),
            onPressed: () => setState(() => _searchMode = !_searchMode),
          ),
        ],
      ),
      drawer: Drawer(
        child: SafeArea(
          child: ListView(
            padding: EdgeInsets.zero,
            children: [
              ListTile(
                leading: const Icon(Icons.person_outline),
                title: const Text('Profile'),
                onTap: () {
                  Navigator.pop(context);
                  Navigator.of(context).push(MaterialPageRoute(builder: (context) => const ProfileScreen()));
                },
              ),
              ListTile(
                leading: const Icon(Icons.receipt_long),
                title: const Text('My Orders'),
                onTap: () {
                  Navigator.pop(context);
                  Navigator.of(context).push(MaterialPageRoute(builder: (context) => const OrderHistoryScreen()));
                },
              ),
              Consumer<CartProvider>(
                builder: (context, cart, child) {
                  return ListTile(
                    leading: const Icon(Icons.shopping_cart),
                    title: const Text('Cart'),
                    trailing: Badge(
                      isLabelVisible: cart.itemCount > 0,
                      label: Text(cart.itemCount.toString()),
                      child: const SizedBox(width: 0, height: 0),
                    ),
                    onTap: () {
                      Navigator.pop(context);
                      Navigator.of(context).push(MaterialPageRoute(builder: (context) => const CartScreen()));
                    },
                  );
                },
              ),
              if (_currentUser != null)
                StreamBuilder<QuerySnapshot>(
                  stream: FirebaseFirestore.instance
                      .collection('notifications')
                      .where('userId', isEqualTo: _currentUser!.uid)
                      .where('read', isEqualTo: false)
                      .snapshots(),
                  builder: (context, snapshot) {
                    final unread = snapshot.data?.docs.length ?? 0;
                    return ListTile(
                      leading: const Icon(Icons.notifications),
                      title: const Text('Notifications'),
                      trailing: Badge(
                        isLabelVisible: unread > 0,
                        label: Text('$unread'),
                        child: const SizedBox(width: 0, height: 0),
                      ),
                      onTap: () {
                        Navigator.pop(context);
                        Navigator.of(context).push(MaterialPageRoute(builder: (_) => const NotificationsScreen()));
                      },
                    );
                  },
                ),
              ListTile(
                leading: const Icon(Icons.logout),
                title: const Text('Log Out'),
                onTap: () async {
                  Navigator.pop(context);
                  try {
                    await FirebaseAuth.instance.signOut();
                    if (!mounted) return;
                    Navigator.of(context).pushAndRemoveUntil(
                      MaterialPageRoute(builder: (_) => const AuthWrapper()),
                      (route) => false,
                    );
                  } catch (_) {}
                },
              ),
              if (_userRole == 'admin')
                ListTile(
                  leading: const Icon(Icons.admin_panel_settings),
                  title: const Text('Admin Panel'),
                  onTap: () {
                    Navigator.pop(context);
                    Navigator.of(context).push(MaterialPageRoute(builder: (context) => const AdminPanelScreen()));
                  },
                ),
            ],
          ),
        ),
      ),
      body: Column(
        children: [
          StreamBuilder<QuerySnapshot>(
            stream: FirebaseFirestore.instance.collection('announcements').orderBy('createdAt', descending: true).limit(1).snapshots(),
            builder: (context, snap) {
              if (!snap.hasData || snap.data!.docs.isEmpty) return const SizedBox.shrink();
              final ann = snap.data!.docs.first.data() as Map<String, dynamic>;
              final title = ann['title']?.toString() ?? 'New product available';
              final productId = ann['productId']?.toString();
              return Material(
                color: Colors.amber[100],
                child: ListTile(
                  leading: const Icon(Icons.new_releases, color: Colors.deepOrange),
                  title: Text(title),
                  trailing: TextButton(
                    child: const Text('View'),
                    onPressed: productId == null
                        ? null
                        : () async {
                            final doc = await FirebaseFirestore.instance.collection('products').doc(productId).get();
                            if (!doc.exists) return;
                            final data = doc.data() as Map<String, dynamic>;
                            if (!mounted) return;
                            Navigator.of(context).push(MaterialPageRoute(builder: (_) => ProductDetailScreen(productData: data, productId: productId)));
                          },
                  ),
                ),
              );
            },
          ),
          Expanded(
            child: StreamBuilder<QuerySnapshot>(
              stream: FirebaseFirestore.instance.collection('products').orderBy('createdAt', descending: true).snapshots(),
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return const Center(child: CircularProgressIndicator());
                }
                if (snapshot.hasError) {
                  return Center(child: Text('Error: ${snapshot.error}'));
                }
                if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
                  return const Center(child: Text('No products found.'));
                }
                final products = snapshot.data!.docs.where((doc) {
                  final data = doc.data() as Map<String, dynamic>;
                  if ((data['isDeleted'] ?? false) == true) return false;
                  final name = (data['name']?.toString() ?? '').toLowerCase();
                  final desc = (data['description']?.toString() ?? '').toLowerCase();
                  final price = (data['price'] as num?)?.toDouble() ?? 0.0;
                  if (_searchQuery.isNotEmpty && !(name.contains(_searchQuery) || desc.contains(_searchQuery))) return false;
                  if (_minPrice != null && price < _minPrice!) return false;
                  if (_maxPrice != null && price > _maxPrice!) return false;
                  return true;
                }).toList();
                return GridView.builder(
                  padding: const EdgeInsets.all(10.0),
                  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 2,
                    crossAxisSpacing: 10,
                    mainAxisSpacing: 10,
                    childAspectRatio: 3 / 4,
                  ),
                  itemCount: products.length,
                  itemBuilder: (context, index) {
                    final productDoc = products[index];
                    final productData = productDoc.data() as Map<String, dynamic>;
                    return GestureDetector(
                      onLongPress: _userRole == 'admin'
                          ? () async {
                              final confirm = await showDialog<bool>(
                                context: context,
                                builder: (dialogContext) => AlertDialog(
                                  title: const Text('Delete Product'),
                                  content: Text('Are you sure you want to delete "${productData['name']}"?'),
                                  actions: [
                                    TextButton(onPressed: () => Navigator.of(dialogContext).pop(false), child: const Text('Cancel')),
                                    TextButton(onPressed: () => Navigator.of(dialogContext).pop(true), child: const Text('Delete')),
                                  ],
                                ),
                              );
                              if (confirm == true) {
                                try {
                                  await FirebaseFirestore.instance.collection('products').doc(productDoc.id).set({'isDeleted': true}, SetOptions(merge: true));
                                  if (!mounted) return;
                                  ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Product removed.')));
                                } catch (e) {
                                  if (!mounted) return;
                                  ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Failed to remove: $e')));
                                }
                              }
                            }
                          : null,
                      child: ProductCard(
                        productName: productData['name'],
                        price: productData['price'],
                        imageUrl: productData['imageUrl'],
                        onTap: () {
                          Navigator.of(context).push(MaterialPageRoute(builder: (context) => ProductDetailScreen(productData: productData, productId: productDoc.id)));
                        },
                      ),
                    );
                  },
                );
              },
            ),
          ),
        ],
      ),
      floatingActionButton: _userRole == 'user' && _currentUser != null
          ? StreamBuilder<DocumentSnapshot>(
              stream: FirebaseFirestore.instance.collection('chats').doc(_currentUser!.uid).snapshots(),
              builder: (context, snapshot) {
                int unreadCount = 0;
                if (snapshot.hasData && snapshot.data!.exists) {
                  final data = snapshot.data!.data();
                  if (data != null) {
                    unreadCount = (data as Map<String, dynamic>)['unreadByUserCount'] ?? 0;
                  }
                }
                return Badge(
                  label: Text('$unreadCount'),
                  isLabelVisible: unreadCount > 0,
                  child: FloatingActionButton.extended(
                    icon: const Icon(Icons.support_agent),
                    label: const Text('Contact Admin'),
                    onPressed: () {
                      Navigator.of(context).push(MaterialPageRoute(builder: (_) => ChatScreen(chatRoomId: _currentUser!.uid)));
                    },
                  ),
                );
              },
            )
          : null,
    );
  }
}
