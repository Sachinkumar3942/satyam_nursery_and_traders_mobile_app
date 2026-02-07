import 'dart:convert';
import 'dart:io';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:satyam_nursery_and_traders/models/retailer_model.dart';
import 'package:satyam_nursery_and_traders/models/notification_model.dart';
import 'package:satyam_nursery_and_traders/models/transaction_model.dart';

class DatabaseService {
  final FirebaseFirestore _db = FirebaseFirestore.instance;

  // --- Dynamic Shop ID (Passed from Main.dart) ---
  final String shopId;

  // Constructor now requires the ID
  DatabaseService({required this.shopId});

  // ==============================================================================
  // 1. RETAILER FUNCTIONS
  // ==============================================================================

  Stream<List<RetailerModel>> getRetailers() {
    return _db
        .collection('shops')
        .doc(shopId)
        .collection('retailers')
        .orderBy('name')
        .snapshots()
        .map((snapshot) => snapshot.docs
        .map((doc) => RetailerModel.fromDocument(doc))
        .toList());
  }

  Future<void> addRetailer(String name, String phone, String address) async {
    await _db.collection('shops').doc(shopId).collection('retailers').add({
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

  Future<void> updateRetailer(String id, Map<String, dynamic> data) async {
    await _db
        .collection('shops')
        .doc(shopId)
        .collection('retailers')
        .doc(id)
        .update(data);
  }

  // --- RECALCULATE BALANCE (THE MISSING FUNCTION) ---
  Future<void> recalculateBalance(String retailerId) async {
    try {
      // 1. Get all transactions for this retailer
      QuerySnapshot snapshot = await _db
          .collection('shops')
          .doc(shopId)
          .collection('transactions')
          .where('retailerId', isEqualTo: retailerId)
          .get();

      double trueBalance = 0;

      // 2. Sum them up manually
      for (var doc in snapshot.docs) {
        final data = doc.data() as Map<String, dynamic>;
        double amount = (data['amount'] ?? 0).toDouble();
        bool isCredit = data['isCredit'] ?? false;

        // Logic: Credit (Payment) reduces balance, Debit (Sale) increases it
        if (isCredit) {
          trueBalance -= amount;
        } else {
          trueBalance += amount;
        }
      }

      // 3. Force update the retailer's balance field
      await _db
          .collection('shops')
          .doc(shopId)
          .collection('retailers')
          .doc(retailerId)
          .update({'balance': trueBalance});

      print("Balance fixed for $retailerId: $trueBalance");
    } catch (e) {
      print("Error recalculating balance: $e");
    }
  }

  // ==============================================================================
  // 2. TRANSACTION FUNCTIONS
  // ==============================================================================

  Stream<List<TransactionModel>> getTransactions(String retailerId) {
    return _db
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

  Stream<List<TransactionModel>> getAllTransactions() {
    return _db
        .collection('shops')
        .doc(shopId)
        .collection('transactions')
        .orderBy('date', descending: true)
        .snapshots()
        .map((snapshot) => snapshot.docs
        .map((doc) => TransactionModel.fromDocument(doc))
        .toList());
  }

  Future<void> addTransaction({
    required String retailerId,
    required String retailerName,
    required double amount,
    required bool isCredit,
    required String details,
    required String billNumber,
    DateTime? customDate,
    String? providerName,
    String? imagePath,
  }) async {
    WriteBatch batch = _db.batch();

    DocumentReference transRef = _db.collection('shops').doc(shopId).collection('transactions').doc();

    batch.set(transRef, {
      'retailerId': retailerId,
      'retailerName': retailerName,
      'providerName': providerName ?? 'Satyam',
      'amount': amount,
      'isCredit': isCredit,
      'isCertified': false,
      'details': details,
      'billNumber': billNumber,
      'date': customDate ?? FieldValue.serverTimestamp(),
      'imagePath': imagePath ?? '',
    });

    DocumentReference retailerRef = _db.collection('shops').doc(shopId).collection('retailers').doc(retailerId);
    double impact = isCredit ? -amount : amount;

    batch.update(retailerRef, {
      'balance': FieldValue.increment(impact),
      'lastTransactionDate': FieldValue.serverTimestamp(),
    });

    await batch.commit();
  }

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
      DocumentReference retailerRef = _db.collection('shops').doc(shopId).collection('retailers').doc(retailerId);
      batch.update(retailerRef, {
        'balance': FieldValue.increment(netChange),
      });
    }

    await batch.commit();
  }

  Future<void> deleteTransaction(
      String transactionId, String retailerId, double amount, bool isCredit, bool isCertified) async {
    WriteBatch batch = _db.batch();

    DocumentReference transRef = _db.collection('shops').doc(shopId).collection('transactions').doc(transactionId);
    batch.delete(transRef);

    double revertAmount = 0;
    if (!isCredit) {
      revertAmount = -amount;
    } else {
      revertAmount = amount;
    }

    DocumentReference retailerRef = _db.collection('shops').doc(shopId).collection('retailers').doc(retailerId);
    batch.update(retailerRef, {
      'balance': FieldValue.increment(revertAmount),
    });

    await batch.commit();
  }

  Future<void> markAsCertified(String transactionId) async {
    await _db
        .collection('shops')
        .doc(shopId)
        .collection('transactions')
        .doc(transactionId)
        .update({'isCertified': true});
  }

  // ==============================================================================
  // 3. IMAGE UPLOAD
  // ==============================================================================

  Future<String> uploadImage(File imageFile) async {
    try {
      final bytes = await imageFile.readAsBytes();
      return base64Encode(bytes);
    } catch (e) {
      print("Error converting image: $e");
      return "";
    }
  }

  // ==============================================================================
  // 4. NOTIFICATION SYSTEM
  // ==============================================================================

  Future<void> checkInactiveRetailers() async {
    final now = DateTime.now();
    final fiveDaysAgo = now.subtract(const Duration(days: 7));

    QuerySnapshot snapshot = await _db.collection('shops').doc(shopId).collection('retailers').get();

    WriteBatch batch = _db.batch();
    bool hasUpdates = false;

    for (var doc in snapshot.docs) {
      final data = doc.data() as Map<String, dynamic>;

      if (!data.containsKey('lastTransactionDate')) continue;
      Timestamp? lastTs = data['lastTransactionDate'];
      if (lastTs == null) continue;

      DateTime lastDate = lastTs.toDate();
      double balance = (data['balance'] ?? 0).toDouble();

      if (lastDate.isBefore(fiveDaysAgo) && balance > 0) {
        String notifId = "${doc.id}_${now.year}_${now.month}_${now.day}";
        DocumentReference notifRef = _db.collection('shops').doc(shopId).collection('notifications').doc(notifId);

        batch.set(notifRef, {
          'title': 'Payment Reminder',
          'body': 'Inactive 7+ days. Due: ₹${balance.toStringAsFixed(0)}',
          'retailerId': doc.id,
          'retailerPhone': data['phone'] ?? '',
          'retailerName' : data['name'] ?? 'Customer',
          'balance': balance,
          'date': lastTs,
          'isRead': false,
        });
        hasUpdates = true;
      }
    }

    if (hasUpdates) {
      await batch.commit();
    }
  }

  Stream<DocumentSnapshot> getShopProfile() {
    return _db.collection('shops').doc(shopId).snapshots();
  }

  Future<void> updateShopProfile({required String name, required String phone, required String address}) async {
    await _db.collection('shops').doc(shopId).set({
      'ownerName': name,
      'shopPhone': phone,
      'shopAddress': address,
      'lastUpdated': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));
  }

  // --- DELETE RETAILER & ALL HISTORY ---
  Future<void> deleteRetailer(String retailerId) async {
    try {
      WriteBatch batch = _db.batch();

      // 1. Get all transactions for this retailer
      var transSnapshot = await _db
          .collection('shops')
          .doc(shopId)
          .collection('transactions')
          .where('retailerId', isEqualTo: retailerId)
          .get();

      // 2. Queue delete for every transaction
      for (var doc in transSnapshot.docs) {
        batch.delete(doc.reference);
      }

      // 3. Queue delete for the retailer profile itself
      DocumentReference retailerRef = _db
          .collection('shops')
          .doc(shopId)
          .collection('retailers')
          .doc(retailerId);

      batch.delete(retailerRef);

      // 4. Commit all deletions at once
      await batch.commit();

    } catch (e) {
      print("Error deleting retailer: $e");
      rethrow; // Pass error to UI
    }
  }

  // --- DELETE NOTIFICATION (Updated with shopId) ---
  Future<void> deleteNotification(String id) async {
    try {
      await _db.collection('shops').doc(shopId).collection('notifications').doc(id).delete();
    } catch (e) {
      print("Error deleting notification: $e");
    }
  }

  Stream<List<NotificationModel>> getNotifications() {
    return _db
        .collection('shops')
        .doc(shopId)
        .collection('notifications')
        .orderBy('date', descending: true)
        .snapshots()
        .map((snap) => snap.docs.map((doc) => NotificationModel.fromDocument(doc)).toList());
  }

  Future<void> markNotificationRead(String notifId) async {
    await _db.collection('shops').doc(shopId).collection('notifications').doc(notifId).update({'isRead': true});
  }
}