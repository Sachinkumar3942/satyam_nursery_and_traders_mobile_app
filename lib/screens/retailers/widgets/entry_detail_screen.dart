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
  final NumberFormat _currencyFormat = NumberFormat('#,##,###');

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
        height: 200,
        width: double.infinity,
        fit: BoxFit.cover,
        loadingBuilder: (ctx, child, progress) {
          if (progress == null) return child;
          return Container(
              height: 200,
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
          height: 200,
          width: double.infinity,
          fit: BoxFit.cover,
          errorBuilder: (ctx, error, stack) => const Center(child: Icon(Icons.broken_image, color: Colors.grey)),
        );
      } catch (e) {
        return const SizedBox(
            height: 200,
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
            _buildImageWidget(imagePath),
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
    final isDark = Theme.of(context).brightness == Brightness.dark;

    // Dynamic Colors based on Transaction Type
    Color amountColor = _currentTransaction.isCredit ? Colors.green : Colors.red;
    String typeLabel = _currentTransaction.isCredit ? "You Received" : "You Gave";
    IconData typeIcon = _currentTransaction.isCredit ? Icons.arrow_downward : Icons.arrow_upward;

    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      appBar: AppBar(
        title: const Text("Transaction Details"),
        backgroundColor: Theme.of(context).appBarTheme.backgroundColor,
        elevation: 0,
      ),
      body: Column(
        children: [
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(16.0),
              child: Column(
                children: [
                  // --- MAIN CARD ---
                  Card(
                    elevation: 4,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                    child: Padding(
                      padding: const EdgeInsets.all(24.0),
                      child: Column(
                        children: [
                          // 1. Customer Name
                          Text(widget.customerName,
                              style: const TextStyle(fontSize: 16, color: Colors.grey, fontWeight: FontWeight.w500)
                          ),
                          const SizedBox(height: 16),

                          // 2. Amount Big Display
                          Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(typeIcon, color: amountColor, size: 28),
                              const SizedBox(width: 8),
                              Text(
                                  "${_currencyFormat.format(_currentTransaction.amount)}"
                                ,
                                style: TextStyle(fontSize: 36, fontWeight: FontWeight.bold, color: amountColor),
                              ),
                            ],
                          ),
                          Text(typeLabel, style: TextStyle(color: amountColor, fontWeight: FontWeight.bold)),

                          const Divider(height: 40, thickness: 1),

                          // 3. Details Grid
                          _buildDetailRow(Icons.calendar_today, "Date", DateFormat('dd MMM yyyy, hh:mm a').format(_currentTransaction.date)),
                          const SizedBox(height: 16),
                          _buildDetailRow(Icons.receipt, "Bill No", _currentTransaction.billNumber.isEmpty ? "-" : _currentTransaction.billNumber),
                          const SizedBox(height: 16),
                          _buildDetailRow(Icons.description, "Note", _currentTransaction.details.isEmpty ? "-" : _currentTransaction.details),
                        ],
                      ),
                    ),
                  ),

                  const SizedBox(height: 20),

                  // --- ATTACHMENT SECTION ---
                  if (_currentTransaction.imagePath.isNotEmpty) ...[
                    const Align(
                      alignment: Alignment.centerLeft,
                      child: Padding(
                        padding: EdgeInsets.only(left: 8.0, bottom: 8.0),
                        child: Text("Attached Receipt", style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                      ),
                    ),
                    GestureDetector(
                      onTap: () => _showFullImage(_currentTransaction.imagePath),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(12),
                        child: Container(
                          decoration: BoxDecoration(
                            border: Border.all(color: Colors.grey.shade300),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: _buildImageWidget(_currentTransaction.imagePath),
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),

          // --- BOTTOM ACTION BUTTONS ---
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Theme.of(context).cardColor,
              boxShadow: [BoxShadow(color: Colors.black12, blurRadius: 10, offset: const Offset(0, -5))],
            ),
            child: Row(
              children: [
                // DELETE BUTTON
                Expanded(
                  child: OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                      side: const BorderSide(color: Colors.red),
                      padding: const EdgeInsets.symmetric(vertical: 16),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    ),
                    icon: const Icon(Icons.delete, color: Colors.red),
                    label: const Text("DELETE", style: TextStyle(color: Colors.red, fontWeight: FontWeight.bold)),
                    onPressed: () async {
                      bool? confirm = await showDialog(
                        context: context,
                        builder: (ctx) => AlertDialog(
                          title: const Text("Delete Entry?"),
                          content: const Text("This action cannot be undone. The balance will be reverted."),
                          actions: [
                            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text("Cancel")),
                            ElevatedButton(
                                style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
                                onPressed: () => Navigator.pop(ctx, true),
                                child: const Text("Delete", style: TextStyle(color: Colors.white))
                            ),
                          ],
                        ),
                      );

                      if (confirm == true) {
                        await dbService.deleteTransaction(
                            _currentTransaction.id,
                            _currentTransaction.retailerId,
                            _currentTransaction.amount,
                            _currentTransaction.isCredit,
                            _currentTransaction.isCertified
                        );
                        if (context.mounted) Navigator.pop(context);
                      }
                    },
                  ),
                ),

                const SizedBox(width: 16),

                // EDIT BUTTON
                Expanded(
                  child: ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.blue[900],
                      padding: const EdgeInsets.symmetric(vertical: 16),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    ),
                    icon: const Icon(Icons.edit, color: Colors.white),
                    label: const Text("EDIT ENTRY", style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
                    onPressed: _navigateToEditPage,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDetailRow(IconData icon, String label, String value) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 20, color: Colors.grey),
        const SizedBox(width: 12),
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(label, style: const TextStyle(fontSize: 12, color: Colors.grey)),
            const SizedBox(height: 2),
            SizedBox(
                width: 200,
                child: Text(value, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w500))
            ),
          ],
        )
      ],
    );
  }
}

// ----------------------------------------
// 2. EDIT ENTRY SCREEN (Unchanged Logic, just re-included)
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

  Future<void> _pickImage() async {
    final picker = ImagePicker();
    final pickedFile = await picker.pickImage(source: ImageSource.camera, imageQuality: 25);
    if (pickedFile != null) {
      setState(() {
        _newImageFile = File(pickedFile.path);
      });
    }
  }

  Widget _buildPreviewImage() {
    if (_newImageFile != null) {
      return Image.file(_newImageFile!, fit: BoxFit.cover);
    } else if (widget.transaction.imagePath.isNotEmpty) {
      if (widget.transaction.imagePath.startsWith('http')) {
        return Image.network(widget.transaction.imagePath, fit: BoxFit.cover);
      } else {
        return Image.memory(base64Decode(widget.transaction.imagePath), fit: BoxFit.cover);
      }
    } else {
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
      appBar: AppBar(title: const Text("Edit Entry"), backgroundColor: Colors.blue[900]),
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
            Card(
              elevation: 0, color: Colors.grey[100],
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
            InkWell(
              onTap: _pickImage,
              child: Container(
                height: 150, width: double.infinity,
                decoration: BoxDecoration(color: Colors.grey[200], border: Border.all(color: Colors.grey.shade400), borderRadius: BorderRadius.circular(8)),
                child: ClipRRect(borderRadius: BorderRadius.circular(8), child: _buildPreviewImage()),
              ),
            ),
            const SizedBox(height: 40),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                style: ElevatedButton.styleFrom(backgroundColor: Colors.blue[900], padding: const EdgeInsets.symmetric(vertical: 16), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8))),
                onPressed: _isUploading ? null : () async {
                  if (amountCtrl.text.isEmpty) return;
                  setState(() => _isUploading = true);
                  try {
                    double newAmount = double.parse(amountCtrl.text);
                    String? uploadedImageString;
                    if (_newImageFile != null) {
                      uploadedImageString = await Provider.of<DatabaseService>(context, listen: false).uploadImage(_newImageFile!);
                    }
                    if (context.mounted) {
                      await Provider.of<DatabaseService>(context, listen: false).updateTransaction(
                        transactionId: widget.transaction.id, retailerId: widget.transaction.retailerId,
                        oldAmount: widget.transaction.amount, oldIsCredit: widget.transaction.isCredit,
                        newAmount: newAmount, newDetails: detailsCtrl.text, newBillNumber: billCtrl.text, newDate: selectedDate,
                        newImagePath: uploadedImageString,
                      );
                      TransactionModel updatedTransaction = TransactionModel(
                        id: widget.transaction.id, retailerId: widget.transaction.retailerId, retailerName: widget.transaction.retailerName,
                        amount: newAmount, isCredit: widget.transaction.isCredit, isCertified: widget.transaction.isCertified,
                        details: detailsCtrl.text, billNumber: billCtrl.text, date: selectedDate,
                        imagePath: uploadedImageString ?? widget.transaction.imagePath,
                      );
                      Navigator.pop(context, updatedTransaction);
                    }
                  } catch (e) {
                    setState(() => _isUploading = false);
                    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text("Error: $e"), backgroundColor: Colors.red));
                  }
                },
                child: _isUploading ? const CircularProgressIndicator(color: Colors.white) : const Text("SAVE CHANGES", style: TextStyle(fontSize: 16, color: Colors.white)),
              ),
            )
          ],
        ),
      ),
    );
  }
}