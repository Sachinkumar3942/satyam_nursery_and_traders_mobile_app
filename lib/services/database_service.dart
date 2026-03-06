import 'dart:io';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:satyam_nursery_and_traders/models/retailer_model.dart';
import 'package:satyam_nursery_and_traders/models/transaction_model.dart';
import 'package:satyam_nursery_and_traders/models/notification_model.dart';
import 'package:satyam_nursery_and_traders/models/daily_collection_model.dart';
import '../models/item_model.dart';

class DatabaseService {
  final FirebaseFirestore _db = FirebaseFirestore.instance;
  final String shopId;
  final String collectionPath; // 'retailers' or 'customers'
  final bool isSosMode;

  DatabaseService({
    required this.shopId,
    required this.collectionPath,
    this.isSosMode=false,
  }){
    clearOldNotifications();
  }

  List<RetailerModel> _getFakeRetailers() {
    return [
      RetailerModel(id: 'sos_1', name: 'Rahul Traders', phone: '9876543210', address: 'Main Bazar', balance: 2500, gstin: '', imagePath: '', lastTransactionDate: DateTime.now(), createdAt: DateTime.now()),
      RetailerModel(id: 'sos_2', name: 'Amit Store', phone: '9988776655', address: 'Station Road', balance: -1500, gstin: '', imagePath: '', lastTransactionDate: DateTime.now(), createdAt: DateTime.now()),
    ];
  }

  List<TransactionModel> _getFakeTransactions(String? specificRetailerId) {
    List<TransactionModel> fakeList = [
      TransactionModel(id: 'sos_t1', retailerId: 'sos_1', retailerName: 'Rahul Traders', category: collectionPath, amount: 2500, isCredit: false, details: '10x Cement Bags', billNumber: 'B-101', date: DateTime.now().subtract(const Duration(days: 1)), imagePath: '', isCertified: true, providerName: 'Satyam', runningBalance: 5000),
      TransactionModel(id: 'sos_t2', retailerId: 'sos_2', retailerName: 'Amit Store', category: collectionPath, amount: 1500, isCredit: true, details: 'Cash Received', billNumber: '', date: DateTime.now().subtract(const Duration(days: 2)), imagePath: '', isCertified: true, providerName: 'Satyam', runningBalance: -2500),
    ];
    if (specificRetailerId != null) return fakeList.where((t) => t.retailerId == specificRetailerId).toList();
    return fakeList;
  }

  List<ItemModel> _getFakeItems() {
    return [
      ItemModel(id: 'sos_i1', name: 'UltraTech Cement', salesPrice: 400, purchasePrice: 380, stockQuantity: 150, unit: 'Bags'),
    ];
  }

  // ==============================================================================
  // 1. ONE-TIME MIGRATION TOOL (Fixes "No Collections Found" Issue)
  // ==============================================================================
  Future<void> runMigration() async {
    if(isSosMode) return;
    print("STARTING MIGRATION...");
    var snapshot = await _db.collection('shops').doc(shopId).collection('transactions').get();

    WriteBatch batch = _db.batch();
    int count = 0;

    for (var doc in snapshot.docs) {
      // If old data is missing the 'category' tag, assume it belongs to Wholesale ('retailers')
      if (!doc.data().containsKey('category')) {
        batch.update(doc.reference, {'category': 'retailers'});
        count++;
      }
    }

    if (count > 0) {
      await batch.commit();
      print("MIGRATION SUCCESS: Fixed $count old transactions.");
    } else {
      print("MIGRATION: All data is already fixed.");
    }
  }

  // ==============================================================================
  // 2. RETAILERS / CUSTOMERS (Dynamic)
  // ==============================================================================

  Stream<List<RetailerModel>> getRetailers() async* {
    if (isSosMode) {
      yield _getFakeRetailers(); // <--- Yields fake data safely
    } else {
      yield* _db
          .collection('shops')
          .doc(shopId)
          .collection(collectionPath)
          .orderBy('lastTransactionDate', descending: true)
          .snapshots()
          .map((snapshot) => snapshot.docs
          .map((doc) => RetailerModel.fromDocument(doc))
          .toList());
    }
  }

  Future<DocumentReference> addRetailerReturnRef(String name, String phone, String address) async {
    if(isSosMode) return _db.collection('fake').doc();
    return await _db.collection('shops').doc(shopId).collection(collectionPath).add({
      'name': name,
      'phone': phone,
      'address': address,
      'gstin': '',
      'imagePath': '',
      'balance': 0.0,
      'lastTransactionDate': FieldValue.serverTimestamp(),
      'createdAt': FieldValue.serverTimestamp(),
    });
  }

  Future<void> addRetailer(String name, String phone, String address) async {
    if(isSosMode) return;
    await addRetailerReturnRef(name, phone, address);
  }

  Future<void> updateRetailer(String id, Map<String, dynamic> data) async {
    if(isSosMode) return;
    await _db.collection('shops').doc(shopId).collection(collectionPath).doc(id).update(data);
  }

  Future<void> deleteRetailer(String id) async {
    if(isSosMode) return;
    WriteBatch batch = _db.batch();

    // Delete associated transactions
    var transSnapshot = await _db
        .collection('shops')
        .doc(shopId)
        .collection('transactions')
        .where('retailerId', isEqualTo: id)
        .get();

    for (var doc in transSnapshot.docs) {
      batch.delete(doc.reference);
    }

    // Delete the Retailer/Customer doc
    DocumentReference ref = _db.collection('shops').doc(shopId).collection(collectionPath).doc(id);
    batch.delete(ref);
    await batch.commit();
  }

  // ==============================================================================
  // 3. TRANSACTIONS (Shared Collection, Filtered by Category)
  // ==============================================================================

  Stream<List<TransactionModel>> getTransactions(String retailerId) async* {
    if (isSosMode) {
      yield _getFakeTransactions(retailerId);
    } else {
      yield* _db
          .collection('shops')
          .doc(shopId)
          .collection('transactions')
          .where('retailerId', isEqualTo: retailerId)
          .orderBy('date', descending: true)
          .snapshots()
          .map((snapshot) => snapshot.docs
          .map((doc) => TransactionModel.fromDocument(doc))
          .toList());
    }
  }

  Stream<List<TransactionModel>> getAllTransactions() async* {
    if (isSosMode) {
      yield _getFakeTransactions(null);
    } else {
      yield* _db
          .collection('shops')
          .doc(shopId)
          .collection('transactions')
          .where('category', isEqualTo: collectionPath)
          .orderBy('date', descending: true)
          .snapshots()
          .map((snapshot) => snapshot.docs
          .map((doc) => TransactionModel.fromDocument(doc))
          .toList());
    }
  }

  // --- ENTERPRISE O(1) ADD TRANSACTION ---
  Future<String> addTransaction({
    required String retailerId,
    required String retailerName,
    required double amount,
    required bool isCredit,
    required String details,
    required String billNumber,
    DateTime? customDate,
    String? providerName,
    String? imagePath,
    bool isCertified = false,
  }) async {
    if (isSosMode) return 'sos_dummy_id';

    DocumentReference retailerRef = _db.collection('shops').doc(shopId).collection(collectionPath).doc(retailerId);
    DocumentReference transRef = _db.collection('shops').doc(shopId).collection('transactions').doc();

    await _db.runTransaction((transaction) async {
      DocumentSnapshot retailerDoc = await transaction.get(retailerRef);
      if (!retailerDoc.exists) throw Exception("Customer not found!");

      Map<String, dynamic> data = retailerDoc.data() as Map<String, dynamic>;
      double currentBalance = (data['balance'] ?? 0).toDouble();

      double impact = isCredit ? -amount : amount;
      double newRunningBalance = currentBalance + impact;

      transaction.set(transRef, {
        'retailerId': retailerId,
        'retailerName': retailerName,
        'category': collectionPath,
        'providerName': providerName ?? 'Satyam',
        'amount': amount,
        'isCredit': isCredit,
        'isCertified': isCertified,
        'details': details,
        'billNumber': billNumber,
        'date': customDate != null ? Timestamp.fromDate(customDate) : FieldValue.serverTimestamp(),
        'createdAt': FieldValue.serverTimestamp(),
        'timestamp': FieldValue.serverTimestamp(),
        'imagePath': imagePath ?? '',
        'runningBalance': newRunningBalance,
      });
      transaction.update(retailerRef, {
        'balance': newRunningBalance,
        'lastTransactionDate': customDate != null ? Timestamp.fromDate(customDate) : FieldValue.serverTimestamp(),
        'updatedAt': FieldValue.serverTimestamp(),
      });
    });

    return transRef.id;
  }

  // --- COST-SAVING PAGINATION FETCH ---
  Future<Map<String, dynamic>> getPaginatedTransactions(
      String retailerId, {
        DocumentSnapshot? startAfterDocument,
        int limit = 20,
      }) async {
    try {
      var query = _db
          .collection('shops')
          .doc(shopId)
          .collection('transactions')
          .where('retailerId', isEqualTo: retailerId)
          .orderBy('date', descending: true)
          .limit(limit);

      if (startAfterDocument != null) {
        query = query.startAfterDocument(startAfterDocument);
      }

      var snapshot = await query.get();

      List<TransactionModel> transactions = snapshot.docs
          .map((doc) => TransactionModel.fromDocument(doc))
          .toList();

      return {
        'transactions': transactions,
        'lastDocument': snapshot.docs.isNotEmpty ? snapshot.docs.last : null,
      };
    } catch (e) {
      print("🚨 Pagination Error: $e");
      return {'transactions': <TransactionModel>[], 'lastDocument': null};
    }
  }

  Future<void> updateBillTransaction({
    required String transactionId,
    required String retailerId,
    required double oldDueAmount,
    required double newDueAmount,
    required double amount,
    required bool isCredit,
    required String details,
    String? imagePath,
  }) async {
    if(isSosMode) return;
    WriteBatch batch = _db.batch();

    // 1. Update the actual transaction document with new details and amounts
    DocumentReference transRef = _db.collection('shops').doc(shopId).collection('transactions').doc(transactionId);
    Map<String, dynamic> updateData = {
      'amount': amount,
      'isCredit': isCredit,
      'details': details,
    };
    if (imagePath != null) updateData['imagePath'] = imagePath;
    batch.update(transRef, updateData);

    // 2. Safely Revert and Reapply the Retailer's Balance
    // netChange = (What the balance should be now) - (What the balance was before)
    double netChange = newDueAmount - oldDueAmount;

    if (netChange != 0) {
      DocumentReference retailerRef = _db.collection('shops').doc(shopId).collection(collectionPath).doc(retailerId);
      batch.update(retailerRef, {
        'balance': FieldValue.increment(netChange),
      });
    }

    await batch.commit();
  }

  // --- UNTOUCHED: Your original edit function remains safe! ---
  Future<void> updateTransaction({
    required String transactionId,
    required String retailerId,
    required double oldAmount,
    required bool oldIsCredit,
    required double newAmount,
    required bool newIsCredit,
    required String newDetails,
    required String newBillNumber,
    required DateTime newDate,
    String? newImagePath,
  }) async {
    if(isSosMode) return;
    WriteBatch batch = _db.batch();

    DocumentReference transRef = _db.collection('shops').doc(shopId).collection('transactions').doc(transactionId);

    Map<String, dynamic> updateData = {
      'amount': newAmount,
      'isCredit': newIsCredit,
      'details': newDetails,
      'billNumber': newBillNumber,
      'date': newDate,
    };
    if (newImagePath != null) updateData['imagePath'] = newImagePath;

    batch.update(transRef, updateData);

    double reverseOld = oldIsCredit ? oldAmount : -oldAmount;
    double applyNew = newIsCredit ? -newAmount : newAmount;
    double netChange = reverseOld + applyNew;

    if (netChange != 0) {
      DocumentReference retailerRef = _db.collection('shops').doc(shopId).collection(collectionPath).doc(retailerId);
      batch.update(retailerRef, {
        'balance': FieldValue.increment(netChange),
      });
    }

    await batch.commit();
  }

  Stream<List<ItemModel>> getItems() async* {
    if (isSosMode) {
      yield _getFakeItems();
    } else {
      yield* _db
          .collection('shops')
          .doc(shopId)
          .collection('items')
          .orderBy('name')
          .snapshots()
          .map((snapshot) => snapshot.docs
          .map((doc) => ItemModel.fromDocument(doc))
          .toList());
    }
  }

  Future<void> addItem({
    required String name,
    required double salesPrice,
    required double purchasePrice,
    required double stock,
    required String unit,
  }) async {
    if(isSosMode) return;
    await _db.collection('shops').doc(shopId).collection('items').add({
      'name': name,
      'salesPrice': salesPrice,
      'purchasePrice': purchasePrice,
      'stockQuantity': stock,
      'unit': unit,
      'createdAt': FieldValue.serverTimestamp(),
    });
  }

  Future<void> updateItem(String id, Map<String, dynamic> data) async {
    if(isSosMode) return;
    await _db.collection('shops').doc(shopId).collection('items').doc(id).update(data);
  }

  Future<void> deleteItem(String id) async {
    if(isSosMode) return;
    await _db.collection('shops').doc(shopId).collection('items').doc(id).delete();
  }

  Future<void> deleteTransaction(String transactionId, String retailerId, double amount, bool isCredit, bool isCertified) async {
    if(isSosMode) return;
    WriteBatch batch = _db.batch();

    DocumentReference transRef = _db.collection('shops').doc(shopId).collection('transactions').doc(transactionId);
    batch.delete(transRef);

    double reverseImpact = isCredit ? amount : -amount;

    DocumentReference retailerRef = _db.collection('shops').doc(shopId).collection(collectionPath).doc(retailerId);
    batch.update(retailerRef, {
      'balance': FieldValue.increment(reverseImpact),
    });

    await batch.commit();
  }

  Future<void> markAsCertified(String transactionId) async {
    if(isSosMode) return;
    await _db
        .collection('shops')
        .doc(shopId)
        .collection('transactions')
        .doc(transactionId)
        .update({'isCertified': true});
  }

  Future<void> recalculateBalance(String retailerId) async {
    if(isSosMode) return;
    final snapshot = await _db
        .collection('shops')
        .doc(shopId)
        .collection('transactions')
        .where('retailerId', isEqualTo: retailerId)
        .get();

    double trueBalance = 0;
    for (var doc in snapshot.docs) {
      final data = doc.data();
      double amt = (data['amount'] ?? 0).toDouble();
      bool isCredit = data['isCredit'] ?? false;

      if (isCredit) trueBalance -= amt;
      else trueBalance += amt;
    }

    await _db
        .collection('shops')
        .doc(shopId)
        .collection(collectionPath)
        .doc(retailerId)
        .update({'balance': trueBalance});
  }

  // ==============================================================================
  // 4. NOTIFICATIONS
  // ==============================================================================

  Stream<List<NotificationModel>> getNotifications() async* {
    if (isSosMode) {
      yield []; // Return empty list safely in SOS mode
    } else {
      yield* _db
          .collection('shops')
          .doc(shopId)
          .collection('notifications')
          .orderBy('date', descending: true)
          .snapshots()
          .map((s) => s.docs
          .map((d) => NotificationModel.fromDocument(d))
          .toList());
    }
  }

  Future<void> deleteNotification(String id) async {
    if(isSosMode) return;
    await _db.collection('shops').doc(shopId).collection('notifications').doc(id).delete();
  }

  // ========================================================================
  // DATABASE CLEANUP: Delete yesterday's notifications
  // ========================================================================
  Future<void> clearOldNotifications() async {
    try {
      DateTime now = DateTime.now();
      DateTime startOfToday = DateTime(now.year, now.month, now.day);

      // --- THE FIX: USE YOUR SECURE SHOP PATH ---
      // Make sure this matches how your other notification functions get data!
      var snapshot = await FirebaseFirestore.instance
          .collection(collectionPath) // Uses your required variable
          .doc(shopId)                // Uses your required variable
          .collection('notifications')
          .where('date', isLessThan: startOfToday)
          .get();

      if (snapshot.docs.isEmpty) return;

      WriteBatch batch = FirebaseFirestore.instance.batch();

      for (var doc in snapshot.docs) {
        batch.delete(doc.reference);
      }

      await batch.commit();
      print("🗑️ Successfully deleted ${snapshot.docs.length} old notifications!");

    } catch (e) {
      print("🚨 Error clearing old notifications: $e");
    }
  }

  // ========================================================================
  // NOTIFICATION GENERATOR: 7+ Days Debt (Wipe & Rewrite)
  // ========================================================================
  Future<void> checkInactiveRetailers() async {
    try {
      final notificationsRef = FirebaseFirestore.instance
          .collection('shops')
          .doc(shopId)
          .collection('notifications');

      // --- THE FIX: PERFECTLY MATCHED PATH ---
      final retailersRef = FirebaseFirestore.instance
          .collection('shops')
          .doc(shopId)
          .collection(collectionPath); // This will correctly switch between Retail/Wholesale!

      // 1. WIPE OLD NOTIFICATIONS
      var oldNotifs = await notificationsRef.get();
      if (oldNotifs.docs.isNotEmpty) {
        WriteBatch deleteBatch = FirebaseFirestore.instance.batch();
        for (var doc in oldNotifs.docs) {
          deleteBatch.delete(doc.reference);
        }
        await deleteBatch.commit();
        print("🗑️ Cleared ${oldNotifs.docs.length} old notifications.");
      }

      // 2. CHECK DEBTS WITH X-RAY VISION
      var retailersSnap = await retailersRef.get();
      WriteBatch insertBatch = FirebaseFirestore.instance.batch();

      DateTime now = DateTime.now();
      int addedCount = 0;

      print("🔍 --- STARTING RETAILER CHECK ---");

      for (var doc in retailersSnap.docs) {
        var data = doc.data();
        double balance = (data['balance'] ?? 0).toDouble();
        String name = data['name'] ?? 'Unknown';
        var rawDate = data['lastTransactionDate'];

        print("👤 Checking: $name | Balance: $balance | RawDate: $rawDate");

        if (balance > 0) {
          if (rawDate != null) {
            DateTime lastTx;

            if (rawDate is Timestamp) {
              lastTx = rawDate.toDate();
            } else if (rawDate is String) {
              lastTx = DateTime.parse(rawDate);
            } else if (rawDate is int) {
              lastTx = DateTime.fromMillisecondsSinceEpoch(rawDate);
            } else {
              print("   ❌ SKIPPED $name: Date format is corrupted!");
              continue;
            }

            int daysDiff = now.difference(lastTx).inDays;
            print("   📅 $name's last transaction was $daysDiff days ago.");

            // Checking for 3+ days as requested earlier
            if (daysDiff >= 3) {
              print("   ✅ $name QUALIFIES! Generating alert.");
              var newNotifRef = notificationsRef.doc();
              insertBatch.set(newNotifRef, {
                'id': newNotifRef.id,
                'retailerId': doc.id,
                'retailerName': name,
                'retailerPhone': data['phone'] ?? '',
                'title': 'Payment Overdue',
                'body': 'No transaction in $daysDiff days. Pending: ₹${balance.toStringAsFixed(0)}',
                'date': Timestamp.now(),
                'isRead': false,
                'balance': balance,
              });
              addedCount++;
            } else {
              print("   ⏳ SKIPPED $name: Debt is only $daysDiff days old (Needs 3).");
            }
          } else {
            print("   ❌ SKIPPED $name: lastTransactionDate is NULL in Firebase!");
          }
        } else {
          print("   ❌ SKIPPED $name: Balance is $balance (Not a positive debt).");
        }
      }

      print("🔍 --- FINISHED CHECKING ---");

      if (addedCount > 0) {
        await insertBatch.commit();
        print("✅ Saved $addedCount fresh debt notifications to the database.");
      } else {
        print("⚠️ No retailers qualified for the debt alert.");
      }

    } catch (e) {
      print("🚨 Error in checkInactiveRetailers: $e");
      throw Exception(e.toString());
    }
  }

  // ==============================================================================
  // 5. MISC (Uploads & Profile)
  // ==============================================================================

  Future<String> uploadImage(File image) async {
    if(isSosMode) return '';
    String fileName = DateTime.now().millisecondsSinceEpoch.toString();
    Reference ref = FirebaseStorage.instance.ref().child('receipts/$shopId/$fileName.jpg');
    UploadTask uploadTask = ref.putFile(image);
    TaskSnapshot snapshot = await uploadTask;
    return await snapshot.ref.getDownloadURL();
  }

  Future<List<TransactionModel>> getRecentTransactionsForAI(String retailerId) async {
    try {
      // FIX 1: Pointed the query to your exact subcollection path using shopId
      final snapshot = await _db
          .collection('shops')
          .doc(shopId)
          .collection('transactions')
          .where('retailerId', isEqualTo: retailerId)
          .orderBy('date', descending: true)
          .limit(50)
          .get();

      // FIX 2: Swapped fromMap to your custom fromDocument method!
      return snapshot.docs.map((doc) => TransactionModel.fromDocument(doc)).toList();
    } catch (e) {
      print("Error fetching recent transactions: $e");
      return [];
    }
  }

  Stream<DocumentSnapshot> getShopProfile() {
    return _db.collection('shops').doc(shopId).snapshots();
  }

  // Add a new daily collection to Firestore
  Future<void> addDailyCollection({
    required DateTime date,
    required String collectorName,
    required String approverName,
    required double totalAmount,
    required List<dynamic> details,
    required String imageBase64,
  }) async {
    if (isSosMode) return;
    await _db.collection('shops').doc(shopId).collection('daily_collections').add({
      'date': date,
      'collectorName': collectorName,
      'approverName': approverName,
      'totalAmount': totalAmount,
      'details': details,
      'imageBase64': imageBase64,
      'createdAt': FieldValue.serverTimestamp(),
    });
  }

  // Stream to fetch the history of collections for the UI
  Stream<List<DailyCollectionModel>> getDailyCollections() async* {
    if (isSosMode) {
      yield []; // Return empty in SOS mode
    } else {
      yield* _db
          .collection('shops')
          .doc(shopId)
          .collection('daily_collections')
          .orderBy('date', descending: true)
          .snapshots()
          .map((snapshot) => snapshot.docs
          .map((doc) => DailyCollectionModel.fromMap(doc.data(), doc.id))
          .toList());
    }
  }

  Future<void> updateDailyCollection({
    required String id,
    required DateTime newDate,
    required List<dynamic> newDetails,
    required double newTotalAmount,
  }) async {
    if (isSosMode) return;
    await _db.collection('shops').doc(shopId).collection('daily_collections').doc(id).update({
      'date': newDate,
      'details': newDetails,
      'totalAmount': newTotalAmount,
    });
  }

  Future<void> deleteDailyCollection(String id) async {
    if (isSosMode) return;
    await _db.collection('shops').doc(shopId).collection('daily_collections').doc(id).delete();
  }

  // Updated to accept Map to fix positional argument error
  Future<void> updateShopProfile(Map<String, dynamic> data) async {
    if(isSosMode) return;
    await _db.collection('shops').doc(shopId).set(data, SetOptions(merge: true));
  }
}