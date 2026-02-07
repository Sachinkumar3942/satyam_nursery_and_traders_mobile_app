import 'dart:io';
import 'dart:convert';
import 'package:csv/csv.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import 'package:cloud_firestore/cloud_firestore.dart'; // <--- ADDED MISSING IMPORT
import 'package:satyam_nursery_and_traders/services/database_service.dart';

class BulkUploadService {
  final List<DateFormat> _dateFormats = [
    DateFormat('dd-MM-yyyy'),
    DateFormat('dd/MM/yyyy'),
    DateFormat('yyyy-MM-dd'),
    DateFormat('dd-MMM-yyyy'),
  ];

  Future<String> pickAndUploadFile(BuildContext context) async {
    final db = Provider.of<DatabaseService>(context, listen: false);

    try {
      FilePickerResult? result = await FilePicker.platform.pickFiles(
        type: FileType.custom,
        allowedExtensions: ['csv'],
      );

      if (result == null) return "Cancelled";

      File file = File(result.files.single.path!);
      final input = file.openRead();
      final fields = await input.transform(utf8.decoder).transform(const CsvToListConverter()).toList();

      if (fields.isEmpty) return "File is empty";

      // 2. Identify Headers
      List<dynamic> headers = fields[0].map((e) => e.toString().toLowerCase().trim()).toList();

      int nameIdx = headers.indexOf('name');
      int phoneIdx = headers.indexOf('phone');
      int amountIdx = headers.indexOf('amount');
      if (amountIdx == -1) amountIdx = headers.indexOf('amountraw');

      int typeIdx = headers.indexOf('type');
      int detailsIdx = headers.indexOf('details');
      int dateIdx = headers.indexOf('date');
      if (dateIdx == -1) dateIdx = headers.indexOf('datestr');

      if (nameIdx == -1 || amountIdx == -1) {
        return "Error: Missing required columns (Name, Amount)";
      }

      int successCount = 0;

      // 3. Process Rows
      for (int i = 1; i < fields.length; i++) {
        List<dynamic> row = fields[i];
        if (row.isEmpty) continue;

        String name = row[nameIdx].toString().trim();
        if (name.isEmpty) continue;

        String phone = (phoneIdx != -1 && row.length > phoneIdx) ? row[phoneIdx].toString().trim() : "0000000000";

        double amount = 0;
        try {
          amount = double.parse(row[amountIdx].toString().replaceAll(',', '').trim());
        } catch (e) {
          continue;
        }

        String type = (typeIdx != -1 && row.length > typeIdx) ? row[typeIdx].toString().toLowerCase() : "credit";
        bool isCredit = type.contains("credit") || type.contains("got") || type.contains("received");

        String details = (detailsIdx != -1 && row.length > detailsIdx) ? row[detailsIdx].toString() : "Bulk Import";

        DateTime customDate = DateTime.now();
        if (dateIdx != -1 && row.length > dateIdx) {
          String dateStr = row[dateIdx].toString().trim();
          if (dateStr.isNotEmpty) {
            customDate = _parseDate(dateStr);
          }
        }

        // 4. Create Retailer/Customer Reference
        // This function returns a DocumentReference so we can get the ID immediately
        DocumentReference ref = await db.addRetailerReturnRef(name, phone, "Imported");

        await db.addTransaction(
          retailerId: ref.id,
          retailerName: name,
          amount: amount,
          isCredit: isCredit,
          details: details,
          billNumber: "IMP-${i}",
          customDate: customDate,
        );

        successCount++;
      }

      return "Success: Imported $successCount entries!";

    } catch (e) {
      return "Import Failed: $e";
    }
  }

  DateTime _parseDate(String dateStr) {
    for (var format in _dateFormats) {
      try {
        return format.parse(dateStr);
      } catch (e) {}
    }
    try {
      return DateTime.parse(dateStr);
    } catch (e) {
      return DateTime.now();
    }
  }
}