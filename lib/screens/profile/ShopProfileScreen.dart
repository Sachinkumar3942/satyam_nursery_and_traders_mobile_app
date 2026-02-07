import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:cloud_firestore/cloud_firestore.dart'; // Needed for snapshot handling if explicit types are used
import 'package:satyam_nursery_and_traders/services/database_service.dart';

class ShopProfileScreen extends StatefulWidget {
  const ShopProfileScreen({super.key});

  @override
  State<ShopProfileScreen> createState() => _ShopProfileScreenState();
}

class _ShopProfileScreenState extends State<ShopProfileScreen> {
  final _nameCtrl = TextEditingController();
  final _phoneCtrl = TextEditingController();
  final _addressCtrl = TextEditingController();
  bool _isLoading = false;

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  void _loadData() async {
    final db = Provider.of<DatabaseService>(context, listen: false);

    // Get the stream and take the first snapshot
    var snap = await db.getShopProfile().first;

    if (snap.exists && snap.data() != null) {
      var data = snap.data() as Map<String, dynamic>;
      setState(() {
        _nameCtrl.text = data['ownerName'] ?? "";
        _phoneCtrl.text = data['shopPhone'] ?? "";
        _addressCtrl.text = data['shopAddress'] ?? "";
      });
    }
  }

  void _saveProfile() async {
    setState(() => _isLoading = true);
    final db = Provider.of<DatabaseService>(context, listen: false);

    try {
      // --- FIX IS HERE ---
      // We must pass a Map {} with specific keys matching your database
      await db.updateShopProfile({
        'ownerName': _nameCtrl.text.trim(),
        'shopPhone': _phoneCtrl.text.trim(),
        'shopAddress': _addressCtrl.text.trim(),
      });

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text("Profile Updated Successfully!"), backgroundColor: Colors.green));
        Navigator.pop(context);
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text("Error: $e"), backgroundColor: Colors.red));
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    bool isDark = Theme.of(context).brightness == Brightness.dark;

    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      appBar: AppBar(
        title: const Text("My Profile"),
        backgroundColor: Theme.of(context).appBarTheme.backgroundColor,
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Column(
          children: [
            // Avatar Placeholder
            CircleAvatar(
              radius: 50,
              backgroundColor: isDark ? Colors.grey[800] : Colors.grey[200],
              child: Icon(Icons.person, size: 50, color: isDark ? Colors.white70 : Colors.grey[500]),
            ),
            const SizedBox(height: 30),

            // Fields
            _buildTextField("Owner / Shop Name", Icons.store, _nameCtrl),
            const SizedBox(height: 20),
            _buildTextField("Phone Number", Icons.phone, _phoneCtrl, isPhone: true),
            const SizedBox(height: 20),
            _buildTextField("Address", Icons.location_on, _addressCtrl),
            const SizedBox(height: 40),

            // Save Button
            SizedBox(
              width: double.infinity,
              height: 50,
              child: ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: isDark ? Colors.blueAccent : Colors.blue[900],
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                ),
                onPressed: _isLoading ? null : _saveProfile,
                child: _isLoading
                    ? const CircularProgressIndicator(color: Colors.white)
                    : const Text("SAVE DETAILS", style: TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.bold)),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTextField(String label, IconData icon, TextEditingController ctrl, {bool isPhone = false}) {
    return TextField(
      controller: ctrl,
      keyboardType: isPhone ? TextInputType.phone : TextInputType.text,
      decoration: InputDecoration(
        labelText: label,
        prefixIcon: Icon(icon),
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
      ),
    );
  }
}