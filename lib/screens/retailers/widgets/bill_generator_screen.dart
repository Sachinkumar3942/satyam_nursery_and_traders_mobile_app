import 'dart:typed_data'; // Needed for Uint8List
import 'dart:convert';    // Needed for base64Encode
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import 'package:provider/provider.dart';
import 'package:satyam_nursery_and_traders/screens/retailers/widgets/item_search_screen.dart';
import 'package:satyam_nursery_and_traders/models/retailer_model.dart';
import 'package:satyam_nursery_and_traders/services/database_service.dart';
import 'dart:async'; // Required for StreamSubscription
import 'package:satyam_nursery_and_traders/models/item_model.dart'; // Import your ItemModel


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

  // Settings
  bool _isThermal = false;
  bool _isSaving = false;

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

  // --- SAVE & PRINT LOGIC ---
  Future<void> _saveAndPrint() async {
    if (_items.every((i) => i['name'].text.isEmpty)) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text("Please add at least one item.")));
      return;
    }

    setState(() => _isSaving = true);

    final db = Provider.of<DatabaseService>(context, listen: false);

    try {
      String finalBillNumber = await _generateNextBillNumber(db.shopId);
      setState(() { _billNoCtrl.text = finalBillNumber; });

      // 1. Calculate Values
      double subTotal = _subTotal;
      double extra = double.tryParse(_extraChargesCtrl.text) ?? 0;
      double discount = double.tryParse(_discountCtrl.text) ?? 0;
      double total = _grandTotal;
      double paid = double.tryParse(_paidCtrl.text) ?? 0;
      double due = total - paid;
      for (var item in _items) {
        if (item['name'].text.isNotEmpty) {
          String itemName = item['name'].text.trim();

          // Check if this item exists in our loaded inventory
          bool itemExistsInDB = _availableItems.any((dbItem) => dbItem.name.toLowerCase() == itemName.toLowerCase());

          // If it doesn't exist, create it in the background!
          if (!itemExistsInDB) {
            double savedRate = double.tryParse(item['rate'].text) ?? 0.0;
            try {
              await db.addItem(
                name: itemName,
                salesPrice: savedRate,
                purchasePrice: savedRate, // Defaults to same as sales for now
                stock: 0,
                unit: 'PCS', // Default unit
              );
            } catch (e) {
              print("Failed saving new item background: $e");
            }
          }
        }
      }
      // 2. Generate PDF Document in Memory
      final pdfDoc = await _createPdfDocument(subTotal, extra, discount, total, paid, due);

      // 3. Convert PDF Page 1 to Image (Base64)
      String? base64Image;
      try {
        await for (var page in Printing.raster(await pdfDoc.save(), pages: [0], dpi: 72)) {
          final pngBytes = await page.toPng();
          base64Image = base64Encode(pngBytes);
          break; // Only need the first page thumbnail
        }
      } catch (e) {
        print("Error generating invoice image: $e");
      }

      // 4. Prepare Description
      String itemSummary = _items
          .where((i) => i['name'].text.isNotEmpty)
          .map((i) => "${i['name'].text} x${i['qty'].text}")
          .join(", ");

      String fullDetails = "Bill #$finalBillNumber: $itemSummary";
      if (extra > 0) fullDetails += " | Extra: +$extra";
      if (discount > 0) fullDetails += " | Disc: -$discount";

      // 5. Save Transaction to DB
      if (due != 0 || paid != 0) { // Save if there's any financial movement
        await db.addTransaction(
          retailerId: widget.retailer.id,
          retailerName: _nameCtrl.text,
          amount: due.abs(),
          isCredit: due < 0,
          details: fullDetails,
          billNumber: finalBillNumber,
          customDate: _selectedDate,
          imagePath: base64Image, // <--- SAVING PDF IMAGE HERE
          isCertified: true,
        );
      }

      // 6. Launch Print/Share
      await Printing.layoutPdf(
        onLayout: (format) => pdfDoc.save(),
        name: 'Bill_${_billNoCtrl.text}.pdf',
      );

    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text("Error: $e")));
    } finally {
      if (mounted) setState(() => _isSaving = false);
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

  // Creates the PDF Object (Does not print yet)
  Future<pw.Document> _createPdfDocument(double subTotal, double extra, double discount, double total, double paid, double due) async {
    final pdf = pw.Document();
    final font = await PdfGoogleFonts.openSansRegular();
    final boldFont = await PdfGoogleFonts.openSansBold();

    final PdfPageFormat roll50mm = PdfPageFormat(50 * PdfPageFormat.mm, double.infinity, marginAll: 2 * PdfPageFormat.mm);
    final pageFormat = _isThermal ? roll50mm : PdfPageFormat.a4;

    pdf.addPage(
      pw.Page(
        pageFormat: pageFormat,
        margin: _isThermal ? const pw.EdgeInsets.all(2) : const pw.EdgeInsets.all(32),
        theme: pw.ThemeData.withFont(base: font, bold: boldFont),
        build: (context) {
          return _isThermal
              ? _buildThermalLayout(subTotal, extra, discount, total, paid, due)
              : _buildA4Layout(subTotal, extra, discount, total, paid, due);
        },
      ),
    );
    return pdf;
  }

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

  // --- A4 LAYOUT ---
  pw.Widget _buildA4Layout(double subTotal, double extra, double discount, double total, double paid, double due) {
    return pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          pw.Container(
              padding: const pw.EdgeInsets.only(bottom: 20),
              decoration: const pw.BoxDecoration(border: pw.Border(bottom: pw.BorderSide(color: PdfColors.grey400, width: 1))),
              child: pw.Row(
                  mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                  children: [
                    pw.Column(
                        crossAxisAlignment: pw.CrossAxisAlignment.start,
                        children: [
                          pw.Text(_shopName.toUpperCase(), style: pw.TextStyle(fontSize: 20, fontWeight: pw.FontWeight.bold)),
                          pw.SizedBox(height: 4),
                          pw.Text(_shopAddress, style: const pw.TextStyle(fontSize: 10, color: PdfColors.grey700)),
                          pw.Text("Phone: $_shopPhone", style: const pw.TextStyle(fontSize: 10, color: PdfColors.grey700)),
                        ]
                    ),
                    pw.Column(
                        crossAxisAlignment: pw.CrossAxisAlignment.end,
                        children: [
                          pw.Text("INVOICE", style: pw.TextStyle(fontSize: 24, fontWeight: pw.FontWeight.bold, color: PdfColors.grey300)),
                          pw.Text("No: ${_billNoCtrl.text}", style: pw.TextStyle(fontSize: 12, fontWeight: pw.FontWeight.bold)),
                          pw.Text("Date: ${DateFormat('dd-MMM-yyyy').format(_selectedDate)}", style: const pw.TextStyle(fontSize: 10)),
                        ]
                    )
                  ]
              )
          ),
          pw.SizedBox(height: 20),
          pw.Text("BILL TO:", style: pw.TextStyle(fontSize: 10, color: PdfColors.grey600, fontWeight: pw.FontWeight.bold)),
          pw.Text(_nameCtrl.text, style: pw.TextStyle(fontSize: 14, fontWeight: pw.FontWeight.bold)),
          pw.Text(_addressCtrl.text, style: const pw.TextStyle(fontSize: 10)),
          if (_phoneCtrl.text.isNotEmpty) pw.Text("Mob: ${_phoneCtrl.text}", style: const pw.TextStyle(fontSize: 10)),
          pw.SizedBox(height: 20),

          pw.Table(
              border: const pw.TableBorder(bottom: pw.BorderSide(color: PdfColors.grey300), horizontalInside: pw.BorderSide(color: PdfColors.grey200)),
              columnWidths: {0: const pw.FlexColumnWidth(1), 1: const pw.FlexColumnWidth(4), 4: const pw.FlexColumnWidth(2)},
              children: [
                pw.TableRow(
                    decoration: const pw.BoxDecoration(color: PdfColors.grey100),
                    children: [
                      _cell("Sr.", isHead: true), _cell("Particulars", isHead: true),
                      _cell("Rate", isHead: true, alignRight: true), _cell("Qty", isHead: true, alignRight: true),
                      _cell("Amount", isHead: true, alignRight: true),
                    ]
                ),
                ..._items.asMap().entries.where((e) => e.value['name'].text.isNotEmpty).map((entry) {
                  int idx = entry.key + 1;
                  var item = entry.value;
                  return pw.TableRow(children: [
                    _cell(idx.toString()), _cell(item['name'].text),
                    _cell(item['rate'].text, alignRight: true), _cell(item['qty'].text, alignRight: true),
                    _cell((item['amount'] as double).toStringAsFixed(0), alignRight: true, isBold: true),
                  ]);
                }).toList(),
              ]
          ),
          pw.Spacer(),

          pw.Row(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                pw.Expanded(
                    flex: 2,
                    child: pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
                      pw.Text("Terms & Conditions:", style: pw.TextStyle(fontSize: 10, fontWeight: pw.FontWeight.bold)),
                      pw.Text("1. Goods once sold will be taken back within 15 days only.", style: const pw.TextStyle(fontSize: 8, color: PdfColors.grey700)),
                    ])
                ),
                pw.SizedBox(width: 20),
                pw.Expanded(
                    flex: 1,
                    child: pw.Column(children: [
                      _summaryRow("Sub Total", subTotal),
                      if(extra > 0) _summaryRow("Add. Charges", extra),
                      if(discount > 0) _summaryRow("Discount", -discount, color: PdfColors.red),
                      pw.Divider(),
                      _summaryRow("Grand Total", total, isBold: true, fontSize: 14),
                      _summaryRow("Paid", paid),
                      pw.SizedBox(height: 5),
                      _summaryRow("Balance Due", due, isBold: true, color: PdfColors.red),
                    ])
                ),
              ]
          ),
          pw.SizedBox(height: 40),
          pw.Align(alignment: pw.Alignment.bottomRight, child: pw.Column(children: [pw.Text("For, $_shopName", style: pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 10)), pw.SizedBox(height: 30), pw.Text("Authorized Signatory", style: const pw.TextStyle(fontSize: 10))]))
        ]
    );
  }

  // --- THERMAL LAYOUT ---
  pw.Widget _buildThermalLayout(double subTotal, double extra, double discount, double total, double paid, double due) {
    return pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          pw.Center(child: pw.Text(_shopName.toUpperCase(), style: pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 10))),
          pw.Center(child: pw.Text(_shopPhone, style: const pw.TextStyle(fontSize: 8))),
          pw.Divider(thickness: 0.5),
          pw.Row(mainAxisAlignment: pw.MainAxisAlignment.spaceBetween, children: [
            pw.Text("Inv:${_billNoCtrl.text}", style: const pw.TextStyle(fontSize: 8)),
            pw.Text(DateFormat('dd/MM/yy').format(_selectedDate), style: const pw.TextStyle(fontSize: 8)),
          ]),
          pw.Text("To: ${_nameCtrl.text}", style: pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 9)),
          pw.Divider(thickness: 0.5),
          pw.Table(children: [
            pw.TableRow(children: [
              pw.Text("Item", style: pw.TextStyle(fontSize: 8, fontWeight: pw.FontWeight.bold)),
              pw.Text("Qty", style: pw.TextStyle(fontSize: 8, fontWeight: pw.FontWeight.bold), textAlign: pw.TextAlign.right),
              pw.Text("Amt", style: pw.TextStyle(fontSize: 8, fontWeight: pw.FontWeight.bold), textAlign: pw.TextAlign.right),
            ]),
            ..._items.where((i) => i['name'].text.isNotEmpty).map((item) {
              return pw.TableRow(children: [
                pw.Text(item['name'].text, style: const pw.TextStyle(fontSize: 8)),
                pw.Text(item['qty'].text, style: const pw.TextStyle(fontSize: 8), textAlign: pw.TextAlign.right),
                pw.Text((item['amount'] as double).toStringAsFixed(0), style: const pw.TextStyle(fontSize: 8), textAlign: pw.TextAlign.right),
              ]);
            }).toList()
          ]),
          pw.Divider(thickness: 0.5),
          _summaryRow("Sub Total", subTotal, fontSize: 8),
          if(extra > 0) _summaryRow("Charges", extra, fontSize: 8),
          if(discount > 0) _summaryRow("Discount", -discount, fontSize: 8),
          pw.SizedBox(height: 2),
          _summaryRow("Total", total, fontSize: 10, isBold: true),
          if(paid > 0) _summaryRow("Paid", paid, fontSize: 8),
          if(due > 0) _summaryRow("Due", due, fontSize: 10, isBold: true),
          pw.SizedBox(height: 10),
          pw.Center(child: pw.Text("Thank You!", style: const pw.TextStyle(fontSize: 8))),
        ]
    );
  }

  pw.Widget _cell(String text, {bool isHead = false, bool alignRight = false, bool isBold = false}) {
    return pw.Padding(
        padding: const pw.EdgeInsets.all(5),
        child: pw.Text(text, textAlign: alignRight ? pw.TextAlign.right : pw.TextAlign.left, style: pw.TextStyle(fontSize: 10, fontWeight: (isHead || isBold) ? pw.FontWeight.bold : pw.FontWeight.normal, color: isHead ? PdfColors.black : PdfColors.grey800))
    );
  }

  pw.Widget _summaryRow(String label, double value, {bool isBold = false, double fontSize = 10, PdfColor color = PdfColors.black}) {
    return pw.Padding(
        padding: const pw.EdgeInsets.symmetric(vertical: 2),
        child: pw.Row(mainAxisAlignment: pw.MainAxisAlignment.spaceBetween, children: [
          pw.Text(label, style: pw.TextStyle(fontSize: fontSize, fontWeight: isBold ? pw.FontWeight.bold : pw.FontWeight.normal)),
          pw.Text(value.toStringAsFixed(0), style: pw.TextStyle(fontSize: fontSize, fontWeight: isBold ? pw.FontWeight.bold : pw.FontWeight.normal, color: color)),
        ])
    );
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
    return Scaffold(
      backgroundColor: Colors.grey[50],
      appBar: AppBar(
        title: const Text("Bill Generator", style: TextStyle(color: Colors.white)),
        backgroundColor: Colors.blue[900],
        iconTheme: const IconThemeData(color: Colors.white),
        actions: [
          Row(
            children: [
              Text(_isThermal ? "POS (50mm)" : "A4 Print", style: const TextStyle(color: Colors.white, fontSize: 12)),
              Switch(
                value: _isThermal,
                activeTrackColor: Colors.blue[200],
                activeColor: Colors.white,
                onChanged: (val) => setState(() => _isThermal = val),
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
                    SizedBox(
                      width: double.infinity,
                      child: ElevatedButton.icon(
                        style: ElevatedButton.styleFrom(backgroundColor: Colors.blue[900], padding: const EdgeInsets.symmetric(vertical: 16)),
                        onPressed: _isSaving ? null : _saveAndPrint,
                        icon: _isSaving ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2)) : const Icon(Icons.print, color: Colors.white),
                        label: Text(_isSaving ? " SAVING..." : "SAVE & PRINT", style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
                      ),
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