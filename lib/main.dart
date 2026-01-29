import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:satyam_nursery_and_traders/services/database_service.dart';
import 'package:satyam_nursery_and_traders/screens/home/HomeScreen.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp();
  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  // --- GLOBAL THEME CONTROLLER ---
  // This allows us to access MyApp.themeNotifier from anywhere in the app
  static final ValueNotifier<ThemeMode> themeNotifier = ValueNotifier(ThemeMode.light);

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        Provider<DatabaseService>(create: (_) => DatabaseService()),
      ],
      // Rebuild the MaterialApp whenever the themeNotifier changes
      child: ValueListenableBuilder<ThemeMode>(
        valueListenable: themeNotifier,
        builder: (context, currentMode, child) {
          return MaterialApp(
            debugShowCheckedModeBanner: false,
            title: 'Satyam Nursery',
            themeMode: currentMode,

            // --- LIGHT THEME SETTINGS ---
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
                selectedItemColor: Color(0xFF0D47A1), // Blue[900]
                unselectedItemColor: Colors.grey,
              ),
            ),

            // --- DARK THEME SETTINGS ---
            darkTheme: ThemeData(
              brightness: Brightness.dark,
              primaryColor: Colors.blue[900],
              scaffoldBackgroundColor: const Color(0xFF121212), // Standard Dark Grey
              cardColor: const Color(0xFF1E1E1E), // Slightly lighter grey for cards
              appBarTheme: const AppBarTheme(
                backgroundColor: Color(0xFF1F1F1F), // Dark AppBar
                iconTheme: IconThemeData(color: Colors.white),
              ),
              bottomNavigationBarTheme: const BottomNavigationBarThemeData(
                backgroundColor: Color(0xFF1E1E1E),
                selectedItemColor: Colors.blueAccent, // Lighter blue for visibility
                unselectedItemColor: Colors.grey,
              ),
              // Ensure text shows up on dark backgrounds
              textTheme: const TextTheme(
                bodyMedium: TextStyle(color: Colors.white70),
                titleMedium: TextStyle(color: Colors.white),
              ),
            ),

            home: const HomeScreen(),
          );
        },
      ),
    );
  }
}