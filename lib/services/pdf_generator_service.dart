import 'dart:convert';
import 'package:intl/intl.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import 'package:satyam_nursery_and_traders/providers/invoice_settings_provider.dart';

class PdfGeneratorService {
  static Future<pw.Document> generateInvoice({
    required InvoiceSettingsProvider settings,
    required String shopName,
    required String shopAddress,
    required String shopPhone,
    required String billNo,
    required String customerName,
    required String customerPhone,
    required String customerAddress,
    required DateTime date,
    required List<Map<String, dynamic>> items,
    required double subTotal,
    required double extraCharges,
    required double discount,
    required double grandTotal,
    required double paid,
    required double due,
    double previousBalance = 0.0,
    int copiesPerPage = 1,
  }) async {
    final pdf = pw.Document();

    final font = await PdfGoogleFonts.openSansRegular();
    final boldFont = await PdfGoogleFonts.openSansBold();
    final italicFont = await PdfGoogleFonts.openSansItalic();
    final iconFont = await PdfGoogleFonts.materialIcons();
    final fallbackFont = await PdfGoogleFonts.robotoRegular();

    pw.MemoryImage? tcImage;
    if (settings.tcImageBase64.isNotEmpty) {
      try { tcImage = pw.MemoryImage(base64Decode(settings.tcImageBase64)); } catch (e) {}
    }

    pw.MemoryImage? sigImage;
    if (settings.signatureImageBase64.isNotEmpty) {
      try { sigImage = pw.MemoryImage(base64Decode(settings.signatureImageBase64)); } catch (e) {}
    }

    final PdfPageFormat roll50mm = PdfPageFormat(50 * PdfPageFormat.mm, double.infinity, marginAll: 2 * PdfPageFormat.mm);

    // ==========================================
    // THERMAL PRINTER LOGIC
    // ==========================================
    if (settings.isThermalPrinter) {
      pdf.addPage(
        pw.Page(
          pageFormat: roll50mm,
          margin: const pw.EdgeInsets.all(2),
          theme: pw.ThemeData.withFont(base: font, bold: boldFont, italic: italicFont, fontFallback: [fallbackFont]),
          build: (context) {
            return _buildThermalLayout(settings, shopName, shopPhone, billNo, customerName, date, items, subTotal, extraCharges, discount, grandTotal, paid, due, tcImage, sigImage);
          },
        ),
      );
      return pdf;
    }

    // ==========================================
    // SMART PAGINATION LOGIC (A4 PORTRAIT / LANDSCAPE)
    // ==========================================
    List<Map<String, dynamic>> validItems = items.where((e) => e['name'].text.isNotEmpty).toList();

    // Calculate maximum rows a page can hold.
    int maxMiddleRows = (copiesPerPage == 2) ? 12 : 25;
    int maxLastRows = (copiesPerPage == 2) ? 5 : 15;

    List<List<Map<String, dynamic>>> chunks = [];
    if (validItems.isEmpty) {
      chunks.add([]);
    } else {
      int idx = 0;
      while (idx < validItems.length) {
        int remaining = validItems.length - idx;

        // --- NEW STRICT MATH: NEVER LEAVE AN EMPTY FOOTER PAGE ---
        if (remaining <= maxLastRows) {
          // Fits perfectly on the final page with the footer
          chunks.add(validItems.sublist(idx, idx + remaining));
          idx += remaining;
        } else if (remaining <= maxMiddleRows) {
          // Fits on this page, but blocks the footer.
          // Move exactly 1 item to the last page so the footer page isn't completely empty!
          int takeAmount = remaining - 1;
          chunks.add(validItems.sublist(idx, idx + takeAmount));
          idx += takeAmount;
        } else {
          // Overflows completely. Take maximum allowed and continue.
          chunks.add(validItems.sublist(idx, idx + maxMiddleRows));
          idx += maxMiddleRows;
        }
      }
    }

    // Generate Pages Iteratively
    for (int pageIndex = 0; pageIndex < chunks.length; pageIndex++) {
      var chunk = chunks[pageIndex];
      bool isLastPage = (pageIndex == chunks.length - 1);
      int targetRows = isLastPage ? maxLastRows : maxMiddleRows;
      int extraRows = targetRows - chunk.length;
      if (extraRows < 0) extraRows = 0;
      int startIndex = pageIndex * maxMiddleRows;

      // --- 2 COPIES: LANDSCAPE SIDE-BY-SIDE ---
      if (copiesPerPage == 2) {
        pdf.addPage(
            pw.Page(
                pageFormat: PdfPageFormat.a4.landscape,
                margin: const pw.EdgeInsets.all(15),
                theme: pw.ThemeData.withFont(base: font, bold: boldFont, italic: italicFont, fontFallback: [fallbackFont]),
                build: (context) {
                  return pw.Row(
                      crossAxisAlignment: pw.CrossAxisAlignment.start,
                      children: [
                        pw.Expanded(child: _buildBillBlock(settings, shopName, shopAddress, shopPhone, billNo, customerName, customerPhone, customerAddress, date, chunk, subTotal, extraCharges, discount, grandTotal, paid, due, previousBalance, tcImage, sigImage, iconFont, "ORIGINAL FOR RECIPIENT", extraRows, startIndex, pageIndex + 1, chunks.length, true, isLastPage, validItems)),
                        pw.SizedBox(width: 15),
                        pw.Container(width: 1, decoration: const pw.BoxDecoration(border: pw.Border(left: pw.BorderSide(color: PdfColors.grey500, style: pw.BorderStyle.dashed, width: 1)))),
                        pw.SizedBox(width: 15),
                        pw.Expanded(child: _buildBillBlock(settings, shopName, shopAddress, shopPhone, billNo, customerName, customerPhone, customerAddress, date, chunk, subTotal, extraCharges, discount, grandTotal, paid, due, previousBalance, tcImage, sigImage, iconFont, "DUPLICATE FOR TRANSPORTER", extraRows, startIndex, pageIndex + 1, chunks.length, true, isLastPage, validItems)),
                      ]
                  );
                }
            )
        );
      }
      // --- 3 COPIES: GENERATE 3 SEPARATE FULL PORTRAIT PAGES PER CHUNK ---
      else if (copiesPerPage == 3) {
        List<String> labels = ["ORIGINAL FOR RECIPIENT", "DUPLICATE FOR TRANSPORTER", "TRIPLICATE FOR SUPPLIER"];
        for (String label in labels) {
          pdf.addPage(
              pw.Page(
                  pageFormat: PdfPageFormat.a4,
                  margin: const pw.EdgeInsets.all(20),
                  theme: pw.ThemeData.withFont(base: font, bold: boldFont, italic: italicFont, fontFallback: [fallbackFont]),
                  build: (context) => _buildBillBlock(settings, shopName, shopAddress, shopPhone, billNo, customerName, customerPhone, customerAddress, date, chunk, subTotal, extraCharges, discount, grandTotal, paid, due, previousBalance, tcImage, sigImage, iconFont, label, extraRows, startIndex, pageIndex + 1, chunks.length, false, isLastPage, validItems)
              )
          );
        }
      }
      // --- 1 COPY: STANDARD PORTRAIT ---
      else {
        pdf.addPage(
            pw.Page(
                pageFormat: PdfPageFormat.a4,
                margin: const pw.EdgeInsets.all(20),
                theme: pw.ThemeData.withFont(base: font, bold: boldFont, italic: italicFont, fontFallback: [fallbackFont]),
                build: (context) => _buildBillBlock(settings, shopName, shopAddress, shopPhone, billNo, customerName, customerPhone, customerAddress, date, chunk, subTotal, extraCharges, discount, grandTotal, paid, due, previousBalance, tcImage, sigImage, iconFont, "ORIGINAL FOR RECIPIENT", extraRows, startIndex, pageIndex + 1, chunks.length, false, isLastPage, validItems)
            )
        );
      }
    }

    return pdf;
  }

  // ===========================================================================
  // REUSABLE BILL BLOCK
  // ===========================================================================
  static pw.Widget _buildBillBlock(InvoiceSettingsProvider settings, String shopName, String shopAddress, String shopPhone, String billNo, String customerName, String customerPhone, String customerAddress, DateTime date, List<Map<String, dynamic>> chunkItems, double subTotal, double extra, double discount, double total, double paid, double due, double previousBalance, pw.MemoryImage? tcImage, pw.MemoryImage? sigImage, pw.Font iconFont, String copyLabel, int extraRows, int startIndex, int pageNum, int totalPages, bool isLandscape, bool isLastPage, List<Map<String, dynamic>> allItems) {

    PdfColor primaryColor = PdfColors.black;
    try {
      int colorInt = int.parse(settings.themeColorHex);
      primaryColor = PdfColor(((colorInt >> 16) & 0xFF) / 255.0, ((colorInt >> 8) & 0xFF) / 255.0, (colorInt & 0xFF) / 255.0);
    } catch (e) {}

    bool isLuxury = settings.themeStyle == "Luxury" || settings.themeStyle == "Advance GST";
    PdfColor borderColor = isLuxury ? primaryColor : PdfColors.grey500;

    double padS = isLandscape ? 4 : 8;
    double padM = isLandscape ? 8 : 12;
    String displayPhone = settings.showPhoneNumber && settings.phoneNumber.isNotEmpty ? settings.phoneNumber : shopPhone;

    pw.Widget cell(String text, {bool isHeader = false, bool alignRight = false}) {
      return pw.Padding(
        padding: const pw.EdgeInsets.symmetric(vertical: 6, horizontal: 4),
        child: pw.Text(text, textAlign: alignRight ? pw.TextAlign.right : pw.TextAlign.left, style: pw.TextStyle(fontSize: 8, color: isHeader ? PdfColors.grey700 : PdfColors.black, fontWeight: isHeader ? pw.FontWeight.bold : pw.FontWeight.normal)),
      );
    }

    List<pw.TableRow> tableRows = [
      pw.TableRow(
          decoration: pw.BoxDecoration(border: pw.Border(bottom: pw.BorderSide(color: borderColor, width: 0.5))),
          children: [
            cell("No", isHeader: true),
            cell("Items", isHeader: true),
            cell("Qty.", isHeader: true, alignRight: true),
            cell("Rate", isHeader: true, alignRight: true),
            cell("Total", isHeader: true, alignRight: true),
          ]
      )
    ];

    for (int i = 0; i < chunkItems.length; i++) {
      var item = chunkItems[i];
      tableRows.add(pw.TableRow(
          children: [
            cell((startIndex + i + 1).toString()),
            cell(item['name'].text),
            cell(item['qty'].text, alignRight: true),
            cell(item['rate'].text, alignRight: true),
            cell((item['amount'] as double).toStringAsFixed(0), alignRight: true),
          ]
      ));
    }

    for (int i = 0; i < extraRows; i++) {
      tableRows.add(pw.TableRow(
          children: [ cell(" "), cell(" "), cell(" "), cell(" "), cell(" ") ]
      ));
    }

    return pw.Container(
        decoration: pw.BoxDecoration(border: pw.Border.all(color: borderColor, width: 1.5)),
        padding: const pw.EdgeInsets.all(2),
        child: pw.Container(
            decoration: pw.BoxDecoration(border: pw.Border.all(color: borderColor, width: 0.5)),
            child: pw.Column(
                mainAxisSize: pw.MainAxisSize.min,
                crossAxisAlignment: pw.CrossAxisAlignment.start,
                children: [
                  // --- HEADER SECTION ---
                  pw.Padding(
                    padding: pw.EdgeInsets.all(padM),
                    child: pw.Row(
                        crossAxisAlignment: pw.CrossAxisAlignment.start,
                        children: [
                          pw.Container(width: 40, height: 40),
                          pw.Expanded(
                              child: pw.Column(
                                  crossAxisAlignment: pw.CrossAxisAlignment.center,
                                  children: [
                                    pw.Text(shopName.toUpperCase(), style: pw.TextStyle(fontSize: 16, fontWeight: pw.FontWeight.bold, color: primaryColor)),
                                    if (settings.tagline.isNotEmpty) ...[
                                      pw.SizedBox(height: 2),
                                      pw.Text(settings.tagline, style: pw.TextStyle(fontSize: 8, fontStyle: pw.FontStyle.italic, color: PdfColors.grey700)),
                                    ],
                                    if (!isLandscape) ...[
                                      pw.SizedBox(height: 6),
                                      pw.Row(
                                          mainAxisAlignment: pw.MainAxisAlignment.center,
                                          children: [
                                            pw.Icon(const pw.IconData(0xe0b0), font: iconFont, size: 10, color: primaryColor),
                                            pw.SizedBox(width: 4),
                                            pw.Text(displayPhone, style: const pw.TextStyle(fontSize: 8, color: PdfColors.grey800)),
                                          ]
                                      ),
                                      pw.SizedBox(height: 2),
                                      pw.Row(
                                          mainAxisAlignment: pw.MainAxisAlignment.center,
                                          children: [
                                            pw.Icon(const pw.IconData(0xe0c8), font: iconFont, size: 10, color: primaryColor),
                                            pw.SizedBox(width: 4),
                                            pw.Text(shopAddress, style: const pw.TextStyle(fontSize: 8, color: PdfColors.grey800)),
                                          ]
                                      ),
                                    ]
                                  ]
                              )
                          ),
                          pw.Container(
                              width: isLandscape ? 100 : 70,
                              alignment: pw.Alignment.topRight,
                              child: pw.Column(
                                  crossAxisAlignment: pw.CrossAxisAlignment.end,
                                  children: [
                                    if (isLandscape) ...[
                                      pw.Text("Mob: $displayPhone", style: pw.TextStyle(fontSize: 8, fontWeight: pw.FontWeight.bold, color: primaryColor)),
                                      pw.SizedBox(height: 2),
                                      pw.Text(shopAddress, style: const pw.TextStyle(fontSize: 7, color: PdfColors.grey800), textAlign: pw.TextAlign.right),
                                      if (totalPages > 1) ...[
                                        pw.SizedBox(height: 6),
                                        pw.Text("Page $pageNum of $totalPages", style: pw.TextStyle(fontSize: 7, fontWeight: pw.FontWeight.bold, color: PdfColors.grey700)),
                                      ]
                                    ] else ...[
                                      pw.Text("TAX INVOICE", style: pw.TextStyle(fontSize: 9, fontWeight: pw.FontWeight.bold, color: primaryColor)),
                                      if (totalPages > 1) pw.Text("Page $pageNum of $totalPages", style: pw.TextStyle(fontSize: 6, fontWeight: pw.FontWeight.bold, color: PdfColors.grey700)),
                                      pw.SizedBox(height: 4),
                                      pw.Container(
                                        padding: const pw.EdgeInsets.symmetric(horizontal: 4, vertical: 2),
                                        decoration: pw.BoxDecoration(border: pw.Border.all(color: PdfColors.grey400)),
                                        child: pw.Text(copyLabel, style: const pw.TextStyle(fontSize: 5, color: PdfColors.grey600), textAlign: pw.TextAlign.center),
                                      )
                                    ]
                                  ]
                              )
                          ),
                        ]
                    ),
                  ),
                  pw.Divider(color: borderColor, thickness: 0.5, height: 0),

                  // --- INFO BAND ---
                  pw.Container(
                    color: isLuxury ? PdfColor.fromHex('#FBFBF8') : PdfColors.grey100,
                    padding: pw.EdgeInsets.symmetric(horizontal: padM, vertical: padS),
                    child: pw.Row(
                        mainAxisAlignment: pw.MainAxisAlignment.start,
                        children: [
                          pw.Expanded(child: pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [pw.Text("Invoice No.", style: pw.TextStyle(fontSize: 7, fontWeight: pw.FontWeight.bold)), pw.SizedBox(height: 2), pw.Text(billNo, style: const pw.TextStyle(fontSize: 8))])),
                          pw.Expanded(child: pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [pw.Text("Invoice Date", style: pw.TextStyle(fontSize: 7, fontWeight: pw.FontWeight.bold)), pw.SizedBox(height: 2), pw.Text(DateFormat('dd/MM/yyyy hh:mm a').format(date), style: const pw.TextStyle(fontSize: 8))])),
                          pw.Expanded(child: pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [pw.Text("Vehicle No.", style: pw.TextStyle(fontSize: 7, fontWeight: pw.FontWeight.bold)), pw.SizedBox(height: 2), pw.Text("--", style: const pw.TextStyle(fontSize: 8))])),
                        ]
                    ),
                  ),
                  pw.Divider(color: borderColor, thickness: 0.5, height: 0),

                  // --- BILL TO SECTION ---
                  pw.Table(
                      columnWidths: { 0: const pw.FlexColumnWidth(1), 1: const pw.FlexColumnWidth(1) },
                      children: [
                        pw.TableRow(
                            children: [
                              pw.Padding(
                                  padding: pw.EdgeInsets.all(padM),
                                  child: pw.Column(
                                      crossAxisAlignment: pw.CrossAxisAlignment.start,
                                      children: [
                                        pw.Text("Bill To", style: pw.TextStyle(fontSize: 9, fontWeight: pw.FontWeight.bold)),
                                        pw.SizedBox(height: 2),
                                        pw.Text(customerName, style: pw.TextStyle(fontSize: 10, fontWeight: pw.FontWeight.bold, color: primaryColor)),
                                        pw.Text(customerAddress, style: const pw.TextStyle(fontSize: 8, color: PdfColors.grey800)),
                                        if (customerPhone.isNotEmpty) pw.Text("Mobile: $customerPhone", style: const pw.TextStyle(fontSize: 8, color: PdfColors.grey800)),
                                      ]
                                  )
                              ),
                              pw.Container(
                                  padding: pw.EdgeInsets.all(padM),
                                  decoration: pw.BoxDecoration(border: pw.Border(left: pw.BorderSide(color: borderColor, width: 0.5))),
                                  child: pw.Text(customerAddress, style: const pw.TextStyle(fontSize: 8, color: PdfColors.grey800))
                              ),
                            ]
                        )
                      ]
                  ),
                  pw.Divider(color: borderColor, thickness: 0.5, height: 0),

                  // --- ITEMS TABLE ---
                  pw.Expanded(
                    child: pw.Table(
                      columnWidths: {
                        0: const pw.FlexColumnWidth(1.0),
                        1: const pw.FlexColumnWidth(5.0),
                        2: const pw.FlexColumnWidth(1.5),
                        3: const pw.FlexColumnWidth(2.0),
                        4: const pw.FlexColumnWidth(2.5),
                      },
                      border: pw.TableBorder(verticalInside: pw.BorderSide(color: borderColor, width: 0.5)),
                      children: tableRows,
                    ),
                  ),

                  // --- CONDITIONAL FOOTER / SUBTOTAL ---
                  if (isLastPage) ...[
                    pw.Container(
                        padding: pw.EdgeInsets.symmetric(horizontal: 4, vertical: padS),
                        decoration: pw.BoxDecoration(color: PdfColors.grey100, border: pw.Border.symmetric(horizontal: pw.BorderSide(color: borderColor, width: 0.5))),
                        child: pw.Row(
                            children: [
                              pw.Expanded(flex: 60, child: pw.Text("SUBTOTAL", style: pw.TextStyle(fontSize: 8, fontWeight: pw.FontWeight.bold, color: PdfColors.grey700))),
                              pw.Expanded(flex: 15, child: pw.Text(allItems.fold(0.0, (sum, i) => sum + (double.tryParse(i['qty'].text) ?? 0)).toStringAsFixed(0), textAlign: pw.TextAlign.right, style: pw.TextStyle(fontSize: 8, fontWeight: pw.FontWeight.bold))),
                              pw.Expanded(flex: 20, child: pw.SizedBox()),
                              pw.Expanded(flex: 25, child: pw.Text("₹ ${subTotal.toStringAsFixed(0)}", textAlign: pw.TextAlign.right, style: pw.TextStyle(fontSize: 8, fontWeight: pw.FontWeight.bold))),
                            ]
                        )
                    ),

                    pw.Padding(
                        padding: pw.EdgeInsets.all(padM),
                        child: pw.Row(
                            crossAxisAlignment: pw.CrossAxisAlignment.start,
                            children: [
                              pw.Expanded(
                                  flex: 5,
                                  child: pw.Column(
                                      crossAxisAlignment: pw.CrossAxisAlignment.start,
                                      children: [
                                        pw.Text("Notes", style: pw.TextStyle(fontSize: 9, fontWeight: pw.FontWeight.bold)),
                                        pw.Text("10 day return policy.", style: const pw.TextStyle(fontSize: 7, color: PdfColors.grey700)),
                                        pw.SizedBox(height: isLandscape ? 4 : 10),

                                        pw.Text("Terms & Conditions", style: pw.TextStyle(fontSize: 9, fontWeight: pw.FontWeight.bold)),
                                        pw.Text(settings.termsAndConditions.isNotEmpty ? settings.termsAndConditions : "1. Goods once sold will not be taken back.\n2. Subject to local jurisdiction.", style: const pw.TextStyle(fontSize: 6, color: PdfColors.grey700)),
                                        pw.SizedBox(height: isLandscape ? 4 : 10),

                                        pw.Text("Bank Details", style: pw.TextStyle(fontSize: 9, fontWeight: pw.FontWeight.bold)),
                                        pw.Text(settings.bankAccount.isNotEmpty ? settings.bankAccount : "No bank details provided.", style: const pw.TextStyle(fontSize: 7, color: PdfColors.grey800)),
                                        pw.SizedBox(height: isLandscape ? 4 : 15),

                                        if (tcImage != null)
                                          pw.Row(
                                              crossAxisAlignment: pw.CrossAxisAlignment.end,
                                              children: [
                                                pw.Container(height: isLandscape ? 30 : 40, width: isLandscape ? 30 : 40, child: pw.Image(tcImage, fit: pw.BoxFit.contain)),
                                                pw.SizedBox(width: 8),
                                                pw.Text("Payment QR Code", style: const pw.TextStyle(fontSize: 7, color: PdfColors.grey700)),
                                              ]
                                          )
                                      ]
                                  )
                              ),
                              pw.SizedBox(width: 15),

                              pw.Expanded(
                                  flex: 4,
                                  child: pw.Column(
                                      crossAxisAlignment: pw.CrossAxisAlignment.end,
                                      children: [
                                        _calcRow("Delivery Charges (+)", extra),
                                        _calcRow("Discount (-)", discount),
                                        pw.SizedBox(height: 4),

                                        pw.Container(
                                          padding: const pw.EdgeInsets.symmetric(vertical: 4),
                                          decoration: pw.BoxDecoration(border: pw.Border.symmetric(horizontal: pw.BorderSide(color: borderColor, width: 1.5))),
                                          child: _calcRow("Total Amount", total, isBold: true, fontSize: 9),
                                        ),
                                        pw.SizedBox(height: 4),

                                        _calcRow("Received Amount", paid),
                                        _calcRow("Balance", due, isBold: true),

                                        if (settings.showPartyBalance) ...[
                                          pw.SizedBox(height: isLandscape ? 4 : 10),
                                          _calcRow("Previous Balance", previousBalance, color: PdfColors.grey700),
                                          _calcRow("Current Balance", previousBalance + due, color: PdfColors.grey700),
                                        ],
                                        pw.SizedBox(height: isLandscape ? 8 : 15),
                                        pw.Align(
                                            alignment: pw.Alignment.centerLeft,
                                            child: pw.Column(
                                                crossAxisAlignment: pw.CrossAxisAlignment.start,
                                                children: [
                                                  pw.Text("Total Amount (in words)", style: pw.TextStyle(fontSize: 7, fontWeight: pw.FontWeight.bold)),
                                                  pw.Text(_numberToWords(total), style: const pw.TextStyle(fontSize: 7, color: PdfColors.grey700)),
                                                ]
                                            )
                                        ),
                                        pw.SizedBox(height: isLandscape ? 12 : 20),
                                        if (sigImage != null)
                                          pw.Container(height: isLandscape ? 20 : 25, width: 80, alignment: pw.Alignment.centerRight, child: pw.Image(sigImage, fit: pw.BoxFit.contain))
                                        else
                                          pw.SizedBox(height: isLandscape ? 20 : 25),
                                        pw.Text("Authorized Signatory", style: const pw.TextStyle(fontSize: 7, color: PdfColors.grey700)),
                                      ]
                                  )
                              )
                            ]
                        )
                    )
                  ] else ...[
                    pw.Container(
                        padding: pw.EdgeInsets.all(padM),
                        decoration: pw.BoxDecoration(border: pw.Border(top: pw.BorderSide(color: borderColor, width: 0.5))),
                        child: pw.Align(
                            alignment: pw.Alignment.centerRight,
                            child: pw.Text("Continued on Page ${pageNum + 1}...", style: pw.TextStyle(fontSize: 8, fontStyle: pw.FontStyle.italic, color: PdfColors.grey700))
                        )
                    )
                  ]
                ]
            )
        )
    );
  }

  // ===========================================================================
  // THERMAL PRINTER LAYOUT & HELPERS
  // ===========================================================================
  static pw.Widget _buildThermalLayout(InvoiceSettingsProvider settings, String shopName, String shopPhone, String billNo, String customerName, DateTime date, List<Map<String, dynamic>> items, double subTotal, double extra, double discount, double total, double paid, double due, pw.MemoryImage? tcImage, pw.MemoryImage? sigImage) {
    return pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          pw.Center(child: pw.Text(shopName.toUpperCase(), style: pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 10))),
          if (settings.tagline.isNotEmpty) pw.Center(child: pw.Text(settings.tagline, style: pw.TextStyle(fontSize: 7, fontStyle: pw.FontStyle.italic))),
          if(settings.showPhoneNumber) pw.Center(child: pw.Text(settings.phoneNumber.isNotEmpty ? settings.phoneNumber : shopPhone, style: const pw.TextStyle(fontSize: 8))),
          pw.Divider(thickness: 0.5),
          pw.Row(mainAxisAlignment: pw.MainAxisAlignment.spaceBetween, children: [
            pw.Text("Inv:$billNo", style: const pw.TextStyle(fontSize: 8)),
            pw.Text(DateFormat('dd/MM/yy').format(date), style: const pw.TextStyle(fontSize: 8)),
          ]),
          pw.Text("To: $customerName", style: pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 9)),
          pw.Divider(thickness: 0.5),
          pw.Table(children: [
            pw.TableRow(children: [
              pw.Text("Item", style: pw.TextStyle(fontSize: 8, fontWeight: pw.FontWeight.bold)),
              pw.Text("Qty", style: pw.TextStyle(fontSize: 8, fontWeight: pw.FontWeight.bold), textAlign: pw.TextAlign.right),
              pw.Text("Amt", style: pw.TextStyle(fontSize: 8, fontWeight: pw.FontWeight.bold), textAlign: pw.TextAlign.right),
            ]),
            ...items.where((i) => i['name'].text.isNotEmpty).map((item) {
              return pw.TableRow(children: [
                pw.Text(item['name'].text, style: const pw.TextStyle(fontSize: 8)),
                pw.Text(item['qty'].text, style: const pw.TextStyle(fontSize: 8), textAlign: pw.TextAlign.right),
                pw.Text((item['amount'] as double).toStringAsFixed(0), style: const pw.TextStyle(fontSize: 8), textAlign: pw.TextAlign.right),
              ]);
            }).toList()
          ]),
          pw.Divider(thickness: 0.5),
          _calcRow("Total", total, fontSize: 10, isBold: true),
          if(settings.showPartyBalance) _calcRow("Due", due, fontSize: 10, isBold: true),
          pw.SizedBox(height: 10),
          if (tcImage != null) pw.Center(child: pw.Image(tcImage, width: 40, height: 40)),
          pw.Center(child: pw.Text("Thank You!", style: const pw.TextStyle(fontSize: 8))),
        ]
    );
  }

  static pw.Widget _calcRow(String label, double value, {bool isBold = false, double fontSize = 7, PdfColor color = PdfColors.black}) {
    return pw.Padding(
        padding: const pw.EdgeInsets.symmetric(vertical: 2),
        child: pw.Row(
            mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
            children: [
              pw.Text(label, style: pw.TextStyle(fontSize: fontSize, fontWeight: isBold ? pw.FontWeight.bold : pw.FontWeight.normal, color: color)),
              pw.Text("₹ ${value.toStringAsFixed(0)}", style: pw.TextStyle(fontSize: fontSize, fontWeight: isBold ? pw.FontWeight.bold : pw.FontWeight.normal, color: color)),
            ]
        )
    );
  }

  static String _numberToWords(double number) {
    int num = number.toInt();
    if (num == 0) return "Zero Rupees Only";

    final ones = ["", "One", "Two", "Three", "Four", "Five", "Six", "Seven", "Eight", "Nine", "Ten", "Eleven", "Twelve", "Thirteen", "Fourteen", "Fifteen", "Sixteen", "Seventeen", "Eighteen", "Nineteen"];
    final tens = ["", "", "Twenty", "Thirty", "Forty", "Fifty", "Sixty", "Seventy", "Eighty", "Ninety"];

    String convert(int n) {
      if (n < 20) return ones[n];
      if (n < 100) return tens[n ~/ 10] + (n % 10 != 0 ? " ${ones[n % 10]}" : "");
      if (n < 1000) return "${ones[n ~/ 100]} Hundred" + (n % 100 != 0 ? " ${convert(n % 100)}" : "");
      if (n < 100000) return "${convert(n ~/ 1000)} Thousand" + (n % 1000 != 0 ? " ${convert(n % 1000)}" : "");
      if (n < 10000000) return "${convert(n ~/ 100000)} Lakh" + (n % 100000 != 0 ? " ${convert(n % 100000)}" : "");
      return "${convert(n ~/ 10000000)} Crore" + (n % 10000000 != 0 ? " ${convert(n % 10000000)}" : "");
    }

    return "${convert(num)} Rupees Only";
  }
}