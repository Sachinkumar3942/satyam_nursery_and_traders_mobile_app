import 'dart:convert';
import 'dart:io';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:csv/csv.dart';
import 'package:file_picker/file_picker.dart';
import 'package:firebase_auth/firebase_auth.dart';

class BulkUploadService {
  final FirebaseFirestore _db = FirebaseFirestore.instance;

  // Get Current User ID
  String? get currentUserId => FirebaseAuth.instance.currentUser?.uid;

  // --- SMART DATE PARSER (The Fix) ---
  DateTime _parseDate(String dateStr) {
    if (dateStr.isEmpty) return DateTime.now();

    // 1. Try Standard ISO (2025-01-25)
    DateTime? isoDate = DateTime.tryParse(dateStr);
    if (isoDate != null) return isoDate;

    try {
      // 2. Try Local Formats (25/01/2025 or 25-01-2025)
      // Replace slashes and dots with dashes to normalize
      String cleanStr = dateStr.replaceAll('/', '-').replaceAll('.', '-');
      List<String> parts = cleanStr.split('-');

      if (parts.length == 3) {
        int p1 = int.parse(parts[0]); // Day or Year
        int p2 = int.parse(parts[1]); // Month
        int p3 = int.parse(parts[2]); // Year or Day

        // Case A: YYYY-MM-DD (Year is first)
        if (p1 > 1000) {
          return DateTime(p1, p2, p3);
        }

        // Case B: DD-MM-YYYY (Year is last - Common in India)
        if (p3 > 1000) {
          return DateTime(p3, p2, p1);
        }
      }
    } catch (e) {
      print("Date parse failed for '$dateStr', defaulting to Now.");
    }

    // 3. Fallback: If nothing works, use Today
    return DateTime.now();
  }

  Future<String> pickAndUploadFile() async {
    try {
      // 1. Check Login
      final String? shopId = currentUserId;
      if (shopId == null) return "Error: You must be logged in.";

      // 2. Pick File
      FilePickerResult? result = await FilePicker.platform.pickFiles(
        type: FileType.any, // 'any' prevents greyed-out files on some Androids
        allowMultiple: false,
      );

      if (result == null) return "File selection cancelled";
      String? path = result.files.single.path;
      if (path == null) return "Error: Could not read file.";

      // 3. Extension Check
      if (!path.toLowerCase().endsWith('.csv')) {
        return "Error: Please select a .csv file";
      }

      File file = File(path);
      String fileContent;

      // 4. Read File (Try UTF-8, fallback to Latin-1 for Excel)
      try {
        fileContent = await file.readAsString(encoding: utf8);
      } catch (e) {
        fileContent = await file.readAsString(encoding: latin1);
      }

      List<List<dynamic>> fields = const CsvToListConverter().convert(fileContent);
      if (fields.isEmpty) return "Error: File is empty";

      // 5. Process Data
      int count = 0;
      WriteBatch batch = _db.batch();
      int batchCount = 0;
      Map<String, DocumentReference> retailerCache = {};

      // Start from i=1 to skip Headers
      for (int i = 1; i < fields.length; i++) {
        List<dynamic> row = fields[i];
        if (row.length < 5) continue;

        // Extract Data
        String name = row[0].toString().trim();
        String phone = row[1].toString().trim();
        String address = row[2].toString().trim();
        String dateStr = row[3].toString().trim(); // Raw date string

        // Clean Amount
        String amountRaw = row[4].toString().replaceAll(',', '').replaceAll('"', '');
        double amount = double.tryParse(amountRaw) ?? 0.0;

        String type = row.length > 5 ? row[5].toString().trim().toLowerCase() : "";
        String details = row.length > 6 ? row[6].toString().trim() : "Imported Entry";

        if (name.isEmpty || amount == 0) continue;

        bool isCredit = (type == "get" || type == "payment" || type == "received");
        double impact = isCredit ? -amount : amount;

        // --- FIX: USE SMART PARSER ---
        DateTime date = _parseDate(dateStr);

        // 6a. Find/Create Retailer
        DocumentReference? retailerRef;
        String cacheKey = phone.isNotEmpty ? phone : name;

        if (retailerCache.containsKey(cacheKey)) {
          retailerRef = retailerCache[cacheKey];
        } else {
          QuerySnapshot q = await _db.collection('shops').doc(shopId).collection('retailers')
              .where('phone', isEqualTo: phone).limit(1).get();

          if (q.docs.isNotEmpty) {
            retailerRef = q.docs.first.reference;
          } else {
            retailerRef = _db.collection('shops').doc(shopId).collection('retailers').doc();
            batch.set(retailerRef, {
              'name': name,
              'phone': phone,
              'address': address,
              'balance': 0.0,
              'createdAt': FieldValue.serverTimestamp(),
              'lastTransactionDate': FieldValue.serverTimestamp(),
              'imagePath': '',
            });
            batchCount++;
          }
          retailerCache[cacheKey] = retailerRef!;
        }

        // 6b. Add Transaction
        DocumentReference transRef = _db.collection('shops').doc(shopId).collection('transactions').doc();

        batch.set(transRef, {
          'retailerId': retailerRef!.id,
          'retailerName': name,
          'amount': amount,
          'isCredit': isCredit,
          'isCertified': true,
          'details': details,
          'billNumber': 'IMPORT',
          'date': Timestamp.fromDate(date), // Uses the correctly parsed date
          'imagePath': '',
        });
        batchCount++;

        // 6c. Update Balance & Last Date
        batch.update(retailerRef, {
          'balance': FieldValue.increment(impact),
          // Only update "Last Active" if this transaction is newer than what we have?
          // For simplicity in imports, we usually update it.
          'lastTransactionDate': Timestamp.fromDate(date),
        });
        batchCount++;

        count++;

        if (batchCount >= 450) {
          await batch.commit();
          batch = _db.batch();
          batchCount = 0;
        }
      }

      if (batchCount > 0) {
        await batch.commit();
      }

      return "Success! Imported $count transactions.";

    } catch (e) {
      return "Import Failed: $e";
    }
  }
}