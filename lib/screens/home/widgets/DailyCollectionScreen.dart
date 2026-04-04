import 'dart:convert';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';
import 'package:satyam_nursery_and_traders/services/ai_assistant_service.dart';
import 'package:satyam_nursery_and_traders/services/database_service.dart';
import 'package:satyam_nursery_and_traders/models/daily_collection_model.dart';
import 'package:intl/intl.dart';
import 'package:flutter_image_compress/flutter_image_compress.dart';

class DailyCollectionScreen extends StatefulWidget {
  const DailyCollectionScreen({super.key});

  @override
  State<DailyCollectionScreen> createState() => _DailyCollectionScreenState();
}

class _DailyCollectionScreenState extends State<DailyCollectionScreen> {
  Uint8List? _imageBytes;
  bool _isLoading = false;
  Map<String, dynamic>? _extractedData;
  final ImagePicker _picker = ImagePicker();

  Future<void> _pickAndProcessImage(ImageSource source) async {
    try {
      final XFile? image = await _picker.pickImage(source: source, imageQuality: 95);
      if (image == null) return;

      final bytes = await image.readAsBytes();

      setState(() {
        _imageBytes = bytes;
        _isLoading = true;
        _extractedData = null;
      });

      final result = await AIAssistantService.parseCollectionImage(bytes);

      setState(() {
        _extractedData = result;
        _isLoading = false;
      });
    } catch (e) {
      setState(() => _isLoading = false);
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text("Error: $e")));
    }
  }

  void _showSaveDialog() {
    final TextEditingController collectorController = TextEditingController();

    showDialog(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: const Text("Enter Collector Details"),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text("Who physically collected this cash?"),
                const SizedBox(height: 10),
                TextField(
                  controller: collectorController,
                  decoration: const InputDecoration(
                    labelText: "Collector Name",
                    border: OutlineInputBorder(),
                  ),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text("Cancel"),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(backgroundColor: Colors.green, foregroundColor: Colors.white),
              onPressed: () async {
                if (collectorController.text.trim().isEmpty) {
                  ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text("Please enter a collector name.")));
                  return;
                }
                Navigator.pop(context);
                await _saveToDatabase(collectorController.text.trim());
              },
              child: const Text("Save Data"),
            ),
          ],
        );
      },
    );
  }

  Future<void> _saveToDatabase(String collectorName) async {
    if (_extractedData == null || _imageBytes == null) return;
    setState(() => _isLoading = true);

    try {
      final db = Provider.of<DatabaseService>(context, listen: false);

      print("🗜️ Compressing image...");
      Uint8List compressedBytes = await FlutterImageCompress.compressWithList(
        _imageBytes!,
        minWidth: 800,
        minHeight: 800,
        quality: 40,
      );

      String safeBase64Image = base64Encode(compressedBytes);

      // --- FIX: Safely parse the approver array into a string ---
      String parsedApprovers = "Unknown";
      if (_extractedData!['approverNames'] != null) {
        parsedApprovers = (_extractedData!['approverNames'] as List<dynamic>).join(', ');
      }

      await db.addDailyCollection(
        date: DateTime.now(),
        collectorName: collectorName,
        approverName: parsedApprovers,
        totalAmount: (_extractedData!['totalAmount'] as num).toDouble(),
        // --- FIX: Map to 'entries' instead of 'collections' ---
        details: _extractedData!['entries'] ?? [],
        imageBase64: safeBase64Image,
      );

      setState(() {
        _imageBytes = null;
        _extractedData = null;
        _isLoading = false;
      });

      if(mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text("✅ Collection Saved Successfully!")));
      }
    } catch (e) {
      setState(() => _isLoading = false);
      print("Save Error: $e");
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text("Failed to save: $e")));
    }
  }

  void _showFullImage(String base64String) {
    showDialog(
      context: context,
      builder: (_) => Dialog(
        backgroundColor: Colors.transparent,
        insetPadding: const EdgeInsets.all(10),
        child: Stack(
          alignment: Alignment.center,
          children: [
            InteractiveViewer(
              panEnabled: true,
              boundaryMargin: const EdgeInsets.all(20),
              minScale: 1,
              maxScale: 4,
              child: Image.memory(base64Decode(base64String), fit: BoxFit.contain),
            ),
            Positioned(
              top: 10,
              right: 10,
              child: IconButton(
                icon: const Icon(Icons.close, color: Colors.white, size: 30),
                onPressed: () => Navigator.pop(context),
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _showDeleteConfirmation(DailyCollectionModel data, DatabaseService db) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text("Delete Record"),
        content: const Text("Are you sure you want to completely delete this collection record? This cannot be undone."),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text("Cancel")),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: Colors.red, foregroundColor: Colors.white),
            onPressed: () async {
              Navigator.pop(context);
              await db.deleteDailyCollection(data.id);
              if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text("Record deleted.")));
            },
            child: const Text("Delete Everything"),
          ),
        ],
      ),
    );
  }

  void _showCollectionDetails(DailyCollectionModel data) {
    showDialog(
        context: context,
        builder: (context) {
          return AlertDialog(
            title: const Text("Collection Details"),
            content: SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text("Collector: ${data.collectorName}", style: const TextStyle(fontWeight: FontWeight.bold)),
                  Text("Approver: ${data.approverName}", style: const TextStyle(fontWeight: FontWeight.bold)),
                  Text("Date: ${DateFormat('dd MMM yyyy, hh:mm a').format(data.date)}", style: const TextStyle(color: Colors.grey)),
                  const Divider(thickness: 2),
                  const SizedBox(height: 5),
                  if (data.details.isEmpty) const Text("No bills extracted."),
                  ...data.details.map((item) {
                    // --- FIX: Handle both new and old DB keys ---
                    String shop = item['shopName'] ?? 'Unknown Shop';
                    String bill = item['billNo'] ?? item['billNumber'] ?? 'N/A';

                    return Padding(
                      padding: const EdgeInsets.symmetric(vertical: 6),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(shop, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
                                Text("Bill: $bill", style: TextStyle(fontSize: 12, color: Colors.grey[600])),
                              ],
                            ),
                          ),
                          Text("₹${item['amount'] ?? 0}", style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: Colors.green)),
                        ],
                      ),
                    );
                  }),
                  const SizedBox(height: 10),
                  const Divider(thickness: 2),
                  Align(
                    alignment: Alignment.centerRight,
                    child: Text("Total: ₹${data.totalAmount.toStringAsFixed(0)}", style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 18, color: Colors.blue)),
                  )
                ],
              ),
            ),
            actions: [
              TextButton(onPressed: () => Navigator.pop(context), child: const Text("Close")),
            ],
          );
        }
    );
  }

  void _showEditDataDialog(DailyCollectionModel data, DatabaseService db) {
    DateTime selectedDate = data.date;
    List<Map<String, dynamic>> editedDetails = List<Map<String, dynamic>>.from(
        data.details.map((item) => Map<String, dynamic>.from(item))
    );

    List<TextEditingController> shopControllers = [];
    List<TextEditingController> billControllers = [];
    List<TextEditingController> amountControllers = [];

    for (var item in editedDetails) {
      shopControllers.add(TextEditingController(text: item['shopName']?.toString() ?? ''));
      billControllers.add(TextEditingController(text: (item['billNo'] ?? item['billNumber'])?.toString() ?? ''));
      amountControllers.add(TextEditingController(text: item['amount']?.toString() ?? '0'));
    }

    showDialog(
        context: context,
        builder: (context) {
          return StatefulBuilder(
              builder: (context, setDialogState) {
                double liveTotal = 0;
                for (var ctrl in amountControllers) {
                  liveTotal += double.tryParse(ctrl.text.trim()) ?? 0;
                }

                return AlertDialog(
                  title: const Text("Edit Transaction"),
                  content: SizedBox(
                    width: double.maxFinite, // Fixes width constraint issues with rows
                    child: SingleChildScrollView(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          ListTile(
                            contentPadding: EdgeInsets.zero,
                            title: Text("Date: ${DateFormat('dd MMM yyyy').format(selectedDate)}"),
                            trailing: const Icon(Icons.calendar_today, color: Colors.blue),
                            onTap: () async {
                              DateTime? picked = await showDatePicker(
                                context: context,
                                initialDate: selectedDate,
                                firstDate: DateTime(2020),
                                lastDate: DateTime(2100),
                              );
                              if (picked != null) setDialogState(() => selectedDate = picked);
                            },
                          ),
                          const Divider(),
                          const Text("Extracted Data", style: TextStyle(fontWeight: FontWeight.bold)),
                          const SizedBox(height: 10),

                          ...List.generate(editedDetails.length, (index) {
                            return Padding(
                              padding: const EdgeInsets.only(bottom: 12.0),
                              child: Row(
                                children: [
                                  Expanded(
                                    flex: 3,
                                    child: Column(
                                      children: [
                                        TextField(
                                          controller: shopControllers[index],
                                          decoration: const InputDecoration(labelText: "Shop Name", isDense: true),
                                        ),
                                        const SizedBox(height: 4),
                                        Row(
                                          children: [
                                            Expanded(
                                              child: TextField(
                                                controller: billControllers[index],
                                                decoration: const InputDecoration(labelText: "Bill No", isDense: true),
                                              ),
                                            ),
                                            const SizedBox(width: 8),
                                            Expanded(
                                              child: TextField(
                                                controller: amountControllers[index],
                                                keyboardType: TextInputType.number,
                                                decoration: const InputDecoration(labelText: "Amount", isDense: true),
                                                onChanged: (val) => setDialogState((){}),
                                              ),
                                            ),
                                          ],
                                        )
                                      ],
                                    ),
                                  ),
                                  IconButton(
                                      icon: const Icon(Icons.remove_circle, color: Colors.red),
                                      onPressed: () {
                                        setDialogState(() {
                                          editedDetails.removeAt(index);
                                          shopControllers.removeAt(index);
                                          billControllers.removeAt(index);
                                          amountControllers.removeAt(index);
                                        });
                                      }
                                  )
                                ],
                              ),
                            );
                          }),

                          TextButton.icon(
                            onPressed: () {
                              setDialogState(() {
                                editedDetails.add({'shopName': '', 'billNo': '', 'amount': 0});
                                shopControllers.add(TextEditingController());
                                billControllers.add(TextEditingController());
                                amountControllers.add(TextEditingController(text: '0'));
                              });
                            },
                            icon: const Icon(Icons.add),
                            label: const Text("Add Row"),
                          ),
                          const Divider(),
                          Align(
                            alignment: Alignment.centerRight,
                            child: Text("New Total: ₹${liveTotal.toStringAsFixed(0)}", style: const TextStyle(fontWeight: FontWeight.bold, color: Colors.green)),
                          )
                        ],
                      ),
                    ),
                  ),
                  actions: [
                    TextButton(onPressed: () => Navigator.pop(context), child: const Text("Cancel")),
                    ElevatedButton(
                      style: ElevatedButton.styleFrom(backgroundColor: Colors.blue, foregroundColor: Colors.white),
                      onPressed: () async {
                        List<Map<String, dynamic>> finalDetails = [];
                        double finalTotal = 0;
                        for(int i=0; i<editedDetails.length; i++) {
                          String shop = shopControllers[i].text.trim();
                          String bill = billControllers[i].text.trim();
                          double amt = double.tryParse(amountControllers[i].text.trim()) ?? 0;

                          if (shop.isNotEmpty || bill.isNotEmpty || amt > 0) {
                            finalDetails.add({'shopName': shop, 'billNo': bill, 'amount': amt});
                            finalTotal += amt;
                          }
                        }

                        await db.updateDailyCollection(
                            id: data.id,
                            newDate: selectedDate,
                            newDetails: finalDetails,
                            newTotalAmount: finalTotal
                        );

                        Navigator.pop(context);
                        if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text("Record updated successfully!")));
                      },
                      child: const Text("Save Updates"),
                    )
                  ],
                );
              }
          );
        }
    );
  }

  @override
  Widget build(BuildContext context) {
    bool isDark = Theme.of(context).brightness == Brightness.dark;
    final db = Provider.of<DatabaseService>(context, listen: false);

    return Scaffold(
      appBar: AppBar(
        title: const Text("Daily Collections"),
        backgroundColor: isDark ? Colors.grey[900] : Colors.blue[900],
        foregroundColor: Colors.white,
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(
              height: 200,
              decoration: BoxDecoration(
                color: isDark ? Colors.grey[800] : Colors.grey[200],
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: Colors.grey),
              ),
              child: _imageBytes != null
                  ? ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: Image.memory(_imageBytes!, fit: BoxFit.cover),
              )
                  : const Center(
                child: Text("No image selected.\nUpload a collection list.", textAlign: TextAlign.center),
              ),
            ),
            const SizedBox(height: 15),

            Row(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: [
                ElevatedButton.icon(
                  onPressed: _isLoading ? null : () => _pickAndProcessImage(ImageSource.camera),
                  icon: const Icon(Icons.camera_alt),
                  label: const Text("Camera"),
                ),
                ElevatedButton.icon(
                  onPressed: _isLoading ? null : () => _pickAndProcessImage(ImageSource.gallery),
                  icon: const Icon(Icons.photo_library),
                  label: const Text("Gallery"),
                ),
              ],
            ),
            const SizedBox(height: 20),

            if (_isLoading)
              const Center(child: CircularProgressIndicator()),

            if (!_isLoading && _extractedData != null)
              Card(
                elevation: 4,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text("📝 AI Extraction", style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                      const Divider(),

                      // --- FIX: Format the array of approvers ---
                      _buildDetailRow("Approver:", (_extractedData!['approverNames'] as List<dynamic>?)?.join(', ') ?? "Unknown"),
                      const SizedBox(height: 8),

                      // --- FIX: Map the 'entries' array correctly ---
                      if (_extractedData!['entries'] != null)
                        ...(_extractedData!['entries'] as List<dynamic>).map((item) {
                          String shop = item['shopName']?.toString() ?? "Unknown Shop";
                          String bill = item['billNo'] != null ? "Bill: ${item['billNo']}" : "No Bill";
                          String amt = item['amount'] != null ? "₹${item['amount']}" : "₹0";

                          return Padding(
                            padding: const EdgeInsets.only(bottom: 8.0),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(shop, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
                                      Text(bill, style: TextStyle(fontSize: 12, color: Colors.grey[600])),
                                    ],
                                  ),
                                ),
                                Text(amt, style: const TextStyle(fontWeight: FontWeight.bold, color: Colors.green, fontSize: 16)),
                              ],
                            ),
                          );
                        }),

                      const Divider(thickness: 2),
                      _buildDetailRow("Total Collected:", "₹${_extractedData!['totalAmount'] ?? 0}", isHighlight: true),

                      const SizedBox(height: 20),
                      SizedBox(
                        width: double.infinity,
                        child: ElevatedButton(
                          style: ElevatedButton.styleFrom(backgroundColor: Colors.green, foregroundColor: Colors.white),
                          onPressed: _showSaveDialog,
                          child: const Text("Approve & Save All"),
                        ),
                      )
                    ],
                  ),
                ),
              ),

            const SizedBox(height: 30),
            const Divider(thickness: 2),
            const SizedBox(height: 10),
            const Text("📋 Past Collections", style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
            const SizedBox(height: 10),

            StreamBuilder<List<DailyCollectionModel>>(
              stream: db.getDailyCollections(),
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting) return const Center(child: CircularProgressIndicator());
                if (!snapshot.hasData || snapshot.data!.isEmpty) return const Center(child: Text("No daily collections yet."));

                final collections = snapshot.data!;

                return ListView.builder(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  itemCount: collections.length,
                  itemBuilder: (context, index) {
                    final data = collections[index];
                    bool hasImage = data.imageBase64.isNotEmpty;

                    return Card(
                      margin: const EdgeInsets.symmetric(vertical: 8),
                      child: Padding(
                        padding: const EdgeInsets.all(12.0),
                        child: Row(
                          children: [
                            GestureDetector(
                              onTap: hasImage ? () => _showFullImage(data.imageBase64) : null,
                              child: CircleAvatar(
                                radius: 24,
                                backgroundColor: Colors.blue[100],
                                backgroundImage: hasImage ? MemoryImage(base64Decode(data.imageBase64)) : null,
                                child: !hasImage ? const Icon(Icons.receipt_long, color: Colors.blue) : null,
                              ),
                            ),
                            const SizedBox(width: 12),

                            Expanded(
                              flex: 5,
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text("Total: ₹${data.totalAmount.toStringAsFixed(0)}", style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                                  const SizedBox(height: 4),
                                  Text(
                                    "${DateFormat('dd MMM yyyy').format(data.date)} | By: ${data.collectorName}",
                                    style: TextStyle(color: Colors.grey[600], fontSize: 12),
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ],
                              ),
                            ),

                            Expanded(
                              flex: 4,
                              child: Row(
                                mainAxisAlignment: MainAxisAlignment.end,
                                children: [
                                  Flexible(
                                    child: IconButton(
                                      padding: EdgeInsets.zero,
                                      constraints: const BoxConstraints(),
                                      icon: const Icon(Icons.info_outline, color: Colors.blue, size: 24),
                                      onPressed: () => _showCollectionDetails(data),
                                    ),
                                  ),
                                  const SizedBox(width: 12),
                                  Flexible(
                                    child: IconButton(
                                      padding: EdgeInsets.zero,
                                      constraints: const BoxConstraints(),
                                      icon: const Icon(Icons.edit, color: Colors.orange, size: 24),
                                      onPressed: () => _showEditDataDialog(data, db),
                                    ),
                                  ),
                                  const SizedBox(width: 12),
                                  Flexible(
                                    child: IconButton(
                                      padding: EdgeInsets.zero,
                                      constraints: const BoxConstraints(),
                                      icon: const Icon(Icons.delete, color: Colors.red, size: 24),
                                      onPressed: () => _showDeleteConfirmation(data, db),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                );
              },
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildDetailRow(String label, String value, {bool isHighlight = false}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Expanded(child: Text(label, style: TextStyle(fontSize: isHighlight ? 18 : 14, fontWeight: isHighlight ? FontWeight.bold : FontWeight.normal, color: isHighlight ? null : Colors.grey[600]), overflow: TextOverflow.ellipsis)),
          Text(value, style: TextStyle(fontSize: isHighlight ? 20 : 16, fontWeight: isHighlight ? FontWeight.bold : FontWeight.w600, color: isHighlight ? Colors.green : null)),
        ],
      ),
    );
  }
}