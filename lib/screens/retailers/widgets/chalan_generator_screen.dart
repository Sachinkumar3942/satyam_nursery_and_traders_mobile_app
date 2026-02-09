import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import 'package:satyam_nursery_and_traders/models/retailer_model.dart';

class ChalanGeneratorScreen extends StatefulWidget {
  final RetailerModel retailer;
  const ChalanGeneratorScreen({super.key, required this.retailer});

  @override
  State<ChalanGeneratorScreen> createState() => _ChalanGeneratorScreenState();
}

class _ChalanGeneratorScreenState extends State<ChalanGeneratorScreen> {
  final _slipNoCtrl = TextEditingController();
  final _driverCtrl = TextEditingController();
  final _vehicleCtrl = TextEditingController();
  final _makerCtrl = TextEditingController(text: "Hariom Kumar");
  final _itemsCtrl = TextEditingController();
  DateTime _date = DateTime.now();

  @override
  void initState() {
    super.initState();
    _slipNoCtrl.text = "C-${DateTime.now().millisecondsSinceEpoch.toString().substring(9)}";
  }

  Future<void> _generateChalanPdf() async {
    final pdf = pw.Document();
    final font = await PdfGoogleFonts.indieFlowerRegular(); // Handwritten feeling
    final boldFont = await PdfGoogleFonts.robotoBold();

    pdf.addPage(
      pw.Page(
        pageFormat: PdfPageFormat.a5,
        margin: const pw.EdgeInsets.all(20),
        theme: pw.ThemeData.withFont(base: font, bold: boldFont),
        build: (context) {
          return pw.Container(
              padding: const pw.EdgeInsets.all(10),
              decoration: pw.BoxDecoration(border: pw.Border.all(color: PdfColors.blue900)),
              child: pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.start,
                  children: [
                    pw.Row(
                        mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                        children: [
                          pw.Text("Slip No: ${_slipNoCtrl.text}", style: pw.TextStyle(color: PdfColors.blue900, fontSize: 14)),
                          pw.Text("Date: ${DateFormat('dd/MM/yyyy').format(_date)}", style: pw.TextStyle(color: PdfColors.blue900, fontSize: 14)),
                        ]
                    ),
                    pw.SizedBox(height: 20),
                    pw.Center(child: pw.Text("To, ${widget.retailer.name}", style: pw.TextStyle(fontSize: 22, color: PdfColors.blue900))),
                    pw.Center(child: pw.Text(widget.retailer.address, style: const pw.TextStyle(fontSize: 16))),
                    pw.Center(child: pw.Text("Mob: ${widget.retailer.phone}", style: const pw.TextStyle(fontSize: 14))),
                    pw.Divider(color: PdfColors.blue900),
                    pw.SizedBox(height: 10),

                    pw.Text("Driver: ${_driverCtrl.text}", style: const pw.TextStyle(fontSize: 14)),
                    pw.Text("Vehicle: ${_vehicleCtrl.text}", style: const pw.TextStyle(fontSize: 14)),
                    pw.Text("Maker: ${_makerCtrl.text}", style: const pw.TextStyle(fontSize: 14)),
                    pw.SizedBox(height: 20),

                    pw.Text("Items Delivered:", style: pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 16, color: PdfColors.blue900)),
                    pw.Container(
                      width: double.infinity,
                      padding: const pw.EdgeInsets.all(10),
                      decoration: pw.BoxDecoration(border: pw.Border.all(color: PdfColors.grey)),
                      child: pw.Text(_itemsCtrl.text, style: const pw.TextStyle(fontSize: 18, lineSpacing: 5)),
                    ),
                    pw.Spacer(),
                    pw.Row(
                        mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                        children: [
                          pw.Text("Receiver Sign"),
                          pw.Text("Satyam Traders"),
                        ]
                    )
                  ]
              )
          );
        },
      ),
    );

    await Printing.layoutPdf(onLayout: (format) => pdf.save(), name: 'Chalan_${widget.retailer.name}.pdf');
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text("Make Chalan"), backgroundColor: Colors.blue),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            Card(
              child: Padding(
                padding: const EdgeInsets.all(12.0),
                child: Column(
                  children: [
                    TextField(controller: _slipNoCtrl, decoration: const InputDecoration(labelText: "Slip No")),
                    const SizedBox(height: 10),
                    TextField(controller: _driverCtrl, decoration: const InputDecoration(labelText: "Driver Name")),
                    const SizedBox(height: 10),
                    TextField(controller: _vehicleCtrl, decoration: const InputDecoration(labelText: "Tractor/Vehicle No")),
                    const SizedBox(height: 10),
                    TextField(controller: _makerCtrl, decoration: const InputDecoration(labelText: "Chalan Maker Name")),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 20),
            const Align(alignment: Alignment.centerLeft, child: Text("Items List (e.g. 10 Bags Cement)", style: TextStyle(fontWeight: FontWeight.bold))),
            const SizedBox(height: 5),
            TextField(
              controller: _itemsCtrl,
              maxLines: 8,
              decoration: const InputDecoration(border: OutlineInputBorder(), hintText: "Enter items here...\n1. Sand 100 cft\n2. Coil 10 pic"),
            ),
            const SizedBox(height: 20),
            SizedBox(width: double.infinity, child: ElevatedButton.icon(style: ElevatedButton.styleFrom(backgroundColor: Colors.blue[900], padding: const EdgeInsets.symmetric(vertical: 16)), onPressed: _generateChalanPdf, icon: const Icon(Icons.print, color: Colors.white), label: const Text("PRINT CHALAN", style: TextStyle(color: Colors.white))))
          ],
        ),
      ),
    );
  }
}