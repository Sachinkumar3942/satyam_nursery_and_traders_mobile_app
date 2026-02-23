import 'package:flutter/material.dart';
import 'package:satyam_nursery_and_traders/screens/settings/edit_shop_details_screen.dart';
import 'package:satyam_nursery_and_traders/screens/settings/invoice_sub_settings_screens.dart';

class InvoiceSettingsScreen extends StatelessWidget {
  const InvoiceSettingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    bool isDark = Theme.of(context).brightness == Brightness.dark;

    // Dynamic colors for the AppBar based on theme
    Color appBarTextColor = isDark ? Colors.white : const Color(0xFF322A5C);
    Color scaffoldBg = Theme.of(context).scaffoldBackgroundColor;
    Color appBarBg = Theme.of(context).appBarTheme.backgroundColor ?? (isDark ? const Color(0xFF1F1F1F) : Colors.white);

    return Scaffold(
      backgroundColor: scaffoldBg,
      appBar: AppBar(
        title: Text("Invoice Settings", style: TextStyle(color: appBarTextColor, fontWeight: FontWeight.bold)),
        backgroundColor: appBarBg,
        foregroundColor: appBarTextColor,
        elevation: 1,
        leading: IconButton(icon: Icon(Icons.arrow_back, color: appBarTextColor), onPressed: () => Navigator.pop(context)),
      ),
      body: ListView(
        children: [
          _buildListTile(context, Icons.receipt_long, "Generate e-Way Bills & e-Invoices", subtitle: "Directly generate GST invoice documents...", onTap: () {}),
          _buildListTile(context, Icons.palette_outlined, "Theme & Color", onTap: () {
            Navigator.push(context, MaterialPageRoute(builder: (context)=> const ThemeAndColorScreen()));
          }),
          // --- Shop Details Router ---
          _buildListTile(context, Icons.store_mall_directory_outlined, "Edit Shop Details", subtitle: "Phone, Email, Bank, T&C, QR & Signature", onTap: () {
            Navigator.push(context, MaterialPageRoute(builder: (context) => const EditShopDetailsScreen()));
          }),
          _buildListTile(context, Icons.settings_outlined, "Additional Settings", onTap: () {
            Navigator.push(context, MaterialPageRoute(builder: (context) => const AdditionalSettingsScreen()));
          }),
          _buildListTile(context, Icons.print_outlined, "Print Settings", onTap: () {
            Navigator.push(context, MaterialPageRoute(builder: (context) => const PrintSettingsScreen()));
          }),
          _buildListTile(context, Icons.share_outlined, "Sharing Settings", onTap: () {
            Navigator.push(context, MaterialPageRoute(builder: (context) => const SharingSettingsScreen()));
          }),
        ],
      ),
    );
  }

  // Pass context here to check the theme state for the list items
  Widget _buildListTile(BuildContext context, IconData icon, String title, {String? subtitle, String? trailingText, required VoidCallback onTap}) {
    bool isDark = Theme.of(context).brightness == Brightness.dark;

    // Dynamic colors for List items
    Color iconColor = isDark ? Colors.deepPurple[200]! : const Color(0xFF6B52A3);
    Color titleColor = isDark ? Colors.white : Colors.black87;
    Color chevronColor = isDark ? Colors.white54 : const Color(0xFF322A5C);

    return Column(
      children: [
        ListTile(
          contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 4),
          leading: Icon(icon, color: iconColor),
          title: Text(title, style: TextStyle(fontSize: 16, fontWeight: FontWeight.w500, color: titleColor)),
          subtitle: subtitle != null ? Text(subtitle, style: const TextStyle(color: Colors.grey, fontSize: 12)) : null,
          trailing: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (trailingText != null) Text(trailingText, style: const TextStyle(color: Colors.grey, fontSize: 12)),
              const SizedBox(width: 8),
              Icon(Icons.chevron_right, color: chevronColor),
            ],
          ),
          onTap: onTap,
        ),
        Divider(height: 1, indent: 60, color: isDark ? Colors.grey[800] : Colors.grey[300]),
      ],
    );
  }
}