import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

class InvoiceSettingsProvider extends ChangeNotifier {
  // --- Shop Details ---
  String phoneNumber = "";
  bool showPhoneNumber = true;
  String email = "";
  String bankAccount = "";
  String tagline = "";
  String termsAndConditions = "1. Goods once sold will not be taken back or exchanged.\n2. All disputes are subject to jurisdiction only.";

  String tcImageBase64 = "";
  String signatureImageBase64 = "";

  // --- Print, Share & Theme Settings ---
  bool isThermalPrinter = false;
  String printSize = "A4"; // "A4" or "A5"
  String shareAs = "PDF";  // "PDF" or "Image"
  String themeColorHex = "0xFF5E4B8A"; // Default Purple
  String themeStyle = "Stylish"; // "Stylish", "Luxury", etc.

  // --- Additional Settings ---
  bool showPartyBalance = true;
  bool showItemDescription = false;
  bool showAlternateUnit = false;
  bool priceHistory = false;

  InvoiceSettingsProvider() {
    _loadSettings();
  }

  Future<void> _loadSettings() async {
    final prefs = await SharedPreferences.getInstance();

    phoneNumber = prefs.getString('inv_phone') ?? "";
    showPhoneNumber = prefs.getBool('inv_show_phone') ?? true;
    email = prefs.getString('inv_email') ?? "";
    bankAccount = prefs.getString('inv_bank') ?? "";
    tagline = prefs.getString('inv_tagline') ?? "";
    termsAndConditions = prefs.getString('inv_terms') ?? "1. Goods once sold will not be taken back or exchanged.\n2. All disputes are subject to jurisdiction only.";

    tcImageBase64 = prefs.getString('inv_tc_img') ?? "";
    signatureImageBase64 = prefs.getString('inv_sig_img') ?? "";

    isThermalPrinter = prefs.getBool('inv_is_thermal') ?? false;
    printSize = prefs.getString('inv_print_size') ?? "A4";
    shareAs = prefs.getString('inv_share_as') ?? "PDF";
    themeColorHex = prefs.getString('inv_theme_color') ?? "0xFF5E4B8A";
    themeStyle = prefs.getString('inv_theme_style') ?? "Stylish";

    showPartyBalance = prefs.getBool('inv_party_balance') ?? true;
    showItemDescription = prefs.getBool('inv_item_desc') ?? false;
    showAlternateUnit = prefs.getBool('inv_alt_unit') ?? false;
    priceHistory = prefs.getBool('inv_price_hist') ?? false;

    notifyListeners();
  }

  Future<void> saveStringSetting(String key, String value) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(key, value);
    await _loadSettings();
  }

  Future<void> saveBoolSetting(String key, bool value) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(key, value);
    await _loadSettings();
  }
}