import 'dart:io';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:satyam_nursery_and_traders/screens/retailers/widgets/CustomerDetailScreen.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:satyam_nursery_and_traders/models/retailer_model.dart';
import 'package:satyam_nursery_and_traders/services/database_service.dart';
import 'package:intl/intl.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';

// --- PDF IMPORTS ---
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';

class RetailerScreen extends StatefulWidget {
  const RetailerScreen({super.key});

  @override
  State<RetailerScreen> createState() => _RetailerScreenState();
}

class _RetailerScreenState extends State<RetailerScreen> {
  String _searchQuery = "";

  // --- HELPER: Launch WhatsApp ---
  void _launchWhatsApp(String phone, double amount, String name) async {
    String cleanPhone = phone.replaceAll(RegExp(r'\D'), '');
    if (!cleanPhone.startsWith('91')) cleanPhone = '91$cleanPhone';

    String message = "Namaste! Yeh Satyam Nursery ki taraf se ek reminder hai. "
        "Aapki bakaya rashi ₹${amount.toStringAsFixed(0)} hai. "
        "Kripya jald se jald iska bhugtan karein.";

    Uri url;
    if (Platform.isAndroid) {
      url = Uri.parse("whatsapp://send?phone=$cleanPhone&text=${Uri.encodeComponent(message)}");
    } else {
      url = Uri.parse("https://wa.me/$cleanPhone?text=${Uri.encodeComponent(message)}");
    }

    if (await canLaunchUrl(url)) {
      await launchUrl(url);
    } else {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text("Could not open WhatsApp")));
    }
  }

  // --- HELPER: Time Ago ---
  String _timeAgo(DateTime date) {
    Duration diff = DateTime.now().difference(date);
    if (diff.inDays > 365) return "${(diff.inDays / 365).floor()}y ago";
    if (diff.inDays > 30) return "${(diff.inDays / 30).floor()}mo ago";
    if (diff.inDays > 0) return "${diff.inDays}d ago";
    if (diff.inHours > 0) return "${diff.inHours}h ago";
    if (diff.inMinutes > 0) return "${diff.inMinutes}m ago";
    return "Just now";
  }

  // ==============================================================================
  // PDF REPORT GENERATOR (Customer List Report)
  // ==============================================================================
  Future<void> _generateCustomerListReport(List<RetailerModel> retailers) async {
    final pdf = pw.Document();
    final font = await PdfGoogleFonts.robotoRegular();
    final boldFont = await PdfGoogleFonts.robotoBold();

    // 1. Calculate Totals
    double totalYouGet = 0;
    double totalYouGive = 0;

    for (var r in retailers) {
      if (r.balance > 0) totalYouGet += r.balance;
      if (r.balance < 0) totalYouGive += r.balance.abs();
    }

    // Sort Alphabetically for the report (easier to find names in PDF)
    List<RetailerModel> sortedList = List.from(retailers);
    sortedList.sort((a, b) => a.name.compareTo(b.name));

    pdf.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(32),
        theme: pw.ThemeData.withFont(base: font, bold: boldFont),
        build: (pw.Context context) {
          return [
            // --- HEADER ---
            pw.Text("SATYAM TRADERS WHOLESALE", style: pw.TextStyle(fontSize: 18, fontWeight: pw.FontWeight.bold, color: PdfColors.blue900)),
            pw.SizedBox(height: 10),

            // --- SUMMARY SECTION ---
            pw.Row(
                mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                children: [
                  pw.Column(
                      crossAxisAlignment: pw.CrossAxisAlignment.start,
                      children: [
                        pw.Text("You'll Get", style: const pw.TextStyle(color: PdfColors.grey700)),
                        pw.Text("₹ ${NumberFormat('#,##,###').format(totalYouGet)}", style: pw.TextStyle(fontSize: 20, fontWeight: pw.FontWeight.bold, color: PdfColors.green)),
                      ]
                  ),
                  pw.Column(
                      crossAxisAlignment: pw.CrossAxisAlignment.end,
                      children: [
                        pw.Text("No. of Customers: ${retailers.length} (All)", style: pw.TextStyle(fontWeight: pw.FontWeight.bold)),
                        pw.Text("Report Date: ${DateFormat('dd MMM yyyy').format(DateTime.now())}", style: const pw.TextStyle(fontSize: 10, color: PdfColors.grey700)),
                      ]
                  ),
                ]
            ),
            pw.SizedBox(height: 20),

            // --- TABLE ---
            pw.Table(
              border: pw.TableBorder.all(color: PdfColors.grey300, width: 0.5),
              columnWidths: {
                0: const pw.FlexColumnWidth(3), // Name
                1: const pw.FlexColumnWidth(2), // Details (Phone)
                2: const pw.FlexColumnWidth(2), // You'll Get
                3: const pw.FlexColumnWidth(2), // You'll Give
              },
              children: [
                // Table Header
                pw.TableRow(
                  decoration: const pw.BoxDecoration(color: PdfColors.grey200),
                  children: [
                    _buildPdfCell("Name", isHeader: true),
                    _buildPdfCell("Details", isHeader: true),
                    _buildPdfCell("You'll Get", isHeader: true, alignRight: true),
                    _buildPdfCell("You'll Give", isHeader: true, alignRight: true),
                  ],
                ),
                // Table Data
                ...sortedList.map((r) {
                  return pw.TableRow(
                    children: [
                      _buildPdfCell(r.name),
                      _buildPdfCell(r.phone),
                      _buildPdfCell(r.balance > 0 ? NumberFormat('#,##,###').format(r.balance) : "", alignRight: true, color: PdfColors.red900),
                      _buildPdfCell(r.balance < 0 ? NumberFormat('#,##,###').format(r.balance.abs()) : "", alignRight: true, color: PdfColors.green900),
                    ],
                  );
                }).toList(),
              ],
            ),

            // --- FOOTER SUMMARY ---
            pw.SizedBox(height: 10),
            pw.Container(
                alignment: pw.Alignment.centerRight,
                child: pw.Column(
                    crossAxisAlignment: pw.CrossAxisAlignment.end,
                    children: [
                      pw.Text("Total You'll Give: ₹ ${NumberFormat('#,##,###').format(totalYouGive)}", style: pw.TextStyle(color: PdfColors.green900)),
                      pw.Text("Total You'll Get: ₹ ${NumberFormat('#,##,###').format(totalYouGet)}", style: pw.TextStyle(fontWeight: pw.FontWeight.bold, color: PdfColors.red900)),
                    ]
                )
            )
          ];
        },
      ),
    );

    // Share/Print
    await Printing.layoutPdf(
      onLayout: (PdfPageFormat format) async => pdf.save(),
      name: 'Customer_List_Report.pdf',
    );
  }

  pw.Widget _buildPdfCell(String text, {bool isHeader = false, bool alignRight = false, PdfColor? color}) {
    return pw.Padding(
      padding: const pw.EdgeInsets.all(6),
      child: pw.Text(
        text,
        textAlign: alignRight ? pw.TextAlign.right : pw.TextAlign.left,
        style: pw.TextStyle(
          fontSize: isHeader ? 10 : 9,
          fontWeight: isHeader ? pw.FontWeight.bold : pw.FontWeight.normal,
          color: color ?? PdfColors.black,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final dbService = Provider.of<DatabaseService>(context);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final primaryColor = isDark ? Colors.blueAccent : Colors.blue[900];

    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,

      body: StreamBuilder<List<RetailerModel>>(
        stream: dbService.getRetailers(),
        builder: (context, snapshot) {
          if (!snapshot.hasData) return const Center(child: CircularProgressIndicator());

          final allRetailers = snapshot.data!;

          // =========================================================
          // SORTING LOGIC: Newest Transaction First (Descending)
          // =========================================================
          allRetailers.sort((a, b) {
            final dateA = a.lastTransactionDate;
            final dateB = b.lastTransactionDate;

            // Handle nulls (No transaction yet) -> Move to bottom
            if (dateA == null && dateB == null) return 0;
            if (dateA == null) return 1;
            if (dateB == null) return -1;

            // Compare dates (B compares to A for descending)
            return dateB.compareTo(dateA);
          });
          // =========================================================

          // 1. CALCULATE TOTALS
          double totalYouGive = 0; // Green (Negative Balance)
          double totalYouGet = 0; // Red (Positive Balance)

          for (var r in allRetailers) {
            if (r.balance < 0) totalYouGive += r.balance.abs();
            if (r.balance > 0) totalYouGet += r.balance;
          }

          // 2. FILTER LIST
          final filteredList = allRetailers
              .where((r) => r.name.toLowerCase().contains(_searchQuery.toLowerCase()) || r.phone.contains(_searchQuery))
              .toList();

          return Column(
            children: [
              // --- TOP DASHBOARD SECTION ---
              Container(
                width: double.infinity,
                padding: const EdgeInsets.fromLTRB(16, 10, 16, 20),
                decoration: BoxDecoration(
                  color: Theme.of(context).appBarTheme.backgroundColor,
                  borderRadius: const BorderRadius.only(
                    bottomLeft: Radius.circular(20),
                    bottomRight: Radius.circular(20),
                  ),
                ),
                child: Column(
                  children: [
                    // Summary Card
                    Container(
                      padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 10),
                      decoration: BoxDecoration(
                        color: isDark ? Colors.grey[800] : Colors.white,
                        borderRadius: BorderRadius.circular(12),
                        boxShadow: [
                          BoxShadow(color: Colors.black.withOpacity(0.1), blurRadius: 8, offset: const Offset(0, 4)),
                        ],
                      ),
                      child: IntrinsicHeight(
                        child: Row(
                          children: [
                            // YOU WILL GIVE (GREEN)
                            Expanded(
                              child: Column(
                                children: [
                                  Text("You will give", style: TextStyle(color: Colors.grey[600], fontSize: 12, fontWeight: FontWeight.bold)),
                                  const SizedBox(height: 4),
                                  Text("₹ ${NumberFormat('#,##,###').format(totalYouGive)}", style: const TextStyle(color: Colors.green, fontSize: 18, fontWeight: FontWeight.bold)),
                                ],
                              ),
                            ),
                            const VerticalDivider(thickness: 1, color: Colors.grey),
                            // YOU WILL GET (RED)
                            Expanded(
                              child: Column(
                                children: [
                                  Text("You will get", style: TextStyle(color: Colors.grey[600], fontSize: 12, fontWeight: FontWeight.bold)),
                                  const SizedBox(height: 4),
                                  Text("₹ ${NumberFormat('#,##,###').format(totalYouGet)}", style: const TextStyle(color: Colors.red, fontSize: 18, fontWeight: FontWeight.bold)),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),

                    // --- VIEW REPORTS BUTTON (UPDATED) ---
                    GestureDetector(
                      onTap: () {
                        if (allRetailers.isNotEmpty) {
                          ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text("Generating Report...")));
                          _generateCustomerListReport(allRetailers);
                        } else {
                          ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text("No customers to report.")));
                        }
                      },
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(Icons.picture_as_pdf, color: isDark ? Colors.white70 : Colors.blue[100], size: 16),
                          const SizedBox(width: 6),
                          Text("View Reports", style: TextStyle(color: isDark ? Colors.white : Colors.white, fontWeight: FontWeight.w500)),
                          const Icon(Icons.arrow_forward_ios, color: Colors.white54, size: 12),
                        ],
                      ),
                    ),
                  ],
                ),
              ),

              // --- SEARCH BAR ---
              Padding(
                padding: const EdgeInsets.all(12.0),
                child: Row(
                  children: [
                    Expanded(
                      child: Container(
                        height: 45,
                        decoration: BoxDecoration(
                          color: isDark ? Colors.grey[800] : Colors.white,
                          borderRadius: BorderRadius.circular(25),
                          border: Border.all(color: Colors.grey.shade300),
                        ),
                        child: TextField(
                          onChanged: (val) => setState(() => _searchQuery = val),
                          style: TextStyle(color: isDark ? Colors.white : Colors.black),
                          decoration: InputDecoration(
                            hintText: "Search Customer",
                            hintStyle: TextStyle(color: Colors.grey[500], fontSize: 14),
                            prefixIcon: Icon(Icons.search, color: primaryColor),
                            border: InputBorder.none,
                            contentPadding: const EdgeInsets.symmetric(vertical: 10),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Container(
                      height: 45,
                      width: 45,
                      decoration: BoxDecoration(
                        color: isDark ? Colors.grey[800] : Colors.white,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: Colors.grey.shade300),
                      ),
                      child: Icon(Icons.filter_list, color: primaryColor),
                    ),
                  ],
                ),
              ),

              // --- CUSTOMER LIST ---
              Expanded(
                child: filteredList.isEmpty
                    ? Center(child: Text("No customers found", style: TextStyle(color: Colors.grey[500])))
                    : ListView.builder(
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  itemCount: filteredList.length,
                  itemBuilder: (context, index) {
                    final retailer = filteredList[index];
                    bool isPositive = retailer.balance > 0; // Red (Get)
                    bool isNegative = retailer.balance < 0; // Green (Give)

                    return Card(
                      color: Theme.of(context).cardColor,
                      elevation: 0.5,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                      margin: const EdgeInsets.only(bottom: 8),
                      child: InkWell(
                        onTap: () {
                          Navigator.push(
                            context,
                            MaterialPageRoute(builder: (context) => CustomerDetailScreen(retailer: retailer)),
                          );
                        },
                        child: Padding(
                          padding: const EdgeInsets.all(12.0),
                          child: Row(
                            children: [
                              CircleAvatar(
                                radius: 22,
                                backgroundColor: isDark ? Colors.blueAccent.withOpacity(0.2) : Colors.blue[50],
                                child: Text(
                                  retailer.name.isNotEmpty ? retailer.name[0].toUpperCase() : "C",
                                  style: TextStyle(fontWeight: FontWeight.bold, color: primaryColor, fontSize: 18),
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      retailer.name,
                                      style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15, color: isDark ? Colors.white : Colors.black87),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                    const SizedBox(height: 4),
                                    Row(
                                      children: [
                                        Icon(Icons.access_time, size: 12, color: Colors.grey[500]),
                                        const SizedBox(width: 4),
                                        Text(
                                          retailer.lastTransactionDate != null ? _timeAgo(retailer.lastTransactionDate!) : "New",
                                          style: TextStyle(fontSize: 12, color: Colors.grey[500]),
                                        ),
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                              Column(
                                crossAxisAlignment: CrossAxisAlignment.end,
                                children: [
                                  Text(
                                    "₹ ${NumberFormat('#,##,###').format(retailer.balance.abs())}",
                                    style: TextStyle(
                                      fontWeight: FontWeight.bold,
                                      fontSize: 16,
                                      color: isPositive ? Colors.red : (isNegative ? Colors.green : Colors.grey),
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  if (isPositive)
                                    InkWell(
                                      onTap: () => _launchWhatsApp(retailer.phone, retailer.balance, retailer.name),
                                      child: Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          FaIcon(FontAwesomeIcons.whatsapp, size: 14, color: primaryColor),
                                          const SizedBox(width: 4),
                                          Text("REMIND >", style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: primaryColor)),
                                        ],
                                      ),
                                    )
                                  else if (isNegative)
                                    const Text("Advance", style: TextStyle(fontSize: 11, color: Colors.green, fontWeight: FontWeight.bold))
                                  else
                                    const Text("Settled", style: TextStyle(fontSize: 11, color: Colors.grey)),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ),
            ],
          );
        },
      ),

      floatingActionButton: FloatingActionButton.extended(
        heroTag: null,
        backgroundColor: Colors.red[800],
        icon: const Icon(Icons.person_add, color: Colors.white),
        label: const Text("ADD CUSTOMER", style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
        onPressed: () => _showAddRetailerDialog(context, dbService),
      ),
    );
  }

  void _showAddRetailerDialog(BuildContext context, DatabaseService db) {
    final nameCtrl = TextEditingController();
    final phoneCtrl = TextEditingController();
    final addressCtrl = TextEditingController();

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text("Add New Customer"),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(controller: nameCtrl, decoration: const InputDecoration(labelText: "Name", icon: Icon(Icons.person))),
            TextField(controller: phoneCtrl, keyboardType: TextInputType.phone, decoration: const InputDecoration(labelText: "Phone Number", icon: Icon(Icons.phone))),
            TextField(controller: addressCtrl, decoration: const InputDecoration(labelText: "Address", icon: Icon(Icons.location_on))),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text("Cancel")),
          ElevatedButton(
            onPressed: () {
              if (nameCtrl.text.isNotEmpty && phoneCtrl.text.isNotEmpty) {
                db.addRetailer(nameCtrl.text, phoneCtrl.text, addressCtrl.text);
                Navigator.pop(ctx);
                ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text("Customer Added!")));
              }
            },
            child: const Text("Save"),
          ),
        ],
      ),
    );
  }
}