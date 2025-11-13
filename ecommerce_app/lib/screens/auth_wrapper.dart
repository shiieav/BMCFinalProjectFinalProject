import 'home_screen.dart';
import 'login_screen.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

class AuthWrapper extends StatelessWidget {
  const AuthWrapper({super.key});

  Future<void> _bootstrap(User user) async {
    final fs = FirebaseFirestore.instance;

    // 1) Ensure users/{uid} exists
    final userRef = fs.collection('users').doc(user.uid);
    final userSnap = await userRef.get();
    if (!userSnap.exists) {
      await userRef.set({
        'email': user.email,
        'role': 'user',
        'createdAt': FieldValue.serverTimestamp(),
      });
    }

    // 2) If no admins exist, make current user admin (first-run convenience)
    final adminQuery = await fs
        .collection('users')
        .where('role', isEqualTo: 'admin')
        .limit(1)
        .get();
    if (adminQuery.docs.isEmpty) {
      await userRef.update({'role': 'admin'});
    }

    // 3) Seed multiple products automatically on first login (if empty)
    final prodQuery = await fs.collection('products').limit(1).get();
    if (prodQuery.docs.isEmpty) {
      final samples = [
        {
          'name': 'Estate Reserve Cabernet Sauvignon',
          'description': 'Blackcurrant, cedar, dark chocolate. Full-bodied red.',
          'price': 1499.0,
          'imageUrl': 'https://images.unsplash.com/photo-1514361892635-6b07e31e75a0?q=80&w=1200&auto=format&fit=crop',
        },
        {
          'name': 'Napa Valley Merlot',
          'description': 'Ripe plum, mocha and velvety tannins.',
          'price': 1299.0,
          'imageUrl': 'https://images.unsplash.com/photo-1541558869434-2840d308329a?q=80&w=1200&auto=format&fit=crop',
        },
        {
          'name': 'Sonoma Pinot Noir',
          'description': 'Cherry, raspberry and subtle spice notes.',
          'price': 1399.0,
          'imageUrl': 'https://images.unsplash.com/photo-1542442828-2872251f0d4b?q=80&w=1200&auto=format&fit=crop',
        },
        {
          'name': 'Sancerre Sauvignon Blanc',
          'description': 'Crisp citrus, flinty minerality, refreshing finish.',
          'price': 1199.0,
          'imageUrl': 'https://images.unsplash.com/photo-1497534446932-c925b458314e?q=80&w=1200&auto=format&fit=crop',
        },
        {
          'name': 'Chablis Premier Cru',
          'description': 'Green apple, lemon zest, chalky finish.',
          'price': 1899.0,
          'imageUrl': 'https://images.unsplash.com/photo-1532713930834-5b6b93f1c9a7?q=80&w=1200&auto=format&fit=crop',
        },
        {
          'name': 'Prosecco Extra Dry',
          'description': 'Lively bubbles with pear and white flowers.',
          'price': 899.0,
          'imageUrl': 'https://images.unsplash.com/photo-1603052875280-676a9ed2b513?q=80&w=1200&auto=format&fit=crop',
        },
        {
          'name': 'Champagne Brut',
          'description': 'Toasty brioche, citrus and fine mousse.',
          'price': 3499.0,
          'imageUrl': 'https://images.unsplash.com/photo-1519659528534-7fd733a832a0?q=80&w=1200&auto=format&fit=crop',
        },
        {
          'name': 'Single Malt Scotch 12YO',
          'description': 'Honey, vanilla, gentle oak and heather.',
          'price': 2599.0,
          'imageUrl': 'https://images.unsplash.com/photo-1516594798947-e65505dbb29d?q=80&w=1200&auto=format&fit=crop',
        },
        {
          'name': 'Small Batch Bourbon',
          'description': 'Caramel, spice, and charred oak richness.',
          'price': 1999.0,
          'imageUrl': 'https://images.unsplash.com/photo-1516744096552-aec945acef07?q=80&w=1200&auto=format&fit=crop',
        },
        {
          'name': 'Reposado Tequila',
          'description': 'Agave sweetness with vanilla and oak.',
          'price': 1490.0,
          'imageUrl': 'https://images.unsplash.com/photo-1610398752807-a2fd6774d3bb?q=80&w=1200&auto=format&fit=crop',
        },
        {
          'name': 'London Dry Gin',
          'description': 'Juniper-forward with citrus and botanicals.',
          'price': 1190.0,
          'imageUrl': 'https://images.unsplash.com/photo-1569758264760-d9dcb6d1b7fd?q=80&w=1200&auto=format&fit=crop',
        },
        {
          'name': 'Artisanal Dark Rum',
          'description': 'Molasses, tropical fruit and baking spices.',
          'price': 1390.0,
          'imageUrl': 'https://images.unsplash.com/photo-1548705085-101177834f47?q=80&w=1200&auto=format&fit=crop',
        },
      ];

      final batch = fs.batch();
      for (final p in samples) {
        final ref = fs.collection('products').doc();
        batch.set(ref, {
          ...p,
          'createdAt': FieldValue.serverTimestamp(),
        });
      }
      await batch.commit();
    }

    // 4) Diagnostics write
    await fs.collection('diagnostics').add({
      'uid': user.uid,
      'email': user.email,
      'at': FieldValue.serverTimestamp(),
      'note': 'auth_wrapper bootstrap reached',
    });
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<User?>(
      stream: FirebaseAuth.instance.authStateChanges(),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Scaffold(
            body: Center(child: CircularProgressIndicator()),
          );
        }

        if (snapshot.hasData) {
          final user = snapshot.data!;
          return FutureBuilder(
            future: _bootstrap(user),
            builder: (context, bootSnap) {
              if (bootSnap.connectionState == ConnectionState.waiting) {
                return const Scaffold(
                  body: Center(child: CircularProgressIndicator()),
                );
              }
              if (bootSnap.hasError) {
                return Scaffold(
                  body: Center(child: Text('Startup error: ${bootSnap.error}')),
                );
              }
              return const HomeScreen();
            },
          );
        }
        return const LoginScreen();
      },
    );
  }
}