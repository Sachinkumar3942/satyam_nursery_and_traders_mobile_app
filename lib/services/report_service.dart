import 'dart:io';
import 'package:intl/intl.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import 'package:satyam_nursery_and_traders/models/retailer_model.dart';
import 'package:satyam_nursery_and_traders/models/transaction_model.dart';

class ReportService {

  // --- 1. Customer List Report ---
  static Future<void> generateCustomerListReport(List<RetailerModel> retailers) async {
    final pdf = pw.Document();
    final font = await PdfGoogleFonts.robotoRegular();
    final boldFont = await PdfGoogleFonts.robotoBold();

    double totalYouGet = 0;
    double totalYouGive = 0;

    for (var r in retailers) {
      if (r.balance > 0) totalYouGet += r.balance;
      if (r.balance < 0) totalYouGive += r.balance.abs();
    }

    List<RetailerModel> sortedList = List.from(retailers);
    sortedList.sort((a, b) => a.name.compareTo(b.name));

    pdf.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(32),
        theme: pw.ThemeData.withFont(base: font, bold: boldFont),
        build: (pw.Context context) {
          return [
            pw.Text("SATYAM TRADERS - CUSTOMER REPORT", style: pw.TextStyle(fontSize: 18, fontWeight: pw.FontWeight.bold, color: PdfColors.blue900)),
            pw.SizedBox(height: 10),
            pw.Row(
                mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                children: [
                  pw.Text("Total Market Dues (You Get):", style: const pw.TextStyle(fontSize: 12)),
                  pw.Text("₹ ${NumberFormat('#,##,###').format(totalYouGet)}", style: pw.TextStyle(fontSize: 14, fontWeight: pw.FontWeight.bold, color: PdfColors.red)),
                ]
            ),
            pw.Row(
                mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                children: [
                  pw.Text("Total Advances (You Give):", style: const pw.TextStyle(fontSize: 12)),
                  pw.Text("₹ ${NumberFormat('#,##,###').format(totalYouGive)}", style: pw.TextStyle(fontSize: 14, fontWeight: pw.FontWeight.bold, color: PdfColors.green)),
                ]
            ),
            pw.SizedBox(height: 20),
            pw.Table(
              border: pw.TableBorder.all(color: PdfColors.grey300, width: 0.5),
              columnWidths: {0: const pw.FlexColumnWidth(3), 1: const pw.FlexColumnWidth(2), 2: const pw.FlexColumnWidth(2)},
              children: [
                pw.TableRow(decoration: const pw.BoxDecoration(color: PdfColors.grey200), children: [
                  _cell("Name", isHeader: true),
                  _cell("Phone", isHeader: true),
                  _cell("Balance", isHeader: true, alignRight: true),
                ]),
                ...sortedList.map((r) {
                  return pw.TableRow(children: [
                    _cell(r.name),
                    _cell(r.phone),
                    _cell(
                        "₹ ${r.balance.abs().toStringAsFixed(0)} ${r.balance >= 0 ? 'Dr' : 'Cr'}",
                        alignRight: true,
                        color: r.balance >= 0 ? PdfColors.red900 : PdfColors.green900
                    ),
                  ]);
                }).toList(),
              ],
            ),
          ];
        },
      ),
    );

    await Printing.layoutPdf(onLayout: (format) => pdf.save(), name: 'Customer_Report.pdf');
  }

  // --- 2. Customer Transactions Ledger Report ---
  static Future<void> generateTransactionsReport({
    required List<TransactionModel> transactions,
    required DateTime startDate,
    required DateTime endDate,
    required double totalYouGave,
    required double totalYouGot,
    required double netBalance,
  }) async {
    final pdf = pw.Document();
    final font = await PdfGoogleFonts.robotoRegular();
    final boldFont = await PdfGoogleFonts.robotoBold();

    // Sort transactions chronologically for the ledger
    List<TransactionModel> chronoList = List.from(transactions);
    chronoList.sort((a, b) => a.date.compareTo(b.date));

    pdf.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(32),
        theme: pw.ThemeData.withFont(base: font, bold: boldFont),
        build: (pw.Context context) {
          return [
            pw.Text("SATYAM TRADERS - TRANSACTIONS REPORT", style: pw.TextStyle(fontSize: 16, fontWeight: pw.FontWeight.bold, color: PdfColors.blue900)),
            pw.SizedBox(height: 5),
            pw.Text("Period: ${DateFormat('dd-MMM-yyyy').format(startDate)} to ${DateFormat('dd-MMM-yyyy').format(endDate)}", style: const pw.TextStyle(fontSize: 10, color: PdfColors.grey700)),
            pw.SizedBox(height: 15),
            pw.Container(
              padding: const pw.EdgeInsets.all(10),
              decoration: pw.BoxDecoration(
                border: pw.Border.all(color: PdfColors.grey400),
                color: PdfColors.grey100,
                borderRadius: pw.BorderRadius.circular(4),
              ),
              child: pw.Row(
                mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                children: [
                  pw.Column(
                    crossAxisAlignment: pw.CrossAxisAlignment.start,
                    children: [
                      pw.Text("Total Entries: ${transactions.length}", style: pw.TextStyle(fontSize: 10, fontWeight: pw.FontWeight.bold)),
                      pw.SizedBox(height: 4),
                      pw.Text(
                        "Net Balance: ₹ ${NumberFormat('#,##,###').format(netBalance.abs())} ${netBalance >= 0 ? 'You Got' : 'You Gave'}",
                        style: pw.TextStyle(fontSize: 12, fontWeight: pw.FontWeight.bold, color: netBalance >= 0 ? PdfColors.green900 : PdfColors.red900)
                      ),
                    ]
                  ),
                  pw.Column(
                    crossAxisAlignment: pw.CrossAxisAlignment.end,
                    children: [
                      pw.Text("You Gave: ₹ ${NumberFormat('#,##,###').format(totalYouGave)}", style: pw.TextStyle(fontSize: 10, color: PdfColors.red900)),
                      pw.SizedBox(height: 2),
                      pw.Text("You Got: ₹ ${NumberFormat('#,##,###').format(totalYouGot)}", style: pw.TextStyle(fontSize: 10, color: PdfColors.green900)),
                    ]
                  )
                ]
              )
            ),
            pw.SizedBox(height: 15),
            pw.Table(
              border: pw.TableBorder.all(color: PdfColors.grey300, width: 0.5),
              columnWidths: {
                0: const pw.FlexColumnWidth(2.5),
                1: const pw.FlexColumnWidth(4.5),
                2: const pw.FlexColumnWidth(2.5),
                3: const pw.FlexColumnWidth(2.5),
              },
              children: [
                pw.TableRow(
                  decoration: const pw.BoxDecoration(color: PdfColors.grey200),
                  children: [
                    _cell("Date/Time", isHeader: true),
                    _cell("Customer / Details", isHeader: true),
                    _cell("You Gave (-)", isHeader: true, alignRight: true),
                    _cell("You Got (+)", isHeader: true, alignRight: true),
                  ]
                ),
                ...chronoList.map((t) {
                  return pw.TableRow(
                    children: [
                      _cell(DateFormat('dd-MMM-yy\nhh:mm a').format(t.date)),
                      pw.Padding(
                        padding: const pw.EdgeInsets.all(6),
                        child: pw.Column(
                          crossAxisAlignment: pw.CrossAxisAlignment.start,
                          children: [
                            pw.Text(t.retailerName, style: pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 8)),
                            if (t.billNumber.isNotEmpty) pw.Text("Bill: ${t.billNumber}", style: const pw.TextStyle(fontSize: 7)),
                            pw.Text(t.details, style: const pw.TextStyle(fontSize: 7, color: PdfColors.grey700)),
                          ]
                        )
                      ),
                      _cell(t.isCredit ? "" : NumberFormat('#,##,###').format(t.amount), alignRight: true, color: PdfColors.red900),
                      _cell(t.isCredit ? NumberFormat('#,##,###').format(t.amount) : "", alignRight: true, color: PdfColors.green900),
                    ]
                  );
                }).toList()
              ]
            )
          ];
        }
      )
    );

    await Printing.layoutPdf(onLayout: (format) => pdf.save(), name: 'Customer_Transactions_Report.pdf');
  }

  static pw.Widget _cell(String text, {bool isHeader = false, bool alignRight = false, PdfColor? color}) {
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
}