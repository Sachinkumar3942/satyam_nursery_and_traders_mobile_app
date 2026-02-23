import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';
import 'package:satyam_nursery_and_traders/providers/invoice_settings_provider.dart';

class EditShopDetailsScreen extends StatefulWidget {
  const EditShopDetailsScreen({super.key});

  @override
  State<EditShopDetailsScreen> createState() => _EditShopDetailsScreenState();
}

class _EditShopDetailsScreenState extends State<EditShopDetailsScreen> {
  late TextEditingController phoneCtrl;
  late TextEditingController emailCtrl;
  late TextEditingController taglineCtrl; // <--- NEW CONTROLLER
  late TextEditingController tcCtrl;
  late TextEditingController bankCtrl;

  String tcImage = "";
  String sigImage = "";
  bool _isSaving = false;

  @override
  void initState() {
    super.initState();
    final prov = Provider.of<InvoiceSettingsProvider>(context, listen: false);
    phoneCtrl = TextEditingController(text: prov.phoneNumber);
    emailCtrl = TextEditingController(text: prov.email);
    taglineCtrl = TextEditingController(text: prov.tagline);
    tcCtrl = TextEditingController(text: prov.termsAndConditions);
    bankCtrl = TextEditingController(text: prov.bankAccount);
    tcImage = prov.tcImageBase64;
    sigImage = prov.signatureImageBase64;
  }

  Future<void> _pickImage(bool isTc) async {
    final picker = ImagePicker();
    final picked = await picker.pickImage(source: ImageSource.gallery, imageQuality: 50);
    if (picked != null) {
      final bytes = await File(picked.path).readAsBytes();
      final base64String = base64Encode(bytes);
      setState(() {
        if (isTc) {
          tcImage = base64String;
        } else {
          sigImage = base64String;
        }
      });
    }
  }

  void _saveDetails() async {
    setState(() => _isSaving = true);
    final prov = Provider.of<InvoiceSettingsProvider>(context, listen: false);

    await prov.saveStringSetting('inv_phone', phoneCtrl.text);
    await prov.saveStringSetting('inv_email', emailCtrl.text);
    await prov.saveStringSetting('inv_tagline', taglineCtrl.text); // <--- SAVE TAGLINE
    await prov.saveStringSetting('inv_terms', tcCtrl.text);
    await prov.saveStringSetting('inv_bank', bankCtrl.text);
    await prov.saveStringSetting('inv_tc_img', tcImage);
    await prov.saveStringSetting('inv_sig_img', sigImage);

    if (mounted) {
      setState(() => _isSaving = false);
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text("Shop Details Saved!")));
      Navigator.pop(context);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        title: const Text("Edit Shop Details", style: TextStyle(color: Color(0xFF322A5C), fontWeight: FontWeight.bold)),
        backgroundColor: Colors.white,
        foregroundColor: const Color(0xFF322A5C),
        elevation: 1,
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _buildTextField(phoneCtrl, "Phone Number", Icons.phone),
            const SizedBox(height: 16),
            _buildTextField(emailCtrl, "Email Address", Icons.email),
            const SizedBox(height: 16),

            // --- NEW TAGLINE FIELD ---
            _buildTextField(taglineCtrl, "Tagline / Slogan", Icons.storefront),
            const SizedBox(height: 16),

            _buildTextField(bankCtrl, "Bank Account Details", Icons.account_balance, maxLines: 2),
            const SizedBox(height: 16),
            _buildTextField(tcCtrl, "Terms & Conditions", Icons.description, maxLines: 4),
            const SizedBox(height: 24),

            // Image Uploads
            _buildImagePickerBox("T&C Scanner / Shop Ad Image", tcImage, true),
            const SizedBox(height: 20),
            _buildImagePickerBox("Digital Signature", sigImage, false),

            const SizedBox(height: 40),
          ],
        ),
      ),
      bottomNavigationBar: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: Colors.white,
          boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.05), blurRadius: 10, offset: const Offset(0, -5))],
        ),
        child: SafeArea(
          child: SizedBox(
            width: double.infinity,
            child: ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF0D47A1), // Deep Blue
                padding: const EdgeInsets.symmetric(vertical: 16),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
              ),
              onPressed: _isSaving ? null : _saveDetails,
              child: _isSaving
                  ? const SizedBox(height: 20, width: 20, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2))
                  : const Text("SAVE CHANGES", style: TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.bold)),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildTextField(TextEditingController ctrl, String label, IconData icon, {int maxLines = 1}) {
    return TextField(
      controller: ctrl,
      maxLines: maxLines,
      keyboardType: maxLines > 1 ? TextInputType.multiline : TextInputType.text,
      decoration: InputDecoration(
        labelText: label,
        prefixIcon: Icon(icon, color: Colors.grey),
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        alignLabelWithHint: maxLines > 1,
      ),
    );
  }

  Widget _buildImagePickerBox(String title, String base64Str, bool isTc) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Expanded(
              child: Text(title, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 16)),
            ),
            if (base64Str.isNotEmpty)
              TextButton(
                  onPressed: () => setState(() => isTc ? tcImage = "" : sigImage = ""),
                  child: const Text("Remove", style: TextStyle(color: Colors.red))
              )
          ],
        ),
        const SizedBox(height: 8),
        InkWell(
          onTap: () => _pickImage(isTc),
          child: Container(
            height: 180,
            width: double.infinity,
            decoration: BoxDecoration(
              color: Colors.grey[100],
              border: Border.all(color: Colors.grey.shade300),
              borderRadius: BorderRadius.circular(12),
            ),
            child: base64Str.isNotEmpty
                ? ClipRRect(
              borderRadius: BorderRadius.circular(12),
              child: Image.memory(base64Decode(base64Str), fit: BoxFit.contain),
            )
                : const Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(Icons.add_a_photo, size: 40, color: Colors.grey),
                SizedBox(height: 8),
                Text("Tap to Upload Photo", style: TextStyle(color: Colors.grey)),
              ],
            ),
          ),
        ),
      ],
    );
  }
}