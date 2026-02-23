import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:satyam_nursery_and_traders/providers/invoice_settings_provider.dart';

// ==========================================
// 1. SHARING SETTINGS SCREEN
// ==========================================
class SharingSettingsScreen extends StatelessWidget {
  const SharingSettingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final settings = Provider.of<InvoiceSettingsProvider>(context);
    final bool isDark = Theme.of(context).brightness == Brightness.dark;
    final Color scaffoldBg = Theme.of(context).scaffoldBackgroundColor;
    final Color appBarBg = Theme.of(context).appBarTheme.backgroundColor ?? (isDark ? const Color(0xFF1F1F1F) : Colors.white);
    final Color textColor = isDark ? Colors.white : const Color(0xFF322A5C);
    final Color primaryIconColor = isDark ? Colors.deepPurple[200]! : const Color(0xFF5E4B8A);

    return Scaffold(
      backgroundColor: scaffoldBg,
      appBar: AppBar(title: Text("Sharing Settings", style: TextStyle(color: textColor, fontWeight: FontWeight.bold)), backgroundColor: appBarBg, elevation: 1, iconTheme: IconThemeData(color: textColor)),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(padding: const EdgeInsets.all(16), child: Text("Share Invoice As", style: TextStyle(fontWeight: FontWeight.bold, color: isDark ? Colors.grey[400] : Colors.grey))),
          RadioListTile<String>(
            title: Row(children: [const Icon(Icons.picture_as_pdf, color: Colors.red), const SizedBox(width: 10), Text("PDF", style: TextStyle(color: isDark ? Colors.white : Colors.black))]),
            value: "PDF",
            groupValue: settings.shareAs,
            activeColor: primaryIconColor,
            onChanged: (val) => settings.saveStringSetting('inv_share_as', val!),
          ),
          Divider(height: 1, color: isDark ? Colors.grey[800] : Colors.grey[300]),
          RadioListTile<String>(
            title: Row(children: [const Icon(Icons.image, color: Colors.teal), const SizedBox(width: 10), Text("Image", style: TextStyle(color: isDark ? Colors.white : Colors.black))]),
            value: "Image",
            groupValue: settings.shareAs,
            activeColor: primaryIconColor,
            onChanged: (val) => settings.saveStringSetting('inv_share_as', val!),
          ),
        ],
      ),
    );
  }
}

// ==========================================
// 2. PRINT SETTINGS SCREEN
// ==========================================
class PrintSettingsScreen extends StatelessWidget {
  const PrintSettingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final settings = Provider.of<InvoiceSettingsProvider>(context);
    final bool isDark = Theme.of(context).brightness == Brightness.dark;
    final Color scaffoldBg = Theme.of(context).scaffoldBackgroundColor;
    final Color appBarBg = Theme.of(context).appBarTheme.backgroundColor ?? (isDark ? const Color(0xFF1F1F1F) : Colors.white);
    final Color textColor = isDark ? Colors.white : const Color(0xFF322A5C);
    final Color primaryIconColor = isDark ? Colors.deepPurple[200]! : const Color(0xFF5E4B8A);

    return Scaffold(
      backgroundColor: scaffoldBg,
      appBar: AppBar(title: Text("Print Settings", style: TextStyle(color: textColor, fontWeight: FontWeight.bold)), backgroundColor: appBarBg, elevation: 1, iconTheme: IconThemeData(color: textColor)),
      body: ListView(
        children: [
          RadioListTile<bool>(
            title: Row(children: [Icon(Icons.print, color: primaryIconColor), const SizedBox(width: 10), Expanded(child: Text("Regular Printer (A4 or A5 size)", style: TextStyle(color: isDark ? Colors.white : Colors.black)))]),
            value: false,
            groupValue: settings.isThermalPrinter,
            activeColor: primaryIconColor,
            onChanged: (val) => settings.saveBoolSetting('inv_is_thermal', val!),
          ),
          if (!settings.isThermalPrinter)
            Padding(
              padding: const EdgeInsets.only(left: 56, right: 16, bottom: 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text("Select Page Size", style: TextStyle(color: isDark ? Colors.grey[400] : Colors.grey)),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      ChoiceChip(
                        label: const Text("A4"),
                        selected: settings.printSize == "A4",
                        selectedColor: primaryIconColor.withOpacity(0.2),
                        backgroundColor: isDark ? Colors.grey[800] : Colors.grey[100],
                        labelStyle: TextStyle(color: settings.printSize == "A4" ? primaryIconColor : (isDark ? Colors.white : Colors.black)),
                        onSelected: (val) => settings.saveStringSetting('inv_print_size', "A4"),
                      ),
                      const SizedBox(width: 10),
                      ChoiceChip(
                        label: const Text("A5"),
                        selected: settings.printSize == "A5",
                        selectedColor: primaryIconColor.withOpacity(0.2),
                        backgroundColor: isDark ? Colors.grey[800] : Colors.grey[100],
                        labelStyle: TextStyle(color: settings.printSize == "A5" ? primaryIconColor : (isDark ? Colors.white : Colors.black)),
                        onSelected: (val) => settings.saveStringSetting('inv_print_size', "A5"),
                      ),
                    ],
                  )
                ],
              ),
            ),
          Divider(height: 1, color: isDark ? Colors.grey[800] : Colors.grey[300]),
          RadioListTile<bool>(
            title: Row(children: [Icon(Icons.receipt, color: primaryIconColor), const SizedBox(width: 10), Expanded(child: Text("Bluetooth thermal printer", style: TextStyle(color: isDark ? Colors.white : Colors.black)))]),
            value: true,
            groupValue: settings.isThermalPrinter,
            activeColor: primaryIconColor,
            onChanged: (val) => settings.saveBoolSetting('inv_is_thermal', val!),
          ),
          if (settings.isThermalPrinter)
            Padding(
              padding: const EdgeInsets.only(left: 56, right: 16, top: 8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text("Available Device", style: TextStyle(color: isDark ? Colors.grey[400] : Colors.grey)),
                  TextButton(onPressed: (){}, child: Text("Connect Device", style: TextStyle(color: primaryIconColor, fontWeight: FontWeight.bold))),
                ],
              ),
            )
        ],
      ),
    );
  }
}

// ==========================================
// 3. ADDITIONAL SETTINGS SCREEN
// ==========================================
class AdditionalSettingsScreen extends StatelessWidget {
  const AdditionalSettingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final settings = Provider.of<InvoiceSettingsProvider>(context);
    final bool isDark = Theme.of(context).brightness == Brightness.dark;
    final Color scaffoldBg = Theme.of(context).scaffoldBackgroundColor;
    final Color appBarBg = Theme.of(context).appBarTheme.backgroundColor ?? (isDark ? const Color(0xFF1F1F1F) : Colors.white);
    final Color textColor = isDark ? Colors.white : const Color(0xFF322A5C);
    final Color primaryIconColor = isDark ? Colors.deepPurple[200]! : const Color(0xFF5E4B8A);
    final Color previewBg = isDark ? Colors.grey[900]! : Colors.grey[100]!;
    final Color cardBg = Theme.of(context).cardColor;

    return Scaffold(
      backgroundColor: scaffoldBg,
      appBar: AppBar(title: Text("Additional Settings", style: TextStyle(color: textColor, fontWeight: FontWeight.bold)), backgroundColor: appBarBg, elevation: 1, iconTheme: IconThemeData(color: textColor)),
      body: Column(
        children: [
          // UI Preview Mockup
          Container(
            height: 200, color: previewBg, width: double.infinity,
            padding: const EdgeInsets.all(20),
            child: Container(
              color: cardBg,
              padding: const EdgeInsets.all(16),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.end,
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text("Total Amount: ₹ 2,26,713", style: TextStyle(fontWeight: FontWeight.bold, color: isDark ? Colors.white : Colors.black)),
                  Text("Received Amount: ₹ 2,26,713", style: TextStyle(fontSize: 12, color: isDark ? Colors.white70 : Colors.black87)),
                  Text("Balance: ₹ 0", style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12, color: isDark ? Colors.white : Colors.black)),
                  if (settings.showPartyBalance) ...[
                    const SizedBox(height: 10),
                    Container(
                      padding: const EdgeInsets.all(4),
                      decoration: BoxDecoration(border: Border.all(color: Colors.red, style: BorderStyle.solid)), // Mocking dashed
                      child: Column(
                        children: [
                          Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [Text("Previous Balance", style: TextStyle(fontSize: 10, color: isDark ? Colors.white70 : Colors.black87)), Text("₹ 50,000", style: TextStyle(fontSize: 10, color: isDark ? Colors.white70 : Colors.black87))]),
                          Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [Text("Current Balance", style: TextStyle(fontSize: 10, color: isDark ? Colors.white70 : Colors.black87)), Text("₹ 50,000", style: TextStyle(fontSize: 10, color: isDark ? Colors.white70 : Colors.black87))]),
                        ],
                      ),
                    )
                  ]
                ],
              ),
            ),
          ),
          Divider(height: 1, color: isDark ? Colors.grey[800] : Colors.grey[300]),
          Expanded(
            child: ListView(
              children: [
                SwitchListTile(
                  title: Text("Show Party Balance", style: TextStyle(color: isDark ? Colors.white : Colors.black)),
                  secondary: Icon(Icons.currency_rupee, color: primaryIconColor),
                  activeColor: primaryIconColor,
                  value: settings.showPartyBalance,
                  onChanged: (val) => settings.saveBoolSetting('inv_party_balance', val),
                ),
                SwitchListTile(
                  title: Text("Show Item Description", style: TextStyle(color: isDark ? Colors.white : Colors.black)),
                  secondary: Icon(Icons.inventory_2_outlined, color: primaryIconColor),
                  activeColor: primaryIconColor,
                  value: settings.showItemDescription,
                  onChanged: (val) => settings.saveBoolSetting('inv_item_desc', val),
                ),
                SwitchListTile(
                  title: Text("Show Alternate Unit in Invoice", style: TextStyle(color: isDark ? Colors.white : Colors.black)),
                  secondary: Icon(Icons.article_outlined, color: primaryIconColor),
                  activeColor: primaryIconColor,
                  value: settings.showAlternateUnit,
                  onChanged: (val) => settings.saveBoolSetting('inv_alt_unit', val),
                ),
                SwitchListTile(
                  title: Text("Price History", style: TextStyle(color: isDark ? Colors.white : Colors.black)),
                  subtitle: Text("Show last 5 sales/purchase prices", style: TextStyle(fontSize: 12, color: isDark ? Colors.grey[400] : Colors.grey)),
                  secondary: Icon(Icons.history, color: primaryIconColor),
                  activeColor: primaryIconColor,
                  value: settings.priceHistory,
                  onChanged: (val) => settings.saveBoolSetting('inv_price_hist', val),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// ==========================================
// 4. THEME & COLOR SCREEN
// ==========================================
class ThemeAndColorScreen extends StatelessWidget {
  const ThemeAndColorScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final settings = Provider.of<InvoiceSettingsProvider>(context);
    final bool isDark = Theme.of(context).brightness == Brightness.dark;
    final Color scaffoldBg = Theme.of(context).scaffoldBackgroundColor;
    final Color appBarBg = Theme.of(context).appBarTheme.backgroundColor ?? (isDark ? const Color(0xFF1F1F1F) : Colors.white);
    final Color textColor = isDark ? Colors.white : const Color(0xFF322A5C);
    final Color previewBg = isDark ? Colors.grey[900]! : Colors.grey[100]!;
    final Color cardBg = Theme.of(context).cardColor;

    // Convert hex string to actual Flutter Color for the preview
    Color selectedColor = Color(int.parse(settings.themeColorHex));

    return Scaffold(
      backgroundColor: scaffoldBg,
      appBar: AppBar(title: Text("Theme & Color", style: TextStyle(color: textColor, fontWeight: FontWeight.bold)), backgroundColor: appBarBg, elevation: 1, iconTheme: IconThemeData(color: textColor)),
      body: Column(
        children: [
          // UI Preview Mockup
          Expanded(
            child: Container(
              color: previewBg,
              padding: const EdgeInsets.all(16),
              child: Container(
                decoration: BoxDecoration(
                    color: cardBg,
                    border: settings.themeStyle == "Luxury" ? Border.all(color: selectedColor, width: 3) : null,
                    boxShadow: [BoxShadow(color: Colors.black.withOpacity(isDark ? 0.3 : 0.1), blurRadius: 5)]
                ),
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text("TAX INVOICE", style: TextStyle(color: selectedColor, fontWeight: FontWeight.bold)),
                    const SizedBox(height: 10),
                    Text("Business Name", style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: isDark ? Colors.white : Colors.black)),
                    const SizedBox(height: 10),
                    Container(
                      color: settings.themeStyle == "Luxury" ? selectedColor.withOpacity(0.1) : (isDark ? Colors.grey[800] : Colors.grey[200]),
                      padding: const EdgeInsets.all(8),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text("Invoice No.: 1", style: TextStyle(color: isDark ? Colors.white : Colors.black)),
                          Text("Date: 22/02/2026", style: TextStyle(color: isDark ? Colors.white : Colors.black))
                        ],
                      ),
                    ),
                    const SizedBox(height: 10),
                    Text("BILL TO", style: TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: isDark ? Colors.white : Colors.black)),
                    Text("Rakesh Enterprises", style: TextStyle(fontSize: 12, color: isDark ? Colors.white70 : Colors.black87)),
                  ],
                ),
              ),
            ),
          ),

          // Selectors
          Container(
            padding: const EdgeInsets.all(16),
            color: scaffoldBg,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text("Theme Styling", style: TextStyle(fontWeight: FontWeight.bold, color: isDark ? Colors.grey[400] : Colors.grey)),
                const SizedBox(height: 10),
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      _buildThemeChip(context, "Stylish", settings, isDark),
                      _buildThemeChip(context, "Luxury", settings, isDark),
                      _buildThemeChip(context, "Advance GST", settings, isDark),
                    ],
                  ),
                ),
                const SizedBox(height: 20),
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      _buildColorCircle(context, "0xFF000000", settings), // Black
                      _buildColorCircle(context, "0xFF4CAF50", settings), // Green
                      _buildColorCircle(context, "0xFF1976D2", settings), // Blue
                      _buildColorCircle(context, "0xFF7B1FA2", settings), // Purple
                      _buildColorCircle(context, "0xFFD32F2F", settings), // Red
                      _buildColorCircle(context, "0xFFFFA000", settings), // Yellow
                    ],
                  ),
                )
              ],
            ),
          )
        ],
      ),
    );
  }

  Widget _buildThemeChip(BuildContext context, String label, InvoiceSettingsProvider settings, bool isDark) {
    bool isSelected = settings.themeStyle == label;
    Color primaryIconColor = isDark ? Colors.deepPurple[200]! : const Color(0xFF5E4B8A);

    return Padding(
      padding: const EdgeInsets.only(right: 8.0),
      child: ChoiceChip(
        label: Text(label),
        selected: isSelected,
        selectedColor: primaryIconColor.withOpacity(0.2),
        backgroundColor: isDark ? Colors.grey[800] : Colors.grey[100],
        labelStyle: TextStyle(color: isSelected ? primaryIconColor : (isDark ? Colors.white : Colors.black), fontWeight: isSelected ? FontWeight.bold : FontWeight.normal),
        onSelected: (val) => settings.saveStringSetting('inv_theme_style', label),
      ),
    );
  }

  Widget _buildColorCircle(BuildContext context, String hexColor, InvoiceSettingsProvider settings) {
    bool isSelected = settings.themeColorHex == hexColor;
    return GestureDetector(
      onTap: () => settings.saveStringSetting('inv_theme_color', hexColor),
      child: Container(
        margin: const EdgeInsets.only(right: 12),
        height: 40, width: 40,
        decoration: BoxDecoration(
          color: Color(int.parse(hexColor)),
          shape: BoxShape.circle,
          border: Border.all(color: Colors.white, width: 2), // small border to pop out from dark bg
        ),
        child: isSelected ? const Icon(Icons.check, color: Colors.white) : null,
      ),
    );
  }
}