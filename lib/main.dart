import 'package:android_alarm_manager_plus/android_alarm_manager_plus.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
// Screens
import 'package:satyam_nursery_and_traders/screens/login/login_screen.dart';
import 'package:satyam_nursery_and_traders/screens/home/HomeScreen.dart';

// Services & Providers
import 'package:satyam_nursery_and_traders/services/database_service.dart';
import 'package:satyam_nursery_and_traders/providers/app_mode_provider.dart';
import 'package:satyam_nursery_and_traders/providers/sos_provider.dart';
import 'package:satyam_nursery_and_traders/providers/invoice_settings_provider.dart'; // <--- ADDED IMPORT

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp();
  FirebaseFirestore.instance.settings = const Settings(
    persistenceEnabled: true,
    cacheSizeBytes: Settings.CACHE_SIZE_UNLIMITED, // Lets it use as much local space as it needs
  );
  await AndroidAlarmManager.initialize();
  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  // Global Theme Controller
  static final ValueNotifier<ThemeMode> themeNotifier = ValueNotifier(ThemeMode.light);

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        // 1. User Stream (Listens for Login/Logout)
        StreamProvider<User?>.value(
          value: FirebaseAuth.instance.authStateChanges(),
          initialData: null,
        ),

        // 2. App Mode Provider (Wholesale vs Retail State)
        ChangeNotifierProvider(create: (_) => AppModeProvider()),

        // 3. SOS Provider (Decoy Mode State)
        ChangeNotifierProvider(create: (_) => SosProvider()),

        // 4. Invoice Settings Provider (PDF preferences, terms, phone, etc.) <--- ADDED PROVIDER
        ChangeNotifierProvider(create: (_) => InvoiceSettingsProvider()),

        // 5. Database Service (GLOBAL ACCESS)
        // ProxyProvider3 listens to THREE things:
        //  - User (to get the Shop ID)
        //  - AppModeProvider (to get the correct collection)
        //  - SosProvider (to switch to the fake offline database)
        ProxyProvider3<User?, AppModeProvider, SosProvider, DatabaseService>(
          update: (_, user, appMode, sos, __) => DatabaseService(
            shopId: user?.uid ?? 'temp_shop_id',
            collectionPath: appMode.collectionName,
            isSosMode: sos.isSosMode,
          ),
        ),
      ],

      // Theme & Material App
      child: ValueListenableBuilder<ThemeMode>(
        valueListenable: themeNotifier,
        builder: (context, currentMode, child) {
          return MaterialApp(
            debugShowCheckedModeBanner: false,
            title: 'Satyam Nursery',
            themeMode: currentMode,

            // --- LIGHT THEME ---
            theme: ThemeData(
              brightness: Brightness.light,
              primaryColor: Colors.blue[900],
              scaffoldBackgroundColor: Colors.grey[50],
              cardColor: Colors.white,
              appBarTheme: AppBarTheme(
                backgroundColor: Colors.blue[900],
                iconTheme: const IconThemeData(color: Colors.white),
              ),
              bottomNavigationBarTheme: const BottomNavigationBarThemeData(
                backgroundColor: Colors.white,
                selectedItemColor: Color(0xFF0D47A1),
                unselectedItemColor: Colors.grey,
              ),
            ),

            // --- DARK THEME ---
            darkTheme: ThemeData(
              brightness: Brightness.dark,
              primaryColor: Colors.blue[900],
              scaffoldBackgroundColor: const Color(0xFF121212),
              cardColor: const Color(0xFF1E1E1E),
              appBarTheme: const AppBarTheme(
                backgroundColor: Color(0xFF1F1F1F),
                iconTheme: IconThemeData(color: Colors.white),
              ),
              bottomNavigationBarTheme: const BottomNavigationBarThemeData(
                backgroundColor: Color(0xFF1E1E1E),
                selectedItemColor: Colors.blueAccent,
                unselectedItemColor: Colors.grey,
              ),
              textTheme: const TextTheme(
                bodyMedium: TextStyle(color: Colors.white70),
                titleMedium: TextStyle(color: Colors.white),
              ),
            ),

            // --- AUTH WRAPPER (Decides Home vs Login) ---
            home: const AuthWrapper(),
          );
        },
      ),
    );
  }
}

class AuthWrapper extends StatelessWidget {
  const AuthWrapper({super.key});

  @override
  Widget build(BuildContext context) {
    final user = Provider.of<User?>(context);
    if (user == null) {
      return const LoginScreen();
    } else {
      return const HomeScreen();
    }
  }
}