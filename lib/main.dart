import "package:android_alarm_manager_plus/android_alarm_manager_plus.dart";
import "package:flutter/material.dart";
import "package:satyam_nursery_and_traders/screens/home/HomeScreen.dart";

void main() async{
  WidgetsFlutterBinding.ensureInitialized();

  // Initialize the Alarm Manager
  await AndroidAlarmManager.initialize();
  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  static final ValueNotifier<ThemeMode> themeNotifier =
  ValueNotifier(ThemeMode.light);

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<ThemeMode>(
      valueListenable: themeNotifier,
      builder: (_, ThemeMode currentMode, __) {
        return MaterialApp(
          debugShowCheckedModeBanner: false,

          theme: ThemeData(
            brightness: Brightness.light,
            scaffoldBackgroundColor: Colors.white,
            appBarTheme: const AppBarTheme(
              backgroundColor: Colors.grey,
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

          home: HomeScreen(),
        );
      },
    );
  }
}