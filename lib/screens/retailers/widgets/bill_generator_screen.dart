import 'dart:convert';    // Needed for base64Encode
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'dart:io';
import 'dart:typed_data';import 'package:flutter_image_compress/flutter_image_compress.dart';
import 'package:whatsapp_share2/whatsapp_share2.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import 'package:printing/printing.dart';
import 'package:provider/provider.dart';
import 'package:satyam_nursery_and_traders/screens/retailers/widgets/item_search_screen.dart';
import 'package:satyam_nursery_and_traders/models/retailer_model.dart';
import 'package:satyam_nursery_and_traders/services/database_service.dart';
import 'dart:async';
import 'package:satyam_nursery_and_traders/models/item_model.dart';
import 'package:satyam_nursery_and_traders/providers/invoice_settings_provider.dart';
import 'package:satyam_nursery_and_traders/services/pdf_generator_service.dart';


class BillGeneratorScreen extends StatefulWidget {
  final RetailerModel retailer;
  const BillGeneratorScreen({super.key, required this.retailer});

  @override
  State<BillGeneratorScreen> createState() => _BillGeneratorScreenState();
}

class _BillGeneratorScreenState extends State<BillGeneratorScreen> {
  // Controllers
  final _billNoCtrl = TextEditingController();
  final _nameCtrl = TextEditingController();
  final _phoneCtrl = TextEditingController();
  final _addressCtrl = TextEditingController();
  final _paidCtrl = TextEditingController(text: "0");

  // --- CHARGES & DISCOUNT ---
  final _extraChargesCtrl = TextEditingController(text: "0");
  final _discountCtrl = TextEditingController(text: "0");
  List<ItemModel> _availableItems = []; // Stores items fetched from DB
  StreamSubscription? _itemsSub;        // Listens to changes in DB

  DateTime _selectedDate = DateTime.now();

  // Shop Details
  String _shopName = "Loading...";
  String _shopAddress = "";
  String _shopPhone = "";

  // Items
  List<Map<String, dynamic>> _items = [];

  bool _isProcessing = false;
  String? _savedBillNumber;
  String? _transactionDocId;
  double _previousDueAmount = 0.0;

  @override
  void initState() {
    super.initState();
    _fetchShopDetails();
    _fetchInventory();
    _billNoCtrl.text = "Loading...";
    _nameCtrl.text = widget.retailer.name;
    _phoneCtrl.text = widget.retailer.phone;
    _addressCtrl.text = widget.retailer.address;
    _addItemRow();
  }

  @override
  void dispose() {
    _itemsSub?.cancel();
    // Dispose focus nodes for all rows
    for (var item in _items) {
      item['name'].dispose();
      item['qty'].dispose();
      item['rate'].dispose();
      if (item['focusNode'] != null) item['focusNode'].dispose();
    }
    super.dispose();
  }

  // --- ADD THIS FUNCTION (To fetch data) ---
  void _fetchInventory() {
    final db = Provider.of<DatabaseService>(context, listen: false);
    _itemsSub = db.getItems().listen((items) {
      if (mounted) setState(() => _availableItems = items);
    });
  }

  Future<void> _fetchShopDetails() async {
    final db = Provider.of<DatabaseService>(context, listen: false);
    try {
      DocumentSnapshot snap = await db.getShopProfile().first;
      if (snap.exists && snap.data() != null) {
        Map<String, dynamic> data = snap.data() as Map<String, dynamic>;
        int lastSeq = data['lastBillNumber'] ?? 0;
        String nextBillLabel = _formatBillNumber(lastSeq);

        setState(() {
          _shopName = data['ownerName'] ?? "My Shop";
          _shopAddress = data['shopAddress'] ?? "India";
          _shopPhone = data['shopPhone'] ?? "";
          _billNoCtrl.text = nextBillLabel;
        });
      }
    } catch (e) {
      setState(() {
        _shopName = "Satyam Nursery";
        _billNoCtrl.text = "A - 0001";
      });
    }
  }

  String _formatBillNumber(int sequence) {
    int letterIndex = sequence ~/ 9999;
    int number = (sequence % 9999) + 1;
    String letter = String.fromCharCode(65 + letterIndex);
    String numberStr = number.toString().padLeft(4, '0');
    return "$letter - $numberStr";
  }

  void _addItemRow() {
    setState(() {
      _items.add({
        'name': TextEditingController(),
        'qty': TextEditingController(text: "1"),
        'rate': TextEditingController(text: "0"),
        'amount': 0.0,
        'focusNode': FocusNode(),
      });
    });
  }

  void _calculateRowTotal(int index) {
    double qty = double.tryParse(_items[index]['qty'].text) ?? 0;
    double rate = double.tryParse(_items[index]['rate'].text) ?? 0;
    setState(() {
      _items[index]['amount'] = qty * rate;
    });
  }

  double get _subTotal => _items.fold(0, (sum, item) => sum + (item['amount'] as double));

  double get _grandTotal {
    double extra = double.tryParse(_extraChargesCtrl.text) ?? 0;
    double disc = double.tryParse(_discountCtrl.text) ?? 0;
    return _subTotal + extra - disc;
  }



  // ==========================================
  // CORE SAVE LOGIC (UPDATED FOR UPSERT)
  // ==========================================
  Future<bool> _saveTransactionCore() async {
    if (_items.every((i) => i['name'].text.isEmpty)) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text("Please add at least one item.")));
      return false;
    }

    setState(() => _isProcessing = true);
    final db = Provider.of<DatabaseService>(context, listen: false);
    final invSettings = Provider.of<InvoiceSettingsProvider>(context, listen: false);

    try {
      // Only generate a new bill number if one doesn't exist yet
      _savedBillNumber ??= await _generateNextBillNumber(db.shopId);
      setState(() { _billNoCtrl.text = _savedBillNumber!; });

      double total = _grandTotal;
      double paid = double.tryParse(_paidCtrl.text) ?? 0;
      double due = total - paid;

      // Save unknown items to inventory
      for (var item in _items) {
        if (item['name'].text.isNotEmpty) {
          String itemName = item['name'].text.trim();
          if (!_availableItems.any((dbItem) => dbItem.name.toLowerCase() == itemName.toLowerCase())) {
            double savedRate = double.tryParse(item['rate'].text) ?? 0.0;
            db.addItem(name: itemName, salesPrice: savedRate, purchasePrice: savedRate, stock: 0, unit: 'PCS');
          }
        }
      }

      // Generate 1-copy PDF just to get the base64 Thumbnail for DB
      final pdfDoc = await PdfGeneratorService.generateInvoice(
          settings: invSettings, shopName: _shopName, shopAddress: _shopAddress, shopPhone: _shopPhone,
          billNo: _savedBillNumber!, customerName: _nameCtrl.text, customerPhone: _phoneCtrl.text, customerAddress: _addressCtrl.text,
          date: _selectedDate, items: _items, subTotal: _subTotal, extraCharges: (double.tryParse(_extraChargesCtrl.text) ?? 0),
          discount: (double.tryParse(_discountCtrl.text) ?? 0), grandTotal: total, paid: paid, due: due,
          previousBalance: widget.retailer.balance, copiesPerPage: 1
      );

      String? base64Image;
      try {
        await for (var page in Printing.raster(await pdfDoc.save(), pages: [0], dpi: 72)) {
          base64Image = base64Encode(await page.toPng());
          break;
        }
      } catch (e) { print("Error generating thumbnail"); }

      // --- UPSERT LOGIC (CREATE OR UPDATE) ---
      if (due != 0 || paid != 0) {
        String itemSummary = _items.where((i) => i['name'].text.isNotEmpty).map((i) => "${i['name'].text} x${i['qty'].text}").join(", ");
        String details = "Bill #${_savedBillNumber!}: $itemSummary";

        if (_transactionDocId == null) {
          // 1. CREATE NEW TRANSACTION
          // Note: db.addTransaction must be updated to return the generated Document ID (String)
          _transactionDocId = await db.addTransaction(
            retailerId: widget.retailer.id, retailerName: _nameCtrl.text, amount: due.abs(),
            isCredit: due < 0, details: details, billNumber: _savedBillNumber!, customDate: _selectedDate,
            imagePath: "", isCertified: true,
          );
          _previousDueAmount = due; // Remember this for future edits

        } else {
          // 2. UPDATE EXISTING TRANSACTION
          await db.updateBillTransaction(
            transactionId: _transactionDocId!,
            retailerId: widget.retailer.id,
            oldDueAmount: _previousDueAmount, // Used to revert the old balance
            newDueAmount: due,                // Used to apply the new balance
            amount: due.abs(),
            isCredit: due < 0,
            details: details,
            imagePath: "",
          );
          _previousDueAmount = due; // Update our tracker to the newest amount
        }
      }

      setState(() => _isProcessing = false);
      return true;
    } catch (e) {
      setState(() => _isProcessing = false);
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text("Error: $e")));
      return false;
    }
  }

  // ==========================================
  // BUTTON ACTIONS
  // ==========================================

  void _onSaveClicked() async {
    bool success = await _saveTransactionCore();
    if (success) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text("Transaction Saved Successfully!")));
  }

  // --- NEW HEAVY COMPRESSION FUNCTION ---
  Future<String?> compressAndEncodeImage(File originalFile) async {
    print("🗜️ Starting heavy compression...");

    try {
      // 1. Compress the image natively
      final Uint8List? compressedBytes = await FlutterImageCompress.compressWithFile(
        originalFile.absolute.path,
        minWidth: 800, // Shrinks a 4K phone photo down to 800 pixels wide
        minHeight: 800,
        quality: 40,   // Drops the JPEG quality to 40% (plenty readable for receipts)
      );

      if (compressedBytes != null) {
        // 2. Check the new size before encoding
        double sizeInKB = compressedBytes.lengthInBytes / 1024;
        print("✅ Compressed Size: ${sizeInKB.toStringAsFixed(2)} KB");

        // 3. Convert to Base64
        String base64String = base64Encode(compressedBytes);
        return base64String;
      }
    } catch (e) {
      print("🚨 Compression Error: $e");
    }
    return null;
  }

  void _onPrintClicked() async {
    bool saved = await _saveTransactionCore();
    if (!saved) return;

    final invSettings = Provider.of<InvoiceSettingsProvider>(context, listen: false);

    // If it's a regular printer, ask for copies. Thermal printers usually just print 1 long strip.
    int copies = 1;
    if (!invSettings.isThermalPrinter) {
      copies = await showDialog<int>(
          context: context,
          builder: (ctx) => AlertDialog(
            title: const Text("Copies per Page"),
            content: const Text("How many bills should fit on 1 sheet?"),
            actions: [
              TextButton(onPressed: () => Navigator.pop(ctx, 1), child: const Text("1 Copy")),
              TextButton(onPressed: () => Navigator.pop(ctx, 2), child: const Text("2 Copies")),
            ],
          )
      ) ?? 1;
    }

    setState(() => _isProcessing = true);
    final pdfDoc = await PdfGeneratorService.generateInvoice(
      settings: invSettings, shopName: _shopName, shopAddress: _shopAddress, shopPhone: _shopPhone,
      billNo: _savedBillNumber!, customerName: _nameCtrl.text, customerPhone: _phoneCtrl.text, customerAddress: _addressCtrl.text,
      date: _selectedDate, items: _items, subTotal: _subTotal, extraCharges: (double.tryParse(_extraChargesCtrl.text) ?? 0),
      discount: (double.tryParse(_discountCtrl.text) ?? 0), grandTotal: _grandTotal, paid: (double.tryParse(_paidCtrl.text) ?? 0),
      due: _grandTotal - (double.tryParse(_paidCtrl.text) ?? 0), previousBalance: widget.retailer.balance,
      copiesPerPage: copies, // Use requested copies
    );
    setState(() => _isProcessing = false);

    await Printing.layoutPdf(onLayout: (format) => pdfDoc.save(), name: 'Bill_$_savedBillNumber.pdf');
  }

  void _onShareClicked() async {
    bool saved = await _saveTransactionCore();
    if (!saved) return;

    setState(() => _isProcessing = true);
    final invSettings = Provider.of<InvoiceSettingsProvider>(context, listen: false);
    final pdfDoc = await PdfGeneratorService.generateInvoice(
        settings: invSettings, shopName: _shopName, shopAddress: _shopAddress, shopPhone: _shopPhone,
        billNo: _savedBillNumber!, customerName: _nameCtrl.text, customerPhone: _phoneCtrl.text, customerAddress: _addressCtrl.text,
        date: _selectedDate, items: _items, subTotal: _subTotal, extraCharges: (double.tryParse(_extraChargesCtrl.text) ?? 0),
        discount: (double.tryParse(_discountCtrl.text) ?? 0), grandTotal: _grandTotal, paid: (double.tryParse(_paidCtrl.text) ?? 0),
        due: _grandTotal - (double.tryParse(_paidCtrl.text) ?? 0), previousBalance: widget.retailer.balance, copiesPerPage: 1
    );

    // Save PDF locally
    final bytes = await pdfDoc.save();
    final dir = await getApplicationDocumentsDirectory();
    final file = File('${dir.path}/Invoice_$_savedBillNumber.pdf');
    await file.writeAsBytes(bytes);

    setState(() => _isProcessing = false);

    // 1. Clean the phone number (strip everything except numbers)
    String phone = widget.retailer.phone.replaceAll(RegExp(r'[^0-9]'), '');

    // 2. Ensure it has the Indian country code (91)
    if (phone.length == 10) {
      phone = '91$phone';
    } else if (phone.length > 10 && phone.startsWith('0')) {
      phone = '91${phone.substring(1)}';
    }

    try {
      // 3. Directly target the WhatsApp chat!
      print("Attempting to share directly to WhatsApp number: $phone");
      await WhatsappShare.shareFile(
        text: 'Hello ${_nameCtrl.text},\n\nHere is your invoice from $_shopName for ₹${_grandTotal.toStringAsFixed(0)}. Thank you for your business!',
        phone: phone,
        filePath: [file.path],
      );
    } catch (e) {
      print("Direct WhatsApp Share Failed: $e");
      // 4. Safe Fallback if WhatsApp isn't installed
      await Share.shareXFiles([XFile(file.path)], text: 'Here is your invoice from $_shopName.');
    }
  }

  Future<void> _openItemSearchPage(int rowIndex) async {
    // Navigate to the new page and wait for the result
    final result = await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => ItemSearchScreen(availableItems: _availableItems),
      ),
    );

    // If the user selected an item (didn't just press the back button)
    if (result != null) {
      setState(() {
        _items[rowIndex]['name'].text = result['name'];
        _items[rowIndex]['rate'].text = result['rate'].toStringAsFixed(0);
        _calculateRowTotal(rowIndex);
      });
    }
  }

  // --- PDF GENERATION HELPERS ---


  Future<String> _generateNextBillNumber(String shopId) async {
    final docRef = FirebaseFirestore.instance.collection('shops').doc(shopId);
    return await FirebaseFirestore.instance.runTransaction((transaction) async {
      final snapshot = await transaction.get(docRef);
      if (!snapshot.exists) throw Exception("Shop profile not found!");
      int currentSeq = snapshot.data()?['lastBillNumber'] ?? 0;
      int nextSeq = currentSeq + 1;
      transaction.update(docRef, {'lastBillNumber': nextSeq});
      return _formatBillNumber(currentSeq);
    });
  }

  Widget _buildSummaryRowUI(String label, double val, {bool isBold = false, Color color = Colors.black}) {
    return Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
      Text(label, style: TextStyle(fontSize: 16, fontWeight: isBold ? FontWeight.bold : FontWeight.normal)),
      Text("₹ ${val.toStringAsFixed(0)}", style: TextStyle(fontSize: 16, fontWeight: isBold ? FontWeight.bold : FontWeight.normal, color: color)),
    ]);
  }

  Widget _buildSmallInput(TextEditingController c) {
    return TextField(
        controller: c,
        keyboardType: TextInputType.number,
        textAlign: TextAlign.right,
        style: const TextStyle(fontSize: 14, fontWeight: FontWeight.bold),
        decoration: const InputDecoration(contentPadding: EdgeInsets.symmetric(horizontal: 10, vertical: 0), border: OutlineInputBorder(), filled: true, fillColor: Colors.white),
        onChanged: (v)=>setState((){})
    );
  }

  Widget _buildTxt(TextEditingController c, String hint, {bool isNum = false, Function(String)? onChanged, IconData? icon, bool readOnly = false}) {
    return TextField(
      controller: c,
      keyboardType: isNum ? TextInputType.number : TextInputType.text,
      onChanged: onChanged,
      readOnly: readOnly,
      style: const TextStyle(fontSize: 13),
      decoration: InputDecoration(
        labelText: hint,
        isDense: true,
        prefixIcon: icon != null ? Icon(icon, size: 18, color: Colors.grey) : null,
        contentPadding: const EdgeInsets.all(12),
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(8), borderSide: BorderSide(color: Colors.grey.shade300)),
        fillColor: readOnly ? Colors.grey[200] : Colors.white,
        filled: true,
      ),
    );
  }

  Widget _datePicker() {
    return InkWell(
      onTap: () async {
        DateTime? p = await showDatePicker(context: context, initialDate: _selectedDate, firstDate: DateTime(2000), lastDate: DateTime(2100));
        if (p != null) setState(() => _selectedDate = p);
      },
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
        decoration: BoxDecoration(border: Border.all(color: Colors.grey.shade300), borderRadius: BorderRadius.circular(8), color: Colors.white),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Expanded(flex:10,child:Text(DateFormat('dd/MM/yyyy').format(_selectedDate), style: const TextStyle(fontSize: 14))),
            Expanded(flex: 1, child: Icon(Icons.calendar_today, size: 16, color: Colors.grey),)
          ],
        ),
      ),
    );
  }

  // UI Build Method
  @override
  Widget build(BuildContext context) {
    final invSettings = Provider.of<InvoiceSettingsProvider>(context);
    return Scaffold(
      backgroundColor: Colors.grey[50],
      appBar: AppBar(
        title: const Text("Bill Generator", style: TextStyle(color: Colors.white)),
        backgroundColor: Colors.blue[900],
        iconTheme: const IconThemeData(color: Colors.white),
        actions: [
          Row(
            children: [
              Text(invSettings.isThermalPrinter ? "POS (50mm)" : "A4 Print", style: const TextStyle(color: Colors.white, fontSize: 12)),
              Switch(
                value: invSettings.isThermalPrinter,
                activeTrackColor: Colors.blue[200],
                activeColor: Colors.white,
                onChanged: (val) {
                  invSettings.saveBoolSetting('inv_is_thermal', val);
                },
              ),
            ],
          )
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            // ... Customer Card (Same as before)
            Card(
              elevation: 2,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text("Invoice Details", style: TextStyle(fontWeight: FontWeight.bold, color: Colors.blue[900])),
                    const SizedBox(height: 10),
                    Row(
                        children: [
                          Expanded(flex: 1, child: _buildTxt(_billNoCtrl, "Inv No", readOnly: true)),
                          const SizedBox(width: 8),
                          Expanded(flex: 2, child: _buildTxt(_nameCtrl, "Customer Name")),
                        ]
                    ),
                    const SizedBox(height: 10),
                    Row(children: [
                      Expanded(flex: 1, child: _buildTxt(_phoneCtrl, "Phone", icon: Icons.phone)),
                      const SizedBox(width: 10),
                      Expanded(flex:1, child: _datePicker())
                    ]),
                    const SizedBox(height: 10),
                    _buildTxt(_addressCtrl, "Address", icon: Icons.location_on),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 15),

            // ... Items List Card (Same as before)
            Card(
              elevation: 2,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  children: [
                    Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                      Text("Items List", style: TextStyle(fontWeight: FontWeight.bold, color: Colors.blue[900])),
                      TextButton.icon(onPressed: _addItemRow, icon: const Icon(Icons.add_circle, size: 16), label: const Text("Add Row"))
                    ]),
                    const Divider(),
                    ..._items.asMap().entries.map((entry) {
                      int idx = entry.key;
                      return Padding(
                        padding: const EdgeInsets.only(bottom: 8.0),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(
                              flex: 3,
                              child: TextField(
                                controller: entry.value['name'],
                                readOnly: true, // Prevents typing directly, opens full page instead
                                onTap: () => _openItemSearchPage(idx), // <--- UPDATED THIS LINE
                                style: const TextStyle(fontSize: 13),
                                decoration: InputDecoration(
                                  labelText: "Item",
                                  isDense: true,
                                  contentPadding: const EdgeInsets.all(12),
                                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(8), borderSide: BorderSide(color: Colors.grey.shade300)),
                                  fillColor: Colors.white, filled: true,
                                  suffixIcon: const Icon(Icons.search, size: 20, color: Colors.blue),
                                ),
                              ),
                            ),
                            const SizedBox(width: 5),
                            Expanded(flex: 2, child: _buildTxt(entry.value['qty'], "Qty", isNum: true, onChanged: (v) => _calculateRowTotal(idx))),
                            const SizedBox(width: 5),
                            Expanded(flex: 2, child: _buildTxt(entry.value['rate'], "Rate", isNum: true, onChanged: (v) => _calculateRowTotal(idx))),
                            const SizedBox(width: 5),
                            Padding(padding: const EdgeInsets.only(top: 15), child: Text(entry.value['amount'].toStringAsFixed(0), style: const TextStyle(fontWeight: FontWeight.bold))),
                            InkWell(onTap: () => setState(() => _items.removeAt(idx)), child: const Padding(padding: EdgeInsets.all(8), child: Icon(Icons.close, color: Colors.red, size: 18))),
                          ],
                        ),
                      );
                    }).toList(),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 15),

            // TOTALS & SAVING
            Card(
              color: Colors.blue[50],
              elevation: 0,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  children: [
                    _buildSummaryRowUI("Sub Total", _subTotal),
                    const SizedBox(height: 5),
                    Row(
                      children: [
                        const Expanded(child: Text("Add Charges (+):", style: TextStyle(fontSize: 14))),
                        SizedBox(width: 80, child: _buildSmallInput(_extraChargesCtrl)),
                      ],
                    ),
                    const SizedBox(height: 5),
                    Row(
                      children: [
                        const Expanded(child: Text("Discount (-):", style: TextStyle(fontSize: 14))),
                        SizedBox(width: 80, child: _buildSmallInput(_discountCtrl)),
                      ],
                    ),
                    const Divider(),
                    _buildSummaryRowUI("Grand Total", _grandTotal, isBold: true),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        const Expanded(child: Text("Amount Paid:", style: TextStyle(fontWeight: FontWeight.w500))),
                        SizedBox(width: 100, child: _buildSmallInput(_paidCtrl)),
                      ],
                    ),
                    const SizedBox(height: 10),
                    _buildSummaryRowUI("Balance Due", _grandTotal - (double.tryParse(_paidCtrl.text) ?? 0), isBold: true, color: Colors.red),
                    const Divider(height: 30),
                    if (_isProcessing)
                      const Center(child: CircularProgressIndicator())
                    else
                      Row(
                        children: [
                          Expanded(
                            child: ElevatedButton.icon(
                              style: ElevatedButton.styleFrom(backgroundColor: Colors.green[700], padding: const EdgeInsets.symmetric(vertical: 14), foregroundColor: Colors.white),
                              onPressed: _onSaveClicked,
                              icon: const Icon(Icons.save, size: 18),
                              label: Text(_transactionDocId == null ? "SAVE" : "UPDATE", style: const TextStyle(fontWeight: FontWeight.bold)),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: ElevatedButton.icon(
                              style: ElevatedButton.styleFrom(backgroundColor: Colors.blue[900], padding: const EdgeInsets.symmetric(vertical: 14), foregroundColor: Colors.white),
                              onPressed: _onPrintClicked,
                              icon: const Icon(Icons.print, size: 18),
                              label: const Text("PRINT", style: TextStyle(fontWeight: FontWeight.bold)),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: ElevatedButton.icon(
                              style: ElevatedButton.styleFrom(backgroundColor: Colors.deepPurple, padding: const EdgeInsets.symmetric(vertical: 14), foregroundColor: Colors.white),
                              onPressed: _onShareClicked,
                              icon: const Icon(Icons.share, size: 18),
                              label: const Text("SHARE", style: TextStyle(fontWeight: FontWeight.bold)),
                            ),
                          ),
                        ],
                      )
                  ],
                ),
              ),
            ),
            const SizedBox(height: 30),
          ],
        ),
      ),
    );
  }
}