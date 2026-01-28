import 'package:android_alarm_manager_plus/android_alarm_manager_plus.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:satyam_nursery_and_traders/screens/home/HomeScreen.dart';
import 'package:satyam_nursery_and_traders/screens/login/login_screen.dart';
import 'package:satyam_nursery_and_traders/services/database_service.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp();
  await AndroidAlarmManager.initialize();
  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  static final ValueNotifier<ThemeMode> themeNotifier =
  ValueNotifier(ThemeMode.light);

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        // 1. User Stream (Listens for Login/Logout)
        StreamProvider<User?>.value(
          value: FirebaseAuth.instance.authStateChanges(),
          initialData: null,
        ),

        // 2. Database Service (GLOBAL ACCESS)
        // We use ProxyProvider to automatically pass the User ID to the DatabaseService
        // This ensures the database is available to ALL screens (Home, Details, Profile, etc.)
        ProxyProvider<User?, DatabaseService>(
          update: (_, user, __) => DatabaseService(
            // If user is logged in, use their ID. If not, use 'temp' (Login screen prevents access anyway)
            shopId: user?.uid ?? 'temp_id',
          ),
        ),
      ],
      child: ValueListenableBuilder<ThemeMode>(
        valueListenable: themeNotifier,
        builder: (_, ThemeMode currentMode, __) {
          return MaterialApp(
            debugShowCheckedModeBanner: false,
            title: 'Satyam Nursery',
            theme: ThemeData(
              brightness: Brightness.light,
              scaffoldBackgroundColor: Colors.white,
              primarySwatch: Colors.blue,
              appBarTheme: const AppBarTheme(
                backgroundColor: Colors.blue,
                iconTheme: IconThemeData(color: Colors.white),
              ),
              useMaterial3: true,
            ),
            darkTheme: ThemeData(
              brightness: Brightness.dark,
              scaffoldBackgroundColor: Colors.grey[900],
              appBarTheme: AppBarTheme(
                backgroundColor: Colors.grey[950],
                iconTheme: const IconThemeData(color: Colors.white),
              ),
              useMaterial3: true,
            ),
            themeMode: currentMode,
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

    // Simple Traffic Control:
    if (user == null) {
      return const LoginScreen();
    } else {
      // We don't need to inject Provider here anymore because it's now GLOBAL in MyApp.
      return const HomeScreen();
    }
  }
}