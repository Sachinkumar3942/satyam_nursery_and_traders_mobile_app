import 'package:flutter/material.dart';

class AppModeProvider extends ChangeNotifier {
  bool _isWholesale = true; // Defaults to Wholesale (Your existing mode)

  bool get isWholesale => _isWholesale;

  // Label Helper: Returns "Retailer" or "Customer" based on mode
  String get entityName => _isWholesale ? "Retailer" : "Customer";

  // Collection Helper: Returns DB path
  String get collectionName => _isWholesale ? "retailers" : "customers";

  void toggleMode(bool value) {
    _isWholesale = value;
    notifyListeners();
  }
}