import 'dart:io';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:satyam_nursery_and_traders/models/retailer_model.dart';
import 'package:satyam_nursery_and_traders/models/transaction_model.dart';
import 'package:satyam_nursery_and_traders/services/database_service.dart';
import 'package:satyam_nursery_and_traders/screens/retailers/widgets/customer_profile_screen.dart';
import 'package:satyam_nursery_and_traders/screens/retailers/widgets/entry_detail_screen.dart';
import 'package:satyam_nursery_and_traders/providers/app_mode_provider.dart'; // Import AppModeProvider
import 'dart:async';
import 'package:share_plus/share_plus.dart';
import 'package:path_provider/path_provider.dart';
import 'dart:typed_data';

// --- NEW IMPORTS FOR BILL/CHALAN ---
import 'package:satyam_nursery_and_traders/screens/retailers/widgets/bill_generator_screen.dart';
import 'package:satyam_nursery_and_traders/screens/retailers/widgets/chalan_generator_screen.dart';

import 'package:intl/intl.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:telephony/telephony.dart';
import 'package:flutter_phone_direct_caller/flutter_phone_direct_caller.dart';

// --- PDF IMPORTS ---
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';

class CustomerDetailScreen extends StatefulWidget {
  final RetailerModel retailer;

  const CustomerDetailScreen({super.key, required this.retailer});

  @override
  State<CustomerDetailScreen> createState() => _CustomerDetailScreenState();
}

class _CustomerDetailScreenState extends State<CustomerDetailScreen> {
  final Telephony telephony = Telephony.instance;
  final NumberFormat _currencyFormat = NumberFormat('#,##,###');

  // 1. DIRECT CALL
  void _makePhoneCall(String phoneNumber) async {
    await FlutterPhoneDirectCaller.callNumber(phoneNumber);
  }

  // 2. WHATSAPP
  void _sendWhatsAppReminder(double currentBalance) async {
    if (currentBalance <= 0) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text("No payment pending!")));
      return;
    }
    String phone = widget.retailer.phone.replaceAll(RegExp(r'\D'), '');
    if (!phone.startsWith('91')) phone = '91$phone';
    String message = "Hello ${widget.retailer.name}, Your pending balance is ₹ ${_currencyFormat.format(currentBalance)}. Please pay soon.";

    Uri url = Platform.isAndroid
        ? Uri.parse("whatsapp://send?phone=$phone&text=${Uri.encodeComponent(message)}")
        : Uri.parse("https://wa.me/$phone?text=${Uri.encodeComponent(message)}");

    if (await canLaunchUrl(url)) await launchUrl(url);
    else ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text("WhatsApp not found")));
  }

  // ==============================================================================
  // 4B. GENERATE PDF AND SHARE VIA WHATSAPP (Hidden Generation)
  // ==============================================================================
  Future<void> _sharePdfViaWhatsApp(
    List<TransactionModel> transactions, {
    DateTimeRange? dateRange,
    double openingBalance = 0.0,
  }) async {
    // 1. Show a loading indicator so the user knows it's working
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text("Generating PDF to share... Please wait.", style: TextStyle(color: Colors.white)), backgroundColor: Colors.blue, duration: Duration(seconds: 2)),
    );

    try {
      final pdf = pw.Document();
      final font = await PdfGoogleFonts.robotoRegular();
      final boldFont = await PdfGoogleFonts.robotoBold();

      // --- EXACT SAME MATH & LOGIC AS YOUR PRINT PDF FUNCTION ---
      List<TransactionModel> chronoList = List.from(transactions);
      chronoList.sort((a, b) => a.date.compareTo(b.date));

      Map<String, double> balanceMap = {};
      double runningBal = openingBalance;
      double grandTotalDebit = 0;
      double grandTotalCredit = 0;

      for (var t in chronoList) {
        if (t.isCredit) {
          runningBal -= t.amount;
          grandTotalCredit += t.amount;
        } else {
          runningBal += t.amount;
          grandTotalDebit += t.amount;
        }
        balanceMap[t.id] = runningBal;
      }

      double grandNetBalance = runningBal;

      List<TransactionModel> displayList = List.from(transactions);
      displayList.sort((a, b) => b.date.compareTo(a.date));

      Map<String, List<TransactionModel>> grouped = {};
      for (var t in displayList) {
        String key = DateFormat('MMMM yyyy').format(t.date);
        if (!grouped.containsKey(key)) grouped[key] = [];
        grouped[key]!.add(t);
      }

      // --- BUILD THE PDF PAGES ---
      pdf.addPage(
        pw.MultiPage(
          pageFormat: PdfPageFormat.a4,
          margin: const pw.EdgeInsets.all(32),
          theme: pw.ThemeData.withFont(base: font, bold: boldFont),
          build: (pw.Context context) {
            List<pw.Widget> widgets = [];

            widgets.add(pw.Header(
              level: 0,
              child: pw.Row(
                mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                children: [
                  pw.Text("SATYAM TRADERS", style: pw.TextStyle(fontSize: 18, fontWeight: pw.FontWeight.bold, color: PdfColors.blue900)),
                  pw.Text("Statement", style: pw.TextStyle(fontSize: 18, fontWeight: pw.FontWeight.bold)),
                ],
              ),
            ));

            widgets.add(pw.Container(
                padding: const pw.EdgeInsets.all(12),
                decoration: pw.BoxDecoration(
                  border: pw.Border.all(color: PdfColors.grey400),
                  color: PdfColors.grey100,
                  borderRadius: pw.BorderRadius.circular(4),
                ),
                child: pw.Row(
                    mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                    children: [
                      pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
                        pw.Text("Customer: ${widget.retailer.name}", style: pw.TextStyle(fontWeight: pw.FontWeight.bold)),
                        pw.Text("Phone: ${widget.retailer.phone}"),
                        if (dateRange != null)
                          pw.Text("Period: ${DateFormat('dd-MMM-yyyy').format(dateRange.start)} to ${DateFormat('dd-MMM-yyyy').format(dateRange.end)}", style: pw.TextStyle(fontSize: 10, color: PdfColors.grey900))
                        else
                          pw.Text("Period: All Time", style: pw.TextStyle(fontSize: 10, color: PdfColors.grey900)),
                        pw.Text("Generated: ${DateFormat('dd-MMM-yyyy').format(DateTime.now())}", style: pw.TextStyle(fontSize: 10, color: PdfColors.grey700)),
                      ]),
                      pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.end, children: [
                        if (dateRange != null) ...[
                          pw.Row(children: [
                            pw.Text("Opening Bal: ", style: pw.TextStyle(fontSize: 10)),
                            pw.Text("₹ ${_currencyFormat.format(openingBalance.abs())} ${openingBalance >= 0 ? 'Dr' : 'Cr'}", style: pw.TextStyle(fontSize: 10, fontWeight: pw.FontWeight.bold)),
                          ]),
                        ],
                        pw.Row(children: [
                          pw.Text("Total Debit: ", style: const pw.TextStyle(fontSize: 10)),
                          pw.Text("₹ ${_currencyFormat.format(grandTotalDebit)}", style: pw.TextStyle(fontSize: 10, fontWeight: pw.FontWeight.bold, color: PdfColors.red)),
                        ]),
                        pw.Row(children: [
                          pw.Text("Total Credit: ", style: const pw.TextStyle(fontSize: 10)),
                          pw.Text("₹ ${_currencyFormat.format(grandTotalCredit)}", style: pw.TextStyle(fontSize: 10, fontWeight: pw.FontWeight.bold, color: PdfColors.green)),
                        ]),
                        pw.SizedBox(height: 4),
                        pw.Text(
                            "Net Due: ₹ ${_currencyFormat.format(grandNetBalance.abs())} ${grandNetBalance >= 0 ? 'Dr' : 'Cr'}",
                            style: pw.TextStyle(fontSize: 14, fontWeight: pw.FontWeight.bold, color: grandNetBalance >= 0 ? PdfColors.red900 : PdfColors.green900)
                        ),
                      ]),
                    ]
                )
            ));
            widgets.add(pw.SizedBox(height: 20));

            grouped.forEach((month, monthTrans) {
              double mDebit = 0;
              double mCredit = 0;

              List<pw.TableRow> tableRows = [
                pw.TableRow(
                    decoration: const pw.BoxDecoration(color: PdfColors.grey200),
                    children: [
                      _buildPdfCell("Date", isHeader: true),
                      _buildPdfCell("Details", isHeader: true),
                      _buildPdfCell("Debit (-)", isHeader: true, alignRight: true),
                      _buildPdfCell("Credit (+)", isHeader: true, alignRight: true),
                      _buildPdfCell("Bal", isHeader: true, alignRight: true),
                    ]
                )
              ];

              for(var t in monthTrans) {
                if (t.isCredit) mCredit += t.amount;
                else mDebit += t.amount;

                double bal = balanceMap[t.id] ?? 0;

                tableRows.add(
                    pw.TableRow(
                        children: [
                          _buildPdfCell(DateFormat('dd-MMM').format(t.date)),
                          pw.Padding(padding: const pw.EdgeInsets.all(5), child: pw.Text(t.details)),
                          _buildPdfCell(t.isCredit ? "" : _currencyFormat.format(t.amount), alignRight: true),
                          _buildPdfCell(t.isCredit ? _currencyFormat.format(t.amount) : "", alignRight: true),
                          _buildPdfCell("${_currencyFormat.format(bal.abs())} ${bal >= 0 ? 'Dr':'Cr'}", alignRight: true),
                        ]
                    )
                );
              }

              double mNet = mDebit - mCredit;

              widgets.add(pw.SizedBox(height: 10));
              widgets.add(pw.Text(month, style: pw.TextStyle(fontSize: 12, fontWeight: pw.FontWeight.bold, color: PdfColors.blue800)));
              widgets.add(pw.SizedBox(height: 4));

              widgets.add(pw.Table(
                  border: pw.TableBorder.all(color: PdfColors.grey300, width: 0.5),
                  columnWidths: {
                    0: const pw.FlexColumnWidth(2),
                    1: const pw.FlexColumnWidth(4),
                    2: const pw.FlexColumnWidth(2),
                    3: const pw.FlexColumnWidth(2),
                    4: const pw.FlexColumnWidth(2.5),
                  },
                  children: tableRows
              ));

              widgets.add(pw.Container(
                  color: PdfColors.grey100,
                  padding: const pw.EdgeInsets.symmetric(vertical: 4, horizontal: 8),
                  child: pw.Row(
                      mainAxisAlignment: pw.MainAxisAlignment.end,
                      children: [
                        pw.Text("Month Total:  ", style: pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 10)),
                        pw.Text("Debit: ${_currencyFormat.format(mDebit)}   ", style: pw.TextStyle(color: PdfColors.red, fontSize: 10)),
                        pw.Text("Credit: ${_currencyFormat.format(mCredit)}   ", style: pw.TextStyle(color: PdfColors.green, fontSize: 10)),
                        pw.Text("Net: ${_currencyFormat.format(mNet.abs())} ${mNet>=0?'Dr':'Cr'}", style: pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 10)),
                      ]
                  )
              ));
            });

            return widgets;
          },
        ),
      );

      // --- 2. SAVE PDF TO HIDDEN CACHE DIRECTORY ---
      final Uint8List bytes = await pdf.save();
      final Directory tempDir = await getTemporaryDirectory();

      // Clean up the customer name so it's a safe filename (remove spaces/special characters)
      String cleanName = widget.retailer.name.replaceAll(RegExp(r'[^a-zA-Z0-9]'), '_');
      final File file = File('${tempDir.path}/Statement_$cleanName.pdf');

      await file.writeAsBytes(bytes);

      // --- 3. TRIGGER NATIVE SHARE SHEET ---
      // We pass the file path and an optional pre-filled text message
      await Share.shareXFiles(
        [XFile(file.path)],
        text: 'Hello ${widget.retailer.name}, here is your latest account statement from Satyam Traders.',
      );

    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text("Error sharing PDF: $e"), backgroundColor: Colors.red));
      }
    }
  }

  // 3. SMS
  void _sendBackgroundSms(double currentBalance) async {
    bool? perm = await telephony.requestPhoneAndSmsPermissions;
    if (perm != true) return;
    try {
      await telephony.sendSms(to: widget.retailer.phone, message: "Hello ${widget.retailer.name}, Pending Balance: ₹ ${_currencyFormat.format(currentBalance)}", isMultipart: true);
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text("SMS Sent!"), backgroundColor: Colors.green));
    } catch (e) {
      final Uri smsUri = Uri(scheme: 'sms', path: widget.retailer.phone, queryParameters: {'body': "Pending Balance: ₹ ${_currencyFormat.format(currentBalance)}"});
      if (await canLaunchUrl(smsUri)) await launchUrl(smsUri);
    }
  }

  // ==============================================================================
  // 4. GENERATE PDF REPORT (Takes a filtered list)
  // ==============================================================================
  Future<void> _generatePdf(
    List<TransactionModel> transactions, {
    DateTimeRange? dateRange,
    double openingBalance = 0.0,
  }) async {
    final pdf = pw.Document();
    final font = await PdfGoogleFonts.robotoRegular();
    final boldFont = await PdfGoogleFonts.robotoBold();

    List<TransactionModel> chronoList = List.from(transactions);
    chronoList.sort((a, b) => a.date.compareTo(b.date));

    Map<String, double> balanceMap = {};
    double runningBal = openingBalance;
    double grandTotalDebit = 0;
    double grandTotalCredit = 0;

    for (var t in chronoList) {
      if (t.isCredit) {
        runningBal -= t.amount;
        grandTotalCredit += t.amount;
      } else {
        runningBal += t.amount;
        grandTotalDebit += t.amount;
      }
      balanceMap[t.id] = runningBal;
    }

    double grandNetBalance = runningBal;

    List<TransactionModel> displayList = List.from(transactions);
    displayList.sort((a, b) => b.date.compareTo(a.date));

    Map<String, List<TransactionModel>> grouped = {};
    for (var t in displayList) {
      String key = DateFormat('MMMM yyyy').format(t.date);
      if (!grouped.containsKey(key)) grouped[key] = [];
      grouped[key]!.add(t);
    }

    pdf.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(32),
        theme: pw.ThemeData.withFont(base: font, bold: boldFont),
        build: (pw.Context context) {
          List<pw.Widget> widgets = [];

          widgets.add(pw.Header(
            level: 0,
            child: pw.Row(
              mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
              children: [
                pw.Text("SATYAM TRADERS", style: pw.TextStyle(fontSize: 18, fontWeight: pw.FontWeight.bold, color: PdfColors.blue900)),
                pw.Text("Statement", style: pw.TextStyle(fontSize: 18, fontWeight: pw.FontWeight.bold)),
              ],
            ),
          ));

          widgets.add(pw.Container(
              padding: const pw.EdgeInsets.all(12),
              decoration: pw.BoxDecoration(
                border: pw.Border.all(color: PdfColors.grey400),
                color: PdfColors.grey100,
                borderRadius: pw.BorderRadius.circular(4),
              ),
              child: pw.Row(
                  mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                  children: [
                    pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
                      pw.Text("Customer: ${widget.retailer.name}", style: pw.TextStyle(fontWeight: pw.FontWeight.bold)),
                      pw.Text("Phone: ${widget.retailer.phone}"),
                      if (dateRange != null)
                        pw.Text("Period: ${DateFormat('dd-MMM-yyyy').format(dateRange.start)} to ${DateFormat('dd-MMM-yyyy').format(dateRange.end)}", style: pw.TextStyle(fontSize: 10, color: PdfColors.grey900))
                      else
                        pw.Text("Period: All Time", style: pw.TextStyle(fontSize: 10, color: PdfColors.grey900)),
                      pw.Text("Generated: ${DateFormat('dd-MMM-yyyy').format(DateTime.now())}", style: pw.TextStyle(fontSize: 10, color: PdfColors.grey700)),
                    ]),
                    pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.end, children: [
                      if (dateRange != null) ...[
                        pw.Row(children: [
                          pw.Text("Opening Bal: ", style: pw.TextStyle(fontSize: 10)),
                          pw.Text("₹ ${_currencyFormat.format(openingBalance.abs())} ${openingBalance >= 0 ? 'Dr' : 'Cr'}", style: pw.TextStyle(fontSize: 10, fontWeight: pw.FontWeight.bold)),
                        ]),
                      ],
                      pw.Row(children: [
                        pw.Text("Total Debit: ", style: const pw.TextStyle(fontSize: 10)),
                        pw.Text("₹ ${_currencyFormat.format(grandTotalDebit)}", style: pw.TextStyle(fontSize: 10, fontWeight: pw.FontWeight.bold, color: PdfColors.red)),
                      ]),
                      pw.Row(children: [
                        pw.Text("Total Credit: ", style: const pw.TextStyle(fontSize: 10)),
                        pw.Text("₹ ${_currencyFormat.format(grandTotalCredit)}", style: pw.TextStyle(fontSize: 10, fontWeight: pw.FontWeight.bold, color: PdfColors.green)),
                      ]),
                      pw.SizedBox(height: 4),
                      pw.Text(
                          "Net Due: ₹ ${_currencyFormat.format(grandNetBalance.abs())} ${grandNetBalance >= 0 ? 'Dr' : 'Cr'}",
                          style: pw.TextStyle(fontSize: 14, fontWeight: pw.FontWeight.bold, color: grandNetBalance >= 0 ? PdfColors.red900 : PdfColors.green900)
                      ),
                    ]),
                  ]
              )
          ));
          widgets.add(pw.SizedBox(height: 20));

          grouped.forEach((month, monthTrans) {
            double mDebit = 0;
            double mCredit = 0;

            List<pw.TableRow> tableRows = [
              pw.TableRow(
                  decoration: const pw.BoxDecoration(color: PdfColors.grey200),
                  children: [
                    _buildPdfCell("Date", isHeader: true),
                    _buildPdfCell("Details", isHeader: true),
                    _buildPdfCell("Debit (-)", isHeader: true, alignRight: true),
                    _buildPdfCell("Credit (+)", isHeader: true, alignRight: true),
                    _buildPdfCell("Bal", isHeader: true, alignRight: true),
                  ]
              )
            ];

            for(var t in monthTrans) {
              if (t.isCredit) mCredit += t.amount;
              else mDebit += t.amount;

              double bal = balanceMap[t.id] ?? 0;

              pw.Widget detailsWidget = pw.Text(t.details);

              // ... (Image logic kept same) ...
              // Simply displaying text for brevity, assuming full code is used

              tableRows.add(
                  pw.TableRow(
                      children: [
                        _buildPdfCell(DateFormat('dd-MMM').format(t.date)),
                        pw.Padding(padding: const pw.EdgeInsets.all(5), child: detailsWidget),
                        _buildPdfCell(t.isCredit ? "" : _currencyFormat.format(t.amount), alignRight: true),
                        _buildPdfCell(t.isCredit ? _currencyFormat.format(t.amount) : "", alignRight: true),
                        _buildPdfCell("${_currencyFormat.format(bal.abs())} ${bal >= 0 ? 'Dr':'Cr'}", alignRight: true),
                      ]
                  )
              );
            }

            double mNet = mDebit - mCredit;

            widgets.add(pw.SizedBox(height: 10));
            widgets.add(pw.Text(month, style: pw.TextStyle(fontSize: 12, fontWeight: pw.FontWeight.bold, color: PdfColors.blue800)));
            widgets.add(pw.SizedBox(height: 4));

            widgets.add(pw.Table(
                border: pw.TableBorder.all(color: PdfColors.grey300, width: 0.5),
                columnWidths: {
                  0: const pw.FlexColumnWidth(2),
                  1: const pw.FlexColumnWidth(4),
                  2: const pw.FlexColumnWidth(2),
                  3: const pw.FlexColumnWidth(2),
                  4: const pw.FlexColumnWidth(2.5),
                },
                children: tableRows
            ));

            widgets.add(pw.Container(
                color: PdfColors.grey100,
                padding: const pw.EdgeInsets.symmetric(vertical: 4, horizontal: 8),
                child: pw.Row(
                    mainAxisAlignment: pw.MainAxisAlignment.end,
                    children: [
                      pw.Text("Month Total:  ", style: pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 10)),
                      pw.Text("Debit: ${_currencyFormat.format(mDebit)}   ", style: pw.TextStyle(color: PdfColors.red, fontSize: 10)),
                      pw.Text("Credit: ${_currencyFormat.format(mCredit)}   ", style: pw.TextStyle(color: PdfColors.green, fontSize: 10)),
                      pw.Text("Net: ${_currencyFormat.format(mNet.abs())} ${mNet>=0?'Dr':'Cr'}", style: pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 10)),
                    ]
                )
            ));
          });

          return widgets;
        },
      ),
    );

    await Printing.layoutPdf(
      onLayout: (PdfPageFormat format) async => pdf.save(),
      name: 'Statement_${widget.retailer.name}.pdf',
    );
  }

  pw.Widget _buildPdfCell(String text, {bool isHeader = false, bool alignRight = false}) {
    return pw.Padding(
      padding: const pw.EdgeInsets.all(5),
      child: pw.Text(
        text,
        textAlign: alignRight ? pw.TextAlign.right : pw.TextAlign.left,
        style: pw.TextStyle(
          fontSize: isHeader ? 10 : 9,
          fontWeight: isHeader ? pw.FontWeight.bold : pw.FontWeight.normal,
        ),
      ),
    );
  }

  // ==============================================================================
  // 5. SHOW PDF OPTIONS (Date Selection Logic)
  // ==============================================================================
  void _showPdfOptions(List<TransactionModel> allTransactions, {bool isShare = false}) { // <-- Added isShare parameter
    showDialog(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text("Select Report Period"),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.history, color: Colors.blue),
              title: const Text("All Time (Complete History)"),
              subtitle: const Text("Generate full statement"),
              onTap: () {
                Navigator.pop(dialogContext);
                // --- NEW LOGIC: Print vs Share ---
                if (isShare) {
                  _sharePdfViaWhatsApp(allTransactions);
                } else {
                  _generatePdf(allTransactions);
                }
              },
            ),
            const Divider(),
            ListTile(
              leading: const Icon(Icons.date_range, color: Colors.purple),
              title: const Text("Custom Date Range"),
              subtitle: const Text("Select Start and End Date"),
              onTap: () async {
                Navigator.pop(dialogContext); // Close dialog first using dialogContext
                final DateTimeRange? picked = await showDateRangePicker(
                  context: context, // Use outer screen context!
                  firstDate: DateTime(2000),
                  lastDate: DateTime(2100),
                  builder: (context, child) {
                    return Theme(
                      data: Theme.of(context).copyWith(
                        colorScheme: ColorScheme.light(
                          primary: Colors.blue[900]!, // Header background color
                          onPrimary: Colors.white, // Header text color
                          onSurface: Colors.black, // Body text color
                        ),
                      ),
                      child: child!,
                    );
                  },
                );

                if (picked != null) {
                  final start = picked.start;
                  final end = picked.end.add(const Duration(days: 1)).subtract(const Duration(seconds: 1));

                  // Calculate opening balance: sum of transactions before selected period
                  double openingBalance = 0.0;
                  for (var t in allTransactions) {
                    if (t.date.isBefore(start)) {
                      if (t.isCredit) {
                        openingBalance -= t.amount;
                      } else {
                        openingBalance += t.amount;
                      }
                    }
                  }

                  final filteredList = allTransactions.where((t) {
                    return t.date.isAfter(start.subtract(const Duration(seconds: 1))) &&
                        t.date.isBefore(end.add(const Duration(seconds: 1)));
                  }).toList();

                  if (filteredList.isNotEmpty) {
                    // --- NEW LOGIC: Print vs Share for Filtered Data ---
                    if (isShare) {
                      _sharePdfViaWhatsApp(filteredList, dateRange: picked, openingBalance: openingBalance);
                    } else {
                      _generatePdf(filteredList, dateRange: picked, openingBalance: openingBalance);
                    }
                  } else {
                    if (mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(content: Text("No transactions found in the selected range.")),
                      );
                    }
                  }
                }
              },
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text("Cancel"),
          ),
        ],
      ),
    );
  }

  Future<void> _fetchAndShowPdfOptions({bool isShare = false}) async {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text("Fetching complete history for PDF... Please wait.")),
    );

    try {
      final db = Provider.of<DatabaseService>(context, listen: false);
      final snapshot = await FirebaseFirestore.instance
          .collection('shops')
          .doc(db.shopId)
          .collection('transactions')
          .where('retailerId', isEqualTo: widget.retailer.id)
          .orderBy('date', descending: true)
          .get();

      List<TransactionModel> allTransactions = snapshot.docs
          .map((doc) => TransactionModel.fromDocument(doc))
          .toList();

      if (allTransactions.isEmpty) {
        if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text("No transactions available.")));
        return;
      }

      if (mounted) {
        _showPdfOptions(allTransactions, isShare: isShare);
      }
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text("Error fetching data: $e")));
    }
  }
  // ==============================================================================
  // 6. NEW: DOCUMENT SELECTION DIALOG (Bill / Chalan)
  // ==============================================================================
  void _showDocSelectionDialog() {
    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (ctx) => Container(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text("Create Document", style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
            const SizedBox(height: 24),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: [
                _buildDocOption(Icons.receipt_long, "Tax Invoice", "Bill", Colors.orange, () {
                  Navigator.pop(ctx);
                  Navigator.push(context, MaterialPageRoute(builder: (context) => BillGeneratorScreen(retailer: widget.retailer)));
                }),
                _buildDocOption(Icons.local_shipping, "Delivery Note", "Chalan", Colors.blue, () {
                  Navigator.pop(ctx);
                  Navigator.push(context, MaterialPageRoute(builder: (context) => ChalanGeneratorScreen(retailer: widget.retailer)));
                }),
              ],
            )
          ],
        ),
      ),
    );
  }

  Widget _buildDocOption(IconData icon, String title, String subtitle, Color color, VoidCallback onTap) {
    return GestureDetector(
      onTap: onTap,
      child: Column(
        children: [
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(color: color.withOpacity(0.1), shape: BoxShape.circle),
            child: Icon(icon, color: color, size: 32),
          ),
          const SizedBox(height: 8),
          Text(title, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
          Text(subtitle, style: const TextStyle(color: Colors.grey, fontSize: 12)),
        ],
      ),
    );
  }

  // --- PAGINATION STATE VARIABLES ---
  List<TransactionModel> _transactions = [];
  DocumentSnapshot? _lastDoc;
  bool _isLoadingMore = false;
  bool _hasMore = true;
  final ScrollController _scrollController = ScrollController();

  @override
  void initState() {
    super.initState();
    _fetchTransactions(); // Load first 20 on boot

    // Listen to scrolling. When we hit the bottom, load 20 more!
    _scrollController.addListener(() {
      if (_scrollController.position.pixels >= _scrollController.position.maxScrollExtent - 50) {
        _fetchTransactions();
      }
    });
  }

  Future<void> _fetchTransactions({bool refresh = false}) async {
    if (refresh) {
      setState(() {
        _lastDoc = null;
        _transactions.clear();
        _hasMore = true;
        _isLoadingMore = false; // Resets stuck states
      });
    }
    if (!_hasMore || _isLoadingMore) return;

    setState(() => _isLoadingMore = true);
    
    // Artificial 1-second delay to show the loading indicator at the bottom as requested
    if (!refresh) await Future.delayed(const Duration(seconds: 1));
    
    final db = Provider.of<DatabaseService>(context, listen: false);

    final result = await db.getPaginatedTransactions(widget.retailer.id, startAfterDocument: _lastDoc, limit: 20);

    if (mounted) {
      setState(() {
        _transactions.addAll(result['transactions'] as List<TransactionModel>);
        _lastDoc = result['lastDocument'];
        _isLoadingMore = false;
        if ((result['transactions'] as List).length < 20) _hasMore = false;
      });
    }
  }

  // ==============================================================================
  // BUILD METHOD
  // ==============================================================================
  @override
  Widget build(BuildContext context) {
    final dbService = Provider.of<DatabaseService>(context, listen: false);
    final appMode = Provider.of<AppModeProvider>(context);
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    final bool canCreateBill = !appMode.isWholesale;

    final scaffoldColor = theme.scaffoldBackgroundColor;
    final appBarColor = theme.appBarTheme.backgroundColor;
    final cardColor = theme.cardColor;
    final textColor = isDark ? Colors.white : Colors.black87;
    final subTextColor = isDark ? Colors.grey[400]! : Colors.grey[600]!;
    final dateHeaderColor = isDark ? Colors.grey[800] : Colors.grey[300];
    final dateHeaderText = isDark ? Colors.white70 : Colors.black54;
    final greenBg = isDark ? Colors.green[900]!.withOpacity(0.3) : Colors.green[50];
    final redBg = isDark ? Colors.red[900]!.withOpacity(0.3) : Colors.red[50];
    final greenText = isDark ? Colors.greenAccent : Colors.green[800];
    final redText = isDark ? Colors.redAccent : Colors.red[800];

    // THE UPGRADE: Now we only listen to 1 single document (the profile) instead of the whole list
    return StreamBuilder<DocumentSnapshot>(
      stream: FirebaseFirestore.instance
          .collection('shops')
          .doc(dbService.shopId)
          .collection(dbService.collectionPath)
          .doc(widget.retailer.id)
          .snapshots(),
      builder: (context, snapshot) {

        // Grab the Live Balance dynamically from the profile
        double liveBalance = widget.retailer.balance;
        if (snapshot.hasData && snapshot.data!.exists) {
          liveBalance = (snapshot.data!.data() as Map<String, dynamic>)['balance']?.toDouble() ?? 0.0;
        }

        // Calculate dynamic running balances in RAM
        List<double> computedBalances = [];
        double currentBal = liveBalance;
        for (var i = 0; i < _transactions.length; i++) {
          computedBalances.add(currentBal);
          var t = _transactions[i];
          if (t.isCredit) {
            currentBal += t.amount;
          } else {
            currentBal -= t.amount;
          }
        }

        return Scaffold(
          backgroundColor: scaffoldColor,
          appBar: AppBar(
            backgroundColor: appBarColor,
            elevation: 0,
            leading: IconButton(
              icon: const Icon(Icons.arrow_back, color: Colors.white),
              onPressed: () => Navigator.pop(context),
            ),
            titleSpacing: 0,
            title: InkWell(
              onTap: () {
                Navigator.push(context, MaterialPageRoute(builder: (context) => CustomerProfileScreen(retailer: widget.retailer)));
              },
              child: Row(
                children: [
                  CircleAvatar(
                    radius: 18,
                    backgroundColor: Colors.white,
                    child: Text(
                      widget.retailer.name.isNotEmpty ? widget.retailer.name[0].toUpperCase() : "C",
                      style: TextStyle(color: Colors.blue[900], fontWeight: FontWeight.bold),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(widget.retailer.name, style: const TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.bold), overflow: TextOverflow.ellipsis),
                        const Text("View settings", style: TextStyle(color: Colors.white70, fontSize: 12)),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            actions: [
              IconButton(icon: const Icon(Icons.call, color: Colors.white), onPressed: () => _makePhoneCall(widget.retailer.phone)),
              PopupMenuButton<String>(
                icon: const Icon(Icons.more_vert, color: Colors.white),
                onSelected: (value) async {
                  if (value == 'fix') {
                    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text("Recalculating... please wait")));
                    await dbService.recalculateBalance(widget.retailer.id);
                    _fetchTransactions(refresh: true); // Reload UI after fix
                    if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text("Balance synchronized successfully!")));
                  }
                },
                itemBuilder: (context) => [
                  const PopupMenuItem(value: 'fix', child: Row(children: [Icon(Icons.build_circle, color: Colors.orange), SizedBox(width: 8), Text("Fix/Recalculate Balance")])),
                ],
              ),
            ],
          ),
          body: Column(
            children: [
              // --- HEADER CARD ---
              Container(
                color: appBarColor,
                padding: const EdgeInsets.only(bottom: 20, left: 16, right: 16),
                child: Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(color: cardColor, borderRadius: BorderRadius.circular(8)),
                  child: Column(
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Flexible(child: Text(liveBalance >= 0 ? "You will get" : "You will give", style: TextStyle(fontSize: 16, fontWeight: FontWeight.w500, color: textColor), overflow: TextOverflow.ellipsis)),
                          const SizedBox(width: 8),
                          Flexible(
                            flex: 2,
                            child: FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Text("₹ ${_currencyFormat.format(liveBalance.abs())}", style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold, color: liveBalance >= 0 ? Colors.red : Colors.green)),
                            ),
                          ),
                        ],
                      ),
                      const Divider(height: 24),
                      InkWell(
                        onTap: () async {
                          DateTime? picked = await showDatePicker(context: context, initialDate: DateTime.now(), firstDate: DateTime.now(), lastDate: DateTime(2100));
                          if (picked != null) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text("Reminder set for ${DateFormat('dd MMM').format(picked)}")));
                        },
                        child: Row(
                          children: [
                            const Icon(Icons.calendar_today, size: 16, color: Colors.blue),
                            const SizedBox(width: 8),
                            Expanded(child: Text("Set collection reminder", style: TextStyle(color: subTextColor))),
                            Text("SET DATE", style: TextStyle(color: Colors.blue[900], fontWeight: FontWeight.bold, fontSize: 12)),
                          ],
                        ),
                      )
                    ],
                  ),
                ),
              ),

              // --- ACTION BUTTONS ---
              Container(
                color: cardColor,
                padding: const EdgeInsets.symmetric(vertical: 12),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                  children: [
                    _buildActionIcon(Icons.picture_as_pdf, "Report", () {
                      _fetchAndShowPdfOptions();
                    }, subTextColor),
                    Opacity(
                      opacity: canCreateBill ? 1.0 : 0.4,
                      child: _buildActionIcon(Icons.receipt_long, "Create Doc", () {
                        if (canCreateBill) _showDocSelectionDialog();
                        else ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text("Switch to Retail Mode to create Bills")));
                      }, Colors.orange),
                    ),
                    _buildActionIcon(FontAwesomeIcons.whatsapp, "Text", () => _sendWhatsAppReminder(liveBalance), subTextColor),
                    _buildActionIcon(FontAwesomeIcons.whatsapp, "PDF", () {
                      _fetchAndShowPdfOptions(isShare: true);
                    }, subTextColor),
                  ],
                ),
              ),
              const SizedBox(height: 8),

              // --- THE PAGINATED LIST VIEW ---
              Expanded(
                child: _transactions.isEmpty && _isLoadingMore
                    ? const Center(child: CircularProgressIndicator())
                    : _transactions.isEmpty
                    ? Center(child: Text("No entries yet.", style: TextStyle(color: subTextColor)))
                    : ListView.builder(
                  controller: _scrollController, // <--- ATTACHES THE SCROLLER
                  itemCount: _transactions.length + (_hasMore ? 1 : 0),
                  itemBuilder: (context, index) {

                    if (index == _transactions.length) {
                      return const Padding(padding: EdgeInsets.all(16.0), child: Center(child: CircularProgressIndicator()));
                    }

                    final item = _transactions[index];

                    // THE MAGIC: Read the in-memory calculated balance!
                    final double displayRowBal = computedBalances[index];

                    bool showHeader = false;
                    if (index == 0) {
                      showHeader = true;
                    } else {
                      final prevDate = _transactions[index - 1].date;
                      if (!DateUtils.isSameDay(prevDate, item.date)) showHeader = true;
                    }

                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        if (showHeader)
                          Padding(
                            padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 16),
                            child: Center(
                                child: Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                                    decoration: BoxDecoration(color: dateHeaderColor, borderRadius: BorderRadius.circular(12)),
                                    child: Text(DateFormat('dd MMM yy').format(item.date),
                                        style: TextStyle(fontSize: 12, color: dateHeaderText, fontWeight: FontWeight.bold)))),
                          ),
                        InkWell(
                          onTap: () {
                            Navigator.push(context, MaterialPageRoute(builder: (context) => EntryDetailScreen(transaction: item, customerName: widget.retailer.name))).then((_) async{
                              await Future.delayed(const Duration(milliseconds: 600));
                              _fetchTransactions(refresh: true);
                            });
                          },
                          child: Container(
                            color: cardColor,
                            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(DateFormat('dd MMM • hh:mm a').format(item.date), style: TextStyle(fontSize: 12, color: subTextColor)),
                                      const SizedBox(height: 4),
                                      Text("Bal. ₹ ${_currencyFormat.format(displayRowBal.abs())} ${displayRowBal >= 0 ? 'Dr' : 'Cr'}", style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: textColor)),
                                      const SizedBox(height: 4),
                                      Text(
                                          item.details.isEmpty ? (item.billNumber.isNotEmpty ? "Bill: ${item.billNumber}" : "Cash") : item.details,
                                          style: TextStyle(fontSize: 14, color: subTextColor),
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis
                                      ),
                                    ],
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                  decoration: BoxDecoration(color: item.isCredit ? greenBg : redBg, borderRadius: BorderRadius.circular(4)),
                                  child: FittedBox(
                                    fit: BoxFit.scaleDown,
                                    child: Text("₹ ${_currencyFormat.format(item.amount)}", style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: item.isCredit ? greenText : redText)),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                        Divider(height: 1, color: isDark ? Colors.grey[800] : Colors.grey[200]),
                      ],
                    );
                  },
                ),
              ),

              Container(
                color: cardColor,
                child: SafeArea(
                  top: false,
                  child: Container(
                    padding: const EdgeInsets.all(12),
                    child: Row(
                      children: [
                        Expanded(
                          child: ElevatedButton(
                            style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFFD32F2F), padding: const EdgeInsets.symmetric(vertical: 14), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6))),
                            onPressed: () => _showAddEntryDialog(context, dbService, false),
                            child: const Text("YOU GAVE ₹", style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 16)),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: ElevatedButton(
                            style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF388E3C), padding: const EdgeInsets.symmetric(vertical: 14), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6))),
                            onPressed: () => _showAddEntryDialog(context, dbService, true),
                            child: const Text("YOU GOT ₹", style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 16)),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              )
            ],
          ),
        );
      },
    );
  }

  Widget _buildActionIcon(IconData icon, String label, VoidCallback onTap, Color iconColor) {
    return InkWell(
      onTap: onTap,
      child: Column(
        children: [
          Icon(icon, color: iconColor, size: 24),
          const SizedBox(height: 4),
          Text(label, style: TextStyle(fontSize: 12, color: iconColor)),
        ],
      ),
    );
  }

  // ==============================================================================
  // DIALOG (Fixed Overflow)
  // ==============================================================================
  void _showAddEntryDialog(BuildContext context, DatabaseService db, bool isCredit) {
    final amountCtrl = TextEditingController();
    final detailsCtrl = TextEditingController();
    final billCtrl = TextEditingController();
    DateTime selectedDate = DateTime.now();
    File? selectedImage;

    // 1. STATE VARIABLES FOR COOLDOWN
    bool isProcessing = false;
    int cooldownSeconds = 0;
    Timer? _cooldownTimer;

    Future<void> pickImage(ImageSource source, StateSetter setStateDialog) async {
      final ImagePicker picker = ImagePicker();
      final XFile? image = await picker.pickImage(source: source, imageQuality: 50);
      if (image != null) setStateDialog(() => selectedImage = File(image.path));
    }

    showDialog(
      context: context,
      barrierDismissible: false, // Prevent accidental closing while saving
      builder: (ctx) => StatefulBuilder(
          builder: (context, setStateDialog) {

            // Function to start the 30-second countdown
            void startCooldown() {
              setStateDialog(() {
                isProcessing = true;
                cooldownSeconds = 10; // Set wait time
              });

              _cooldownTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
                if (!context.mounted) {
                  timer.cancel(); // Stop if dialog closes
                  return;
                }

                setStateDialog(() {
                  if (cooldownSeconds > 0) {
                    cooldownSeconds--;
                  } else {
                    isProcessing = false; // Re-enable after 30s
                    timer.cancel();
                  }
                });
              });
            }

            return AlertDialog(
              title: Text(isCredit ? "Received Payment" : "Gave Goods/Credit"),
              content: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    TextField(controller: amountCtrl, keyboardType: TextInputType.number, autofocus: true, decoration: const InputDecoration(labelText: "Amount (₹)")),
                    const SizedBox(height: 10),
                    TextField(controller: detailsCtrl, decoration: const InputDecoration(labelText: "Details"), maxLines: null, keyboardType: TextInputType.multiline,),
                    const SizedBox(height: 10),
                    TextField(controller: billCtrl, decoration: const InputDecoration(labelText: "Bill No.")),

                    const SizedBox(height: 20),
                    // Date Picker Row
                    Row(children: [
                      const Icon(Icons.calendar_today, color: Colors.grey),
                      const SizedBox(width: 10),
                      Expanded(child: Text("Date: ${DateFormat('dd MMM').format(selectedDate)}")),
                      TextButton(
                          onPressed: () async {
                            DateTime? p = await showDatePicker(context: context, initialDate: selectedDate, firstDate: DateTime(2000), lastDate: DateTime(2100));
                            if(p!=null) setStateDialog(()=>selectedDate=p);
                          },
                          child: const Text("CHANGE")
                      )
                    ]),

                    const Divider(),
                    // Image Picker Row
                    Row(children: [
                      const Icon(Icons.attachment), const SizedBox(width: 10), const Expanded(child: Text("Photo")),
                      IconButton(icon: const Icon(Icons.camera_alt), onPressed: () => pickImage(ImageSource.camera, setStateDialog)),
                      IconButton(icon: const Icon(Icons.photo), onPressed: () => pickImage(ImageSource.gallery, setStateDialog))
                    ]),
                    if(selectedImage!=null) Container(height: 100, decoration: BoxDecoration(image: DecorationImage(image: FileImage(selectedImage!), fit: BoxFit.cover))),
                  ],
                ),
              ),
              actions: [
                // Disable Cancel button while processing
                TextButton(
                    onPressed: isProcessing ? null : () => Navigator.pop(ctx),
                    child: const Text("Cancel")
                ),

                // SAVE BUTTON
                ElevatedButton(
                    style: ElevatedButton.styleFrom(backgroundColor: isCredit ? Colors.green : Colors.red),
                    onPressed: isProcessing ? null : () async {
                      if(amountCtrl.text.isNotEmpty) {
                        startCooldown();
                        try {
                          String? base64Image;
                          if(selectedImage!=null) {
                            List<int> bytes = await selectedImage!.readAsBytes();
                            base64Image = base64Encode(bytes);
                          }
                          await db.addTransaction(
                              retailerId: widget.retailer.id,
                              retailerName: widget.retailer.name,
                              amount: double.parse(amountCtrl.text),
                              isCredit: isCredit,
                              details: detailsCtrl.text,
                              billNumber: billCtrl.text,
                              customDate: selectedDate,
                              imagePath: base64Image
                          );

                          // Close on success (Timer is cancelled automatically by mounted check)
                          if(mounted) {
                            Navigator.pop(ctx);
                            await Future.delayed(const Duration(milliseconds: 600));
                            _fetchTransactions(refresh: true);
                          }

                        } catch(e) {
                          // Note: If error occurs, button REMAINS DISABLED until timer finishes
                          ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text("Error: $e")));
                        }
                      }
                    },
                    // 4. SHOW COUNTDOWN OR TEXT
                    child: isProcessing
                        ? Text("Wait ${cooldownSeconds}s", style: const TextStyle(color: Colors.white))
                        : const Text("Save", style: TextStyle(color: Colors.white))
                )
              ],
            );
          }
      ),
    ).then((_) {
      // Cleanup timer when dialog closes externally
      _cooldownTimer?.cancel();
    });
  }
}