import 'dart:io';
import 'dart:convert';
import 'package:csv/csv.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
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
      // 1. Pick File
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

      // -------------------------------------------------------------
      // 3. PRE-CHECK: SCAN DATABASE FOR DUPLICATES
      // -------------------------------------------------------------
      // Fetch all existing names from Firestore to check against
      final existingDocs = await FirebaseFirestore.instance
          .collection('shops')
          .doc(db.shopId)
          .collection(db.collectionPath) // Uses current mode (Retailer vs Customer)
          .get();

      // Create a Set of existing names (lowercase) for fast lookup
      Set<String> existingNames = {};
      for (var doc in existingDocs.docs) {
        String rName = (doc.data()['name'] ?? '').toString().trim().toLowerCase();
        if (rName.isNotEmpty) {
          existingNames.add(rName);
        }
      }

      // Scan the CSV file rows first. If we find ANY name that is already in DB, we stop.
      for (int i = 1; i < fields.length; i++) {
        List<dynamic> row = fields[i];
        if (row.isEmpty) continue;

        String nameToCheck = row[nameIdx].toString().trim().toLowerCase();

        // CHECK: If name exists in DB, abort the whole upload
        if (nameToCheck.isNotEmpty && existingNames.contains(nameToCheck)) {
          return "Upload Failed: User '$nameToCheck' already exists in the database.";
        }
      }

      // -------------------------------------------------------------
      // 4. PROCESS UPLOAD (Only runs if no duplicates were found)
      // -------------------------------------------------------------
      int successCount = 0;

      // Local map to handle multiple rows for the *same NEW user* within the CSV itself
      // e.g. If CSV has 2 rows for "Amit", we create Amit once, then reuse his ID for the 2nd row.
      Map<String, String> newRetailerMap = {};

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

        // Logic: If it contains 'get', 'in', 'received', it means YOU GOT money (Credit)
        bool isCredit = type.contains("credit") ||
            type.contains("got") ||
            type.contains("received") ||
            type.contains("get") ||
            type.contains("in");

        String details = (detailsIdx != -1 && row.length > detailsIdx) ? row[detailsIdx].toString() : "Bulk Import";

        DateTime customDate = DateTime.now();
        if (dateIdx != -1 && row.length > dateIdx) {
          String dateStr = row[dateIdx].toString().trim();
          if (dateStr.isNotEmpty) {
            customDate = _parseDate(dateStr);
          }
        }

        String retailerId;
        String lowerName = name.toLowerCase();

        // Check if we just created this user in a previous iteration of THIS loop
        if (newRetailerMap.containsKey(lowerName)) {
          retailerId = newRetailerMap[lowerName]!;
        } else {
          // Create NEW User (Since we already passed the DB duplicate check)
          DocumentReference ref = await db.addRetailerReturnRef(name, phone, "Imported");
          retailerId = ref.id;
          newRetailerMap[lowerName] = retailerId;
        }

        // Add Transaction
        await db.addTransaction(
          retailerId: retailerId,
          retailerName: name,
          amount: amount,
          isCredit: isCredit,
          details: details,
          billNumber: "IMP-${i}",
          customDate: customDate,
        );

        // --- MARK AS CERTIFIED ---
        // Since addTransaction is void, we query the latest transaction we just added
        // for this retailer and mark it certified.
        var latest = await FirebaseFirestore.instance
            .collection('shops')
            .doc(db.shopId)
            .collection('transactions')
            .where('retailerId', isEqualTo: retailerId)
            .orderBy('date', descending: true)
            .limit(1)
            .get();

        if (latest.docs.isNotEmpty) {
          await latest.docs.first.reference.update({'isCertified': true});
        }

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