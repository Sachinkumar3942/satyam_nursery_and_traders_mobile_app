import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';
import 'package:satyam_nursery_and_traders/models/transaction_model.dart';
import 'package:satyam_nursery_and_traders/services/database_service.dart';
import 'package:intl/intl.dart';

// ----------------------------------------
// 1. ENTRY DETAIL SCREEN (The Viewer)
// ----------------------------------------
class EntryDetailScreen extends StatefulWidget {
  final TransactionModel transaction;
  final String customerName;

  const EntryDetailScreen({
    super.key,
    required this.transaction,
    required this.customerName,
  });

  @override
  State<EntryDetailScreen> createState() => _EntryDetailScreenState();
}

class _EntryDetailScreenState extends State<EntryDetailScreen> {
  late TransactionModel _currentTransaction;

  @override
  void initState() {
    super.initState();
    _currentTransaction = widget.transaction;
  }

  void _navigateToEditPage() async {
    final updatedTransaction = await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => EditEntryScreen(transaction: _currentTransaction),
      ),
    );

    // If changes were saved, update the UI immediately
    if (updatedTransaction != null && mounted) {
      setState(() {
        _currentTransaction = updatedTransaction;
      });
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text("Entry Updated Successfully!")));
    }
  }

  // Helper to handle displaying either Network URL or Base64 String
  Widget _buildImageWidget(String imagePath) {
    if (imagePath.startsWith('http')) {
      // Old way (Firebase Storage Links)
      return Image.network(
        imagePath,
        height: 150,
        width: double.infinity,
        fit: BoxFit.cover,
        loadingBuilder: (ctx, child, progress) {
          if (progress == null) return child;
          return Container(
              height: 150,
              color: Colors.grey[200],
              child: const Center(child: CircularProgressIndicator())
          );
        },
        errorBuilder: (ctx, error, stack) => const Center(child: Icon(Icons.broken_image, color: Colors.grey)),
      );
    } else {
      // New way (Base64 Text String)
      try {
        return Image.memory(
          base64Decode(imagePath),
          height: 150,
          width: double.infinity,
          fit: BoxFit.cover,
          errorBuilder: (ctx, error, stack) => const Center(child: Icon(Icons.broken_image, color: Colors.grey)),
        );
      } catch (e) {
        return const SizedBox(
            height: 150,
            child: Center(child: Text("Error loading image"))
        );
      }
    }
  }

  void _showFullImage(String imagePath) {
    showDialog(
      context: context,
      builder: (ctx) => Dialog(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            _buildImageWidget(imagePath), // Reuse the smart widget
            TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: const Text("Close")
            )
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final dbService = Provider.of<DatabaseService>(context, listen: false);
    Color color = _currentTransaction.isCredit ? Colors.green : Colors.red;
    String typeLabel = _currentTransaction.isCredit ? "You got" : "You gave";

    return Scaffold(
      backgroundColor: Colors.grey[100],
      appBar: AppBar(
        title: const Text("Entry Details"),
        backgroundColor: Colors.blue[900],
        actions: [
          IconButton(
            icon: const Icon(Icons.edit, color: Colors.white),
            onPressed: _navigateToEditPage,
          ),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          children: [
            Card(
              child: Padding(
                padding: const EdgeInsets.all(20.0),
                child: Column(
                  children: [
                    Text(widget.customerName, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                    const SizedBox(height: 10),
                    Text(
                        "₹ ${_currentTransaction.amount.toStringAsFixed(0)}",
                        style: TextStyle(fontSize: 32, fontWeight: FontWeight.bold, color: color)
                    ),
                    Text(typeLabel, style: const TextStyle(color: Colors.grey)),
                    const Divider(height: 30),

                    // Date Row
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text("Date"),
                        Text(DateFormat('dd MMM yyyy, hh:mm a').format(_currentTransaction.date)),
                      ],
                    ),
                    const SizedBox(height: 10),

                    // Bill No Row
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text("Bill/Ref"),
                        Text(_currentTransaction.billNumber.isEmpty ? "-" : _currentTransaction.billNumber),
                      ],
                    ),

                    // Details Row
                    if (_currentTransaction.details.isNotEmpty) ...[
                      const SizedBox(height: 10),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          const Text("Details"),
                          Expanded(child: Text(_currentTransaction.details, textAlign: TextAlign.end)),
                        ],
                      ),
                    ],

                    // --- DISPLAY PHOTO IF EXISTS ---
                    if (_currentTransaction.imagePath.isNotEmpty) ...[
                      const Divider(height: 30),
                      const Align(
                          alignment: Alignment.centerLeft,
                          child: Text("Attached Receipt:", style: TextStyle(fontWeight: FontWeight.bold))
                      ),
                      const SizedBox(height: 10),
                      GestureDetector(
                        onTap: () => _showFullImage(_currentTransaction.imagePath),
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(8),
                          child: _buildImageWidget(_currentTransaction.imagePath),
                        ),
                      ),
                    ]
                  ],
                ),
              ),
            ),

            const SizedBox(height: 30),

            // Delete Button
            SizedBox(
              width: double.infinity,
              child: OutlinedButton.icon(
                style: OutlinedButton.styleFrom(
                  side: const BorderSide(color: Colors.red),
                  padding: const EdgeInsets.symmetric(vertical: 16),
                ),
                icon: const Icon(Icons.delete, color: Colors.red),
                label: const Text("DELETE ENTRY", style: TextStyle(color: Colors.red, fontWeight: FontWeight.bold)),
                onPressed: () async {
                  bool? confirm = await showDialog(
                    context: context,
                    builder: (ctx) => AlertDialog(
                      title: const Text("Delete Entry?"),
                      content: const Text("This will revert the balance (if applicable)."),
                      actions: [
                        TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text("Cancel")),
                        TextButton(onPressed: () => Navigator.pop(ctx, true), child: const Text("Delete", style: TextStyle(color: Colors.red))),
                      ],
                    ),
                  );

                  if (confirm == true) {
                    await dbService.deleteTransaction(
                        _currentTransaction.id,
                        _currentTransaction.retailerId,
                        _currentTransaction.amount,
                        _currentTransaction.isCredit,
                        _currentTransaction.isCertified // Correctly passing 5th arg
                    );
                    if (context.mounted) Navigator.pop(context);
                  }
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ----------------------------------------
// 2. EDIT ENTRY SCREEN (With Camera)
// ----------------------------------------
class EditEntryScreen extends StatefulWidget {
  final TransactionModel transaction;
  const EditEntryScreen({super.key, required this.transaction});

  @override
  State<EditEntryScreen> createState() => _EditEntryScreenState();
}

class _EditEntryScreenState extends State<EditEntryScreen> {
  late TextEditingController amountCtrl;
  late TextEditingController detailsCtrl;
  late TextEditingController billCtrl;
  late DateTime selectedDate;

  File? _newImageFile;
  bool _isUploading = false;

  @override
  void initState() {
    super.initState();
    amountCtrl = TextEditingController(text: widget.transaction.amount.toStringAsFixed(0));
    detailsCtrl = TextEditingController(text: widget.transaction.details);
    billCtrl = TextEditingController(text: widget.transaction.billNumber);
    selectedDate = widget.transaction.date;
  }

  // --- CAMERA LOGIC (Compressed for Database Storage) ---
  Future<void> _pickImage() async {
    final picker = ImagePicker();
    // Quality 25 ensures the Base64 string is small enough for Firestore
    final pickedFile = await picker.pickImage(source: ImageSource.camera, imageQuality: 25);

    if (pickedFile != null) {
      setState(() {
        _newImageFile = File(pickedFile.path);
      });
    }
  }

  // Helper for Preview in Edit Screen
  Widget _buildPreviewImage() {
    if (_newImageFile != null) {
      // Show newly taken photo
      return Image.file(_newImageFile!, fit: BoxFit.cover);
    } else if (widget.transaction.imagePath.isNotEmpty) {
      // Show existing photo
      if (widget.transaction.imagePath.startsWith('http')) {
        return Image.network(widget.transaction.imagePath, fit: BoxFit.cover);
      } else {
        return Image.memory(base64Decode(widget.transaction.imagePath), fit: BoxFit.cover);
      }
    } else {
      // Show placeholder
      return const Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.camera_alt, size: 40, color: Colors.grey),
          Text("Tap to Take Photo", style: TextStyle(color: Colors.grey)),
        ],
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text("Edit Entry"),
        backgroundColor: Colors.blue[900],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            TextField(
              controller: amountCtrl,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(labelText: "Amount", border: OutlineInputBorder(), prefixIcon: Icon(Icons.currency_rupee)),
            ),
            const SizedBox(height: 16),
            TextField(
              controller: detailsCtrl,
              decoration: const InputDecoration(labelText: "Description", border: OutlineInputBorder(), prefixIcon: Icon(Icons.description)),
            ),
            const SizedBox(height: 16),
            TextField(
              controller: billCtrl,
              decoration: const InputDecoration(labelText: "Bill Number", border: OutlineInputBorder(), prefixIcon: Icon(Icons.receipt)),
            ),
            const SizedBox(height: 16),

            // Date Picker
            Card(
              elevation: 0,
              color: Colors.grey[100],
              shape: RoundedRectangleBorder(side: BorderSide(color: Colors.grey.shade300), borderRadius: BorderRadius.circular(4)),
              child: ListTile(
                leading: const Icon(Icons.calendar_today, color: Colors.blue),
                title: Text("Date: ${DateFormat('dd MMM yyyy').format(selectedDate)}"),
                trailing: const Text("CHANGE", style: TextStyle(color: Colors.blue, fontWeight: FontWeight.bold)),
                onTap: () async {
                  DateTime? picked = await showDatePicker(context: context, initialDate: selectedDate, firstDate: DateTime(2000), lastDate: DateTime(2100));
                  if (picked != null) setState(() => selectedDate = picked);
                },
              ),
            ),
            const SizedBox(height: 16),

            // --- CAMERA SECTION ---
            InkWell(
              onTap: _pickImage,
              child: Container(
                height: 150,
                width: double.infinity,
                decoration: BoxDecoration(
                  color: Colors.grey[200],
                  border: Border.all(color: Colors.grey.shade400, style: BorderStyle.solid),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(8),
                  child: _buildPreviewImage(),
                ),
              ),
            ),

            const SizedBox(height: 40),

            // Save Button
            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.blue[900],
                  padding: const EdgeInsets.symmetric(vertical: 16),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                ),
                onPressed: _isUploading ? null : () async {
                  if (amountCtrl.text.isEmpty) return;

                  setState(() => _isUploading = true);

                  try {
                    double newAmount = double.parse(amountCtrl.text);
                    String? uploadedImageString;

                    // 1. Process New Image (Convert to Base64)
                    if (_newImageFile != null) {
                      uploadedImageString = await Provider.of<DatabaseService>(context, listen: false)
                          .uploadImage(_newImageFile!); // Now returns Base64 String
                    }

                    // 2. Update Database
                    if (context.mounted) {
                      await Provider.of<DatabaseService>(context, listen: false).updateTransaction(
                        transactionId: widget.transaction.id,
                        retailerId: widget.transaction.retailerId,
                        oldAmount: widget.transaction.amount,
                        oldIsCredit: widget.transaction.isCredit,
                        newAmount: newAmount,
                        newDetails: detailsCtrl.text,
                        newBillNumber: billCtrl.text,
                        newDate: selectedDate,
                        newImagePath: uploadedImageString, // Pass new string (or null)
                      );

                      // 3. Prepare Updated Model
                      TransactionModel updatedTransaction = TransactionModel(
                        id: widget.transaction.id,
                        retailerId: widget.transaction.retailerId,
                        retailerName: widget.transaction.retailerName,
                        amount: newAmount,
                        isCredit: widget.transaction.isCredit,
                        isCertified: widget.transaction.isCertified,
                        details: detailsCtrl.text,
                        billNumber: billCtrl.text,
                        date: selectedDate,
                        // Use new string if available, else keep old one
                        imagePath: uploadedImageString ?? widget.transaction.imagePath,
                      );

                      Navigator.pop(context, updatedTransaction);
                    }
                  } catch (e) {
                    setState(() => _isUploading = false);
                    ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(content: Text("Error: $e"), backgroundColor: Colors.red)
                    );
                  }
                },
                child: _isUploading
                    ? const SizedBox(
                    height: 20, width: 20,
                    child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2)
                )
                    : const Text("SAVE CHANGES", style: TextStyle(fontSize: 16, color: Colors.white)),
              ),
            )
          ],
        ),
      ),
    );
  }
}