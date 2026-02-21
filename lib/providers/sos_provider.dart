import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

class SosProvider extends ChangeNotifier {
  bool _isSosMode = false;
  bool get isSosMode => _isSosMode;

  SosProvider() {
    _loadSosState();
  }

  // Instantly loads state even without internet
  Future<void> _loadSosState() async {
    final prefs = await SharedPreferences.getInstance();
    _isSosMode = prefs.getBool('sos_mode') ?? false;
    notifyListeners();
  }

  // Toggles the decoy mode on/off
  Future<void> toggleSosMode() async {
    _isSosMode = !_isSosMode;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('sos_mode', _isSosMode);
    notifyListeners();
  }
}