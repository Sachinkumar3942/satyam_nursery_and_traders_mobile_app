import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw; // Use pw for PDF widgets
import 'package:printing/printing.dart';
import 'package:provider/provider.dart';
import 'package:satyam_nursery_and_traders/models/retailer_model.dart';
import 'package:satyam_nursery_and_traders/services/database_service.dart';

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
    _billNoCtrl.text = "Loading..."; // Will be updated by DB
    _nameCtrl.text = widget.retailer.name;
    _phoneCtrl.text = widget.retailer.phone;
    _addressCtrl.text = widget.retailer.address;
    _addItemRow();
  }

  // --- 1. FETCH SHOP PROFILE & PREVIEW NEXT BILL NUMBER ---
  Future<void> _fetchShopDetails() async {
    final db = Provider.of<DatabaseService>(context, listen: false);
    try {
      DocumentSnapshot snap = await db.getShopProfile().first;
      if (snap.exists && snap.data() != null) {
        Map<String, dynamic> data = snap.data() as Map<String, dynamic>;

        int lastSeq = data['lastBillNumber'] ?? 0;
        // Calculate Next Sequence Preview
        String nextBillLabel = _formatBillNumber(lastSeq);

        setState(() {
          _shopName = data['ownerName'] ?? "My Shop";
          _shopAddress = data['shopAddress'] ?? "India";
          _shopPhone = data['shopPhone'] ?? "";
          _billNoCtrl.text = nextBillLabel; // Display A - 0001 format
        });
      }
    } catch (e) {
      setState(() {
        _shopName = "Satyam Nursery";
        _billNoCtrl.text = "A - 0001";
      });
    }
  }

  // --- LOGIC: CONVERT NUMBER TO A-0001 FORMAT ---
  String _formatBillNumber(int sequence) {
    // 0 to 9999 -> A
    // 10000 to 19999 -> B
    int letterIndex = sequence ~/ 9999;
    int number = (sequence % 9999) + 1;

    // Convert 0 -> A, 1 -> B, etc.
    String letter = String.fromCharCode(65 + letterIndex);

    // Format number as 0001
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

  double get _grandTotal => _items.fold(0, (sum, item) => sum + (item['amount'] as double));

  // --- 2. SAVE & GENERATE ---
  Future<void> _saveAndPrint() async {
    if (_items.every((i) => i['name'].text.isEmpty)) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text("Please add at least one item.")));
      return;
    }

    setState(() => _isSaving = true);

    final db = Provider.of<DatabaseService>(context, listen: false);

    try {
      // A. GENERATE NEXT BILL NUMBER (Atomic Transaction)
      // This ensures we get the real, final number (e.g. A - 0005) and increment the DB
      String finalBillNumber = await _generateNextBillNumber(db.shopId);

      setState(() {
        _billNoCtrl.text = finalBillNumber;
      });

      // B. PREPARE DATA
      double total = _grandTotal;
      double paid = double.tryParse(_paidCtrl.text) ?? 0;
      double due = total - paid;

      String itemSummary = _items
          .where((i) => i['name'].text.isNotEmpty)
          .map((i) => "${i['name'].text} x${i['qty'].text}")
          .join(", ");

      String fullDetails = "Bill #$finalBillNumber: $itemSummary";

      // C. SAVE TO LEDGER
      if (due > 0) {
        // Record Due as Debit (You Gave)
        await db.addTransaction(
          retailerId: widget.retailer.id,
          retailerName: _nameCtrl.text,
          amount: due,
          isCredit: false,
          details: fullDetails,
          billNumber: finalBillNumber,
          customDate: _selectedDate,
          isCertified: true,
        );
      } else if (due < 0) {
        // Overpaid (Credit) - Rare for bills but possible
        await db.addTransaction(
          retailerId: widget.retailer.id,
          retailerName: _nameCtrl.text,
          amount: due.abs(),
          isCredit: true,
          details: fullDetails,
          billNumber: finalBillNumber,
          customDate: _selectedDate,
          isCertified: true,
        );
      } else {
        // Fully Paid (Balance impact 0).
        // We still save it to keep a record of the bill in the history.
        // We save it as a "Certified" entry with 0 amount or as a pair?
        // Actually, for simplicity in your current ledger logic, we might skip saving 0 amount entries
        // OR save it to a separate 'bills' collection if you want history without affecting balance.
        // For now, I will skip saving to ledger if balance is 0 to keep it clean.
      }

      // D. GENERATE PDF
      await _generatePdfInternal(total, paid, due);

    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text("Error: $e")));
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  // --- HELPER: TRANSACTION FOR A-0001 LOGIC ---
  Future<String> _generateNextBillNumber(String shopId) async {
    final docRef = FirebaseFirestore.instance.collection('shops').doc(shopId);

    return await FirebaseFirestore.instance.runTransaction((transaction) async {
      final snapshot = await transaction.get(docRef);
      if (!snapshot.exists) throw Exception("Shop profile not found!");

      // Get strictly the integer counter
      int currentSeq = snapshot.data()?['lastBillNumber'] ?? 0;

      // Increment it
      int nextSeq = currentSeq + 1; // Actually we use currentSeq for this bill, then increment?
      // Usually "lastBillNumber" means the one already used. So we use currentSeq (which is the new count).

      // Update DB with the new count
      transaction.update(docRef, {'lastBillNumber': nextSeq});

      // Convert integer to A-0001 format
      return _formatBillNumber(currentSeq); // Using currentSeq (0-based) makes A-0001 start correctly
    });
  }

  Future<void> _generatePdfInternal(double total, double paid, double due) async {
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
              ? _buildThermalLayout(total, paid, due)
              : _buildA4Layout(total, paid, due);
        },
      ),
    );

    await Printing.layoutPdf(
      onLayout: (format) => pdf.save(),
      name: 'Bill_${_billNoCtrl.text}.pdf',
    );
  }

  // --- PDF LAYOUTS (Same as before) ---
  pw.Widget _buildA4Layout(double total, double paid, double due) {
    return pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          // Header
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
          // Customer
          pw.Text("BILL TO:", style: pw.TextStyle(fontSize: 10, color: PdfColors.grey600, fontWeight: pw.FontWeight.bold)),
          pw.Text(_nameCtrl.text, style: pw.TextStyle(fontSize: 14, fontWeight: pw.FontWeight.bold)),
          pw.Text(_addressCtrl.text, style: const pw.TextStyle(fontSize: 10)),
          if (_phoneCtrl.text.isNotEmpty) pw.Text("Mob: ${_phoneCtrl.text}", style: const pw.TextStyle(fontSize: 10)),
          pw.SizedBox(height: 20),
          // Table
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
          // Footer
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
                      _summaryRow("Sub Total", total),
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

  pw.Widget _buildThermalLayout(double total, double paid, double due) {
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

  // ==============================================================================
  // UI BUILD
  // ==============================================================================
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
            // CUSTOMER DETAILS (Fixed Overflow)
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

                    // FIXED ROW OVERFLOW HERE
                    Row(
                        children: [
                          // Expanded prevents overflow by sharing space
                          Expanded(
                              flex: 1,
                              child: _buildTxt(_billNoCtrl, "Inv No", readOnly: true)
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                              flex: 2,
                              child: _buildTxt(_nameCtrl, "Customer Name")
                          ),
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

            // ITEMS LIST
            Card(
              elevation: 2,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  children: [
                    Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                      Text("Items List", style: TextStyle(fontWeight: FontWeight.bold, color: Colors.blue[900])),
                      TextButton.icon(
                        onPressed: _addItemRow,
                        icon: const Icon(Icons.add_circle, size: 16),
                        label: const Text("Add Row"),
                      )
                    ]),
                    const Divider(),
                    ..._items.asMap().entries.map((entry) {
                      int idx = entry.key;
                      return Padding(
                        padding: const EdgeInsets.only(bottom: 8.0),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(flex: 3, child: _buildTxt(entry.value['name'], "Item")),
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

            // TOTALS
            Card(
              color: Colors.blue[50],
              elevation: 0,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  children: [
                    _buildSummaryRowUI("Grand Total", _grandTotal, isBold: true),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        const Expanded(child: Text("Amount Paid:", style: TextStyle(fontWeight: FontWeight.w500))),
                        SizedBox(
                            width: 100,
                            height: 40,
                            child: TextField(
                                controller: _paidCtrl,
                                keyboardType: TextInputType.number,
                                textAlign: TextAlign.right,
                                decoration: const InputDecoration(contentPadding: EdgeInsets.symmetric(horizontal: 10), border: OutlineInputBorder(), filled: true, fillColor: Colors.white),
                                onChanged: (v)=>setState((){})
                            )
                        )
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

  Widget _buildSummaryRowUI(String label, double val, {bool isBold = false, Color color = Colors.black}) {
    return Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
      Text(label, style: TextStyle(fontSize: 16, fontWeight: isBold ? FontWeight.bold : FontWeight.normal)),
      Text("₹ ${val.toStringAsFixed(0)}", style: TextStyle(fontSize: 16, fontWeight: isBold ? FontWeight.bold : FontWeight.normal, color: color)),
    ]);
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
}