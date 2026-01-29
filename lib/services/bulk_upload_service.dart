import 'dart:convert';
import 'dart:io';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:csv/csv.dart';
import 'package:file_picker/file_picker.dart';

class BulkUploadService {
  final FirebaseFirestore _db = FirebaseFirestore.instance;
  final String shopId = "my_shop"; // Ensure this matches your DatabaseService

  Future<String> pickAndUploadFile() async {
    // 1. Pick the file
    FilePickerResult? result = await FilePicker.platform.pickFiles(
      type: FileType.custom,
      allowedExtensions: ['csv'],
    );

    if (result == null) return "Cancelled";

    // 2. Read file content
    File file = File(result.files.single.path!);
    final input = file.openRead();
    final fields = await input.transform(utf8.decoder).transform(const CsvToListConverter()).toList();

    // 3. Process Data (Skip Header Row 0)
    int count = 0;
    WriteBatch batch = _db.batch();
    int batchCount = 0; // Firestore limits batches to 500 operations

    // Cache existing retailers to minimize reads
    Map<String, DocumentReference> retailerCache = {};

    for (int i = 1; i < fields.length; i++) {
      List<dynamic> row = fields[i];
      if (row.length < 5) continue; // Skip invalid rows

      // Parse Row Data
      String name = row[0].toString().trim();
      String phone = row[1].toString().trim();
      String address = row[2].toString().trim();
      String dateStr = row[3].toString().trim(); // YYYY-MM-DD
      double amount = double.tryParse(row[4].toString()) ?? 0.0;
      String type = row[5].toString().trim().toLowerCase(); // 'give' or 'get'
      String details = row.length > 6 ? row[6].toString().trim() : "Imported Entry";

      if (name.isEmpty || amount == 0) continue;

      // Logic: 'Give' (You sold goods) -> Positive Balance (They Owe You)
      //        'Get' (You received payment) -> Negative Balance (Reduces Debt)
      bool isCredit = (type == "get" || type == "payment" || type == "received");
      double impact = isCredit ? -amount : amount;

      // 4. Find or Create Retailer Ref
      DocumentReference? retailerRef;
      String cacheKey = phone.isNotEmpty ? phone : name; // Use Phone as ID if possible

      if (retailerCache.containsKey(cacheKey)) {
        retailerRef = retailerCache[cacheKey];
      } else {
        // Check DB for existing retailer by Phone
        QuerySnapshot q = await _db.collection('shops').doc(shopId).collection('retailers')
            .where('phone', isEqualTo: phone).limit(1).get();

        if (q.docs.isNotEmpty) {
          retailerRef = q.docs.first.reference;
        } else {
          // Create NEW Retailer
          retailerRef = _db.collection('shops').doc(shopId).collection('retailers').doc();
          batch.set(retailerRef, {
            'name': name,
            'phone': phone,
            'address': address,
            'balance': 0.0, // Will be updated by transactions
            'createdAt': FieldValue.serverTimestamp(),
            'lastTransactionDate': FieldValue.serverTimestamp(),
            'imagePath': '',
          });
          batchCount++;
        }
        // Force non-null (!) because we just assigned it above
        retailerCache[cacheKey] = retailerRef!;
      }

      // 5. Add Transaction
      DocumentReference transRef = _db.collection('shops').doc(shopId).collection('transactions').doc();
      DateTime date = DateTime.tryParse(dateStr) ?? DateTime.now();

      // Use retailerRef! to ensure it's not null
      batch.set(transRef, {
        'retailerId': retailerRef!.id,
        'retailerName': name,
        'amount': amount,
        'isCredit': isCredit,
        'isCertified': true, // Auto-verify imports
        'details': details,
        'billNumber': 'IMPORT',
        'date': Timestamp.fromDate(date),
        'imagePath': '',
      });
      batchCount++;

      // 6. Update Retailer Balance
      // Use retailerRef! here as well
      batch.update(retailerRef, {
        'balance': FieldValue.increment(impact),
        'lastTransactionDate': Timestamp.fromDate(date),
      });
      batchCount++;

      count++;

      // Commit Batch if full (Firestore limit is 500)
      if (batchCount >= 450) {
        await batch.commit();
        batch = _db.batch();
        batchCount = 0;
      }
    }

    // Commit remaining
    if (batchCount > 0) {
      await batch.commit();
    }

    return "Successfully imported $count transactions!";
  }
}