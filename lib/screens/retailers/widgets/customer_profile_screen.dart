import 'package:flutter/material.dart';

class CustomerProfileScreen extends StatefulWidget {
  final String name;
  final String phoneNumber;
  // Add other fields you might have (address, gstin, etc.)

  const CustomerProfileScreen({
    Key? key,
    required this.name,
    required this.phoneNumber
  }) : super(key: key);

  @override
  State<CustomerProfileScreen> createState() => _CustomerProfileScreenState();
}

class _CustomerProfileScreenState extends State<CustomerProfileScreen> {
  // Controllers to manage the text editing
  late TextEditingController _nameController;
  late TextEditingController _phoneController;
  late TextEditingController _addressController;
  late TextEditingController _gstinController;

  @override
  void initState() {
    super.initState();
    _nameController = TextEditingController(text: widget.name);
    _phoneController = TextEditingController(text: widget.phoneNumber);
    _addressController = TextEditingController(text: ""); // Default empty
    _gstinController = TextEditingController(text: ""); // Default empty
  }

  @override
  void dispose() {
    _nameController.dispose();
    _phoneController.dispose();
    _addressController.dispose();
    _gstinController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        backgroundColor: Colors.blue[900],
        title: const Text("Customer Profile"),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: () => Navigator.pop(context),
        ),
      ),
      body: SingleChildScrollView(
        child: Column(
          children: [
            const SizedBox(height: 20),

            // 1. Profile Picture Section
            Center(
              child: Stack(
                children: [
                  CircleAvatar(
                    radius: 40,
                    backgroundColor: Colors.grey[200],
                    child: Icon(Icons.person_outline, size: 40, color: Colors.grey[500]),
                  ),
                  Positioned(
                    bottom: 0,
                    right: 0,
                    child: Container(
                      padding: const EdgeInsets.all(4),
                      decoration: BoxDecoration(
                        color: Colors.blue[900],
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(Icons.camera_alt, color: Colors.white, size: 14),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 8),
            Text(
              "Add photo",
              style: TextStyle(color: Colors.blue[900], fontSize: 12),
            ),
            const SizedBox(height: 15),

            // 2. Share Business Card Button
            OutlinedButton.icon(
              onPressed: () {},
              icon: Icon(Icons.credit_card, size: 18, color: Colors.blue[900]),
              label: Text("SHARE YOUR BUSINESS CARD", style: TextStyle(color: Colors.blue[900])),
              style: OutlinedButton.styleFrom(
                side: BorderSide(color: Colors.blue[900]!),
              ),
            ),
            const SizedBox(height: 10),
            const Divider(thickness: 10, color: Color(0xFFF5F5F5)),

            // 3. Form Fields
            _buildProfileOption(
              icon: Icons.person_outline,
              label: "Name",
              controller: _nameController,
            ),
            _buildProfileOption(
              icon: Icons.phone_outlined,
              label: "Mobile Number",
              controller: _phoneController,
              isPhone: true,
            ),
            _buildProfileOption(
              icon: Icons.location_on_outlined,
              label: "Add Address",
              controller: _addressController,
              hintText: "Enter address",
            ),
            _buildProfileOption(
              icon: Icons.receipt_long_outlined,
              label: "GSTIN",
              controller: _gstinController,
              hintText: "Add GSTIN",
            ),

            // Change to Supplier Option
            ListTile(
              leading: Icon(Icons.swap_horiz, color: Colors.grey[600]),
              title: const Text("Change to Supplier"),
              trailing: Icon(Icons.chevron_right, color: Colors.grey[400]),
              onTap: () {},
            ),
            const Divider(thickness: 10, color: Color(0xFFF5F5F5)),

            // 4. Settings Section
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
              child: Align(
                alignment: Alignment.centerLeft,
                child: Text("Customer Settings", style: TextStyle(color: Colors.grey[600], fontSize: 12)),
              ),
            ),
            ListTile(
              leading: Icon(Icons.sms_outlined, color: Colors.grey[600]),
              title: const Text("Customer SMS Settings"),
              subtitle: const Text("SMS will be sent on each entry", style: TextStyle(fontSize: 12, color: Colors.grey)),
              trailing: Icon(Icons.chevron_right, color: Colors.grey[400]),
              onTap: () {},
            ),
            const SizedBox(height: 20),

            // 5. Delete Button
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16.0),
              child: SizedBox(
                width: double.infinity,
                child: OutlinedButton.icon(
                  onPressed: () {
                    // Handle Delete Logic
                  },
                  icon: const Icon(Icons.delete_outline, color: Colors.red),
                  label: const Text("DELETE CUSTOMER", style: TextStyle(color: Colors.red, fontWeight: FontWeight.bold)),
                  style: OutlinedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    side: const BorderSide(color: Colors.red),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 30),
          ],
        ),
      ),
    );
  }

  // Helper widget to build the editable rows like the image
  Widget _buildProfileOption({
    required IconData icon,
    required String label,
    required TextEditingController controller,
    String? hintText,
    bool isPhone = false,
  }) {
    return Column(
      children: [
        ListTile(
          leading: Icon(icon, color: Colors.grey[600]),
          title: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(label, style: TextStyle(fontSize: 12, color: Colors.grey[600])),
              TextFormField(
                controller: controller,
                keyboardType: isPhone ? TextInputType.phone : TextInputType.text,
                decoration: InputDecoration(
                  isDense: true,
                  contentPadding: const EdgeInsets.symmetric(vertical: 4),
                  border: InputBorder.none,
                  hintText: hintText,
                  hintStyle: const TextStyle(color: Colors.grey),
                ),
                style: const TextStyle(fontSize: 16, color: Colors.black87),
              ),
            ],
          ),
          trailing: Icon(Icons.chevron_right, color: Colors.grey[400]),
        ),
        const Divider(height: 1, indent: 56), // Divider line with indentation
      ],
    );
  }
}