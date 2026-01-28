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
  late TextEditingController _nameCtrl;
  late TextEditingController _phoneCtrl;
  late TextEditingController _addressCtrl;
  late TextEditingController _gstinCtrl;

  @override
  void initState() {
    super.initState();
    _nameCtrl = TextEditingController(text: widget.retailer.name);
    _phoneCtrl = TextEditingController(text: widget.retailer.phone);
    _addressCtrl = TextEditingController(text: widget.retailer.address);
    _gstinCtrl = TextEditingController(text: widget.retailer.gstin);
  }

  void _save() async {
    final db = Provider.of<DatabaseService>(context, listen: false);
    await db.updateRetailer(widget.retailer.id, {
      'name': _nameCtrl.text,
      'phone': _phoneCtrl.text,
      'address': _addressCtrl.text,
      'gstin': _gstinCtrl.text,
    });
    Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text("Edit Profile"),
        backgroundColor: Colors.blue[900],
        actions: [
          TextButton(
            onPressed: _save,
            child: const Text("SAVE", style: TextStyle(color: Colors.white)),
          )
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            TextField(
              controller: _nameCtrl,
              decoration: const InputDecoration(labelText: "Name", icon: Icon(Icons.person)),
            ),
            TextField(
              controller: _phoneCtrl,
              decoration: const InputDecoration(labelText: "Phone", icon: Icon(Icons.phone)),
              keyboardType: TextInputType.phone,
            ),
            TextField(
              controller: _addressCtrl,
              decoration: const InputDecoration(labelText: "Address", icon: Icon(Icons.location_on)),
            ),
            TextField(
              controller: _gstinCtrl,
              decoration: const InputDecoration(labelText: "GSTIN", icon: Icon(Icons.receipt)),
            ),
          ],
        ),
      ),
    );
  }
}