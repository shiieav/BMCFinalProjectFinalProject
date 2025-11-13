import 'package:flutter/material.dart';
import 'package:firebase_core/firebase_core.dart';
import 'firebase_options.dart';
import 'package:flutter_native_splash/flutter_native_splash.dart';
import 'screens/auth_wrapper.dart';
import 'providers/cart_provider.dart';
import 'package:provider/provider.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:firebase_auth/firebase_auth.dart';

void main() async {

  WidgetsBinding widgetsBinding = WidgetsFlutterBinding.ensureInitialized();
  FlutterNativeSplash.preserve(widgetsBinding: widgetsBinding);

  await Firebase.initializeApp(
    options: DefaultFirebaseOptions.currentPlatform,
  );

  // Ensure web/desktop persistence uses LOCAL (no-op on mobile but safe)
  try {
    await FirebaseAuth.instance.setPersistence(Persistence.LOCAL);
  } catch (_) {}

  // Pre-create provider and start auth listener BEFORE runApp to avoid deadlocks
  final cartProvider = CartProvider();
  cartProvider.initializeAuthListener();

  runApp(
    ChangeNotifierProvider.value(
      value: cartProvider,
      child: const MyApp(),
    ),
  );

  FlutterNativeSplash.remove();
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    // Violet-focused light palette
    const primary = Color(0xFF7C4DFF); // Vibrant violet
    const secondary = Color(0xFFB39DDB); // Soft lavender
    const background = Colors.white; // Clean white surfaces
    const surface = Colors.white;
    final shadow = const Color(0xFF7C4DFF).withOpacity(0.18); // Violet-tinted shadow

    final colorScheme = ColorScheme.fromSeed(
      seedColor: primary,
      brightness: Brightness.light,
      primary: primary,
      secondary: secondary,
      background: background,
      surface: surface,
    );

    final textTheme = GoogleFonts.latoTextTheme(Theme.of(context).textTheme).apply(
      bodyColor: Colors.black87,
      displayColor: Colors.black87,
    );

    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'Premium Wine & Spirits',
      theme: ThemeData(
        useMaterial3: true,
        colorScheme: colorScheme,
        scaffoldBackgroundColor: background,
        shadowColor: shadow,
        iconTheme: const IconThemeData(color: primary),
        appBarTheme: const AppBarTheme(
          backgroundColor: Colors.white,
          foregroundColor: primary,
          elevation: 0,
          centerTitle: false,
        ),
        cardTheme: CardThemeData(
          color: surface,
          elevation: 3,
          shadowColor: shadow,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        ),
        inputDecorationTheme: const InputDecorationTheme(
          border: OutlineInputBorder(),
          focusedBorder: OutlineInputBorder(
            borderSide: BorderSide(color: primary, width: 2),
          ),
        ),
        elevatedButtonTheme: ElevatedButtonThemeData(
          style: ElevatedButton.styleFrom(
            backgroundColor: primary,
            foregroundColor: Colors.white,
            elevation: 2,
            shadowColor: shadow,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
          ),
        ),
        textButtonTheme: TextButtonThemeData(
          style: TextButton.styleFrom(foregroundColor: primary),
        ),
        outlinedButtonTheme: OutlinedButtonThemeData(
          style: OutlinedButton.styleFrom(
            foregroundColor: primary,
            side: const BorderSide(color: primary, width: 1.5),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
          ),
        ),
        floatingActionButtonTheme: const FloatingActionButtonThemeData(
          backgroundColor: primary,
          foregroundColor: Colors.white,
        ),
        chipTheme: ChipThemeData(
          backgroundColor: secondary.withOpacity(0.2),
          selectedColor: primary.withOpacity(0.15),
          labelStyle: const TextStyle(color: Colors.black87),
          secondaryLabelStyle: const TextStyle(color: primary),
          disabledColor: Colors.grey.shade200,
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
        ),
        progressIndicatorTheme: const ProgressIndicatorThemeData(color: primary),
        textTheme: textTheme,
      ),
      home: const AuthWrapper(),
    );
  }
}