import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:satyam_nursery_and_traders/models/retailer_model.dart';
import 'package:satyam_nursery_and_traders/services/database_service.dart';

class CustomerProfileScreen extends StatefulWidget {
  final RetailerModel retailer;

  const CustomerProfileScreen({super.key, required this.retailer});

  @override
  State<CustomerProfileScreen> createState() => _CustomerProfileScreenState();
}

class _CustomerProfileScreenState extends State<CustomerProfileScreen> {
  // Controllers for editing (optional, if you want edit capability here too)
  late TextEditingController _nameCtrl;
  late TextEditingController _phoneCtrl;
  late TextEditingController _addressCtrl;

  @override
  void initState() {
    super.initState();
    _nameCtrl = TextEditingController(text: widget.retailer.name);
    _phoneCtrl = TextEditingController(text: widget.retailer.phone);
    _addressCtrl = TextEditingController(text: widget.retailer.address);
  }

  // --- DELETE LOGIC ---
  void _confirmDelete(BuildContext context) {
    final db = Provider.of<DatabaseService>(context, listen: false);

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text("Delete Customer?"),
        content: const Text(
          "Warning: This will permanently delete this customer and ALL their transaction history.\n\nThis action cannot be undone.",
          style: TextStyle(color: Colors.red),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx), // Close dialog
            child: const Text("Cancel"),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
            onPressed: () async {
              // 1. Close Dialog
              Navigator.pop(ctx);

              // 2. Show Loading Indicator
              showDialog(
                  context: context,
                  barrierDismissible: false,
                  builder: (c) => const Center(child: CircularProgressIndicator())
              );

              try {
                // 3. Perform Delete
                await db.deleteRetailer(widget.retailer.id);

                if (context.mounted) {
                  // 4. Navigate all the way back to Home/RetailerList
                  // We pop 3 times: Loading -> ProfileScreen -> CustomerDetailScreen -> Back to List
                  Navigator.of(context).popUntil((route) => route.isFirst);

                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text("Customer deleted successfully")),
                  );
                }
              } catch (e) {
                if (context.mounted) {
                  Navigator.pop(context); // Close loading
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(content: Text("Error deleting: $e")),
                  );
                }
              }
            },
            child: const Text("DELETE PERMANENTLY", style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );
  }

  // --- SAVE/UPDATE LOGIC ---
  void _saveChanges() async {
    final db = Provider.of<DatabaseService>(context, listen: false);
    await db.updateRetailer(widget.retailer.id, {
      'name': _nameCtrl.text,
      'phone': _phoneCtrl.text,
      'address': _addressCtrl.text,
    });
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text("Profile Updated")));
      Navigator.pop(context);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Scaffold(
      appBar: AppBar(
        title: const Text("Edit Profile"),
        backgroundColor: Colors.blue[900],
        foregroundColor: Colors.white,
        actions: [
          TextButton(
              onPressed: _saveChanges,
              child: const Text("SAVE", style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold))
          )
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Column(
          children: [
            // Avatar
            CircleAvatar(
              radius: 50,
              backgroundColor: Colors.blue[100],
              child: Text(
                widget.retailer.name.isNotEmpty ? widget.retailer.name[0].toUpperCase() : "C",
                style: TextStyle(fontSize: 40, color: Colors.blue[900], fontWeight: FontWeight.bold),
              ),
            ),
            const SizedBox(height: 30),

            // Form Fields
            _buildTextField("Name", _nameCtrl, Icons.person),
            const SizedBox(height: 15),
            _buildTextField("Phone Number", _phoneCtrl, Icons.phone, isNumber: true),
            const SizedBox(height: 15),
            _buildTextField("Address", _addressCtrl, Icons.location_on),

            const SizedBox(height: 50),
            const Divider(),
            const SizedBox(height: 20),

            // --- DELETE BUTTON ---
            SizedBox(
              width: double.infinity,
              height: 50,
              child: OutlinedButton.icon(
                style: OutlinedButton.styleFrom(
                  side: const BorderSide(color: Colors.red),
                  foregroundColor: Colors.red,
                ),
                icon: const Icon(Icons.delete_forever),
                label: const Text("DELETE CUSTOMER"),
                onPressed: () => _confirmDelete(context),
              ),
            ),
            const SizedBox(height: 10),
            const Text(
              "This will remove the customer and all related transactions.",
              style: TextStyle(color: Colors.grey, fontSize: 12),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTextField(String label, TextEditingController ctrl, IconData icon, {bool isNumber = false}) {
    return TextField(
      controller: ctrl,
      keyboardType: isNumber ? TextInputType.phone : TextInputType.text,
      decoration: InputDecoration(
        labelText: label,
        prefixIcon: Icon(icon),
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
      ),
    );
  }
}