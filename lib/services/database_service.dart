import 'dart:convert';
import 'dart:io';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:satyam_nursery_and_traders/models/retailer_model.dart';
import 'package:satyam_nursery_and_traders/models/notification_model.dart';
import 'package:satyam_nursery_and_traders/models/transaction_model.dart';

class DatabaseService {
  final FirebaseFirestore _db = FirebaseFirestore.instance;

  // --- UPDATED: Dynamic Shop ID (Passed from Main.dart) ---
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
      'lastTransactionDate': FieldValue.serverTimestamp(), // Track activity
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

  // --- ADD TRANSACTION (Updates Balance & Last Active Date) ---
  Future<void> addTransaction({
    required String retailerId,
    required String retailerName,
    required double amount,
    required bool isCredit,
    required String details,
    required String billNumber,
    DateTime? customDate,
    String? providerName,
    String? imagePath, // Optional Base64 Image string
  }) async {
    WriteBatch batch = _db.batch();

    // 1. Create Transaction Ref
    DocumentReference transRef = _db.collection('shops').doc(shopId).collection('transactions').doc();

    batch.set(transRef, {
      'retailerId': retailerId,
      'retailerName': retailerName,
      'providerName': providerName ?? 'Satyam',
      'amount': amount,
      'isCredit': isCredit,
      'isCertified': false, // Default unverified
      'details': details,
      'billNumber': billNumber,
      'date': customDate ?? FieldValue.serverTimestamp(),
      'imagePath': imagePath ?? '',
    });

    // 2. Update Retailer Balance & Activity
    DocumentReference retailerRef = _db.collection('shops').doc(shopId).collection('retailers').doc(retailerId);

    // Logic: Credit (Payment) reduces balance (-), Debit (Sale) increases balance (+)
    double impact = isCredit ? -amount : amount;

    batch.update(retailerRef, {
      'balance': FieldValue.increment(impact),
      'lastTransactionDate': FieldValue.serverTimestamp(), // Mark as active today
    });

    await batch.commit();
  }

  // --- UPDATE TRANSACTION (Edits Entry & Fixes Balance) ---
  Future<void> updateTransaction({
    required String transactionId,
    required String retailerId,
    required double oldAmount,
    required bool oldIsCredit,
    required double newAmount,
    required String newDetails,
    required String newBillNumber,
    required DateTime newDate,
    String? newImagePath,
  }) async {
    WriteBatch batch = _db.batch();

    // 1. Update Transaction Doc
    DocumentReference transRef = _db.collection('shops').doc(shopId).collection('transactions').doc(transactionId);

    Map<String, dynamic> updateData = {
      'amount': newAmount,
      'details': newDetails,
      'billNumber': newBillNumber,
      'date': newDate,
    };
    if (newImagePath != null) updateData['imagePath'] = newImagePath;

    batch.update(transRef, updateData);

    // 2. Fix Retailer Balance
    // Step A: Reverse old impact
    double reverseOld = oldIsCredit ? oldAmount : -oldAmount;
    // Step B: Apply new impact
    double applyNew = oldIsCredit ? -newAmount : newAmount;

    double netChange = reverseOld + applyNew;

    if (netChange != 0) {
      DocumentReference retailerRef = _db.collection('shops').doc(shopId).collection('retailers').doc(retailerId);
      batch.update(retailerRef, {
        'balance': FieldValue.increment(netChange),
      });
    }

    await batch.commit();
  }

  // --- DELETE TRANSACTION (Reverts Balance) ---
  Future<void> deleteTransaction(
      String transactionId, String retailerId, double amount, bool isCredit, bool isCertified) async {
    WriteBatch batch = _db.batch();

    // 1. Delete Doc
    DocumentReference transRef = _db.collection('shops').doc(shopId).collection('transactions').doc(transactionId);
    batch.delete(transRef);

    // 2. Revert Balance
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

  // --- MARK AS CERTIFIED (Just updates flag) ---
  Future<void> markAsCertified(String transactionId) async {
    await _db
        .collection('shops')
        .doc(shopId)
        .collection('transactions')
        .doc(transactionId)
        .update({'isCertified': true});
  }

  // ==============================================================================
  // 3. IMAGE UPLOAD (BASE64 - FREE)
  // ==============================================================================

  Future<String> uploadImage(File imageFile) async {
    try {
      final bytes = await imageFile.readAsBytes();
      return base64Encode(bytes); // Returns long text string
    } catch (e) {
      print("Error converting image: $e");
      return "";
    }
  }

  // ==============================================================================
  // 4. NOTIFICATION SYSTEM (5-DAY INACTIVITY CHECK)
  // ==============================================================================

  Future<void> checkInactiveRetailers() async {
    final now = DateTime.now();
    final fiveDaysAgo = now.subtract(const Duration(days: 5));

    // Get all retailers
    QuerySnapshot snapshot = await _db.collection('shops').doc(shopId).collection('retailers').get();

    WriteBatch batch = _db.batch();
    bool hasUpdates = false;

    for (var doc in snapshot.docs) {
      final data = doc.data() as Map<String, dynamic>;

      // Skip if missing data
      if (!data.containsKey('lastTransactionDate')) continue;
      Timestamp? lastTs = data['lastTransactionDate'];
      if (lastTs == null) continue;

      DateTime lastDate = lastTs.toDate();
      double balance = (data['balance'] ?? 0).toDouble();

      // RULE: Inactive for 5+ days AND Balance > 0 (They owe money)
      if (lastDate.isBefore(fiveDaysAgo) && balance > 0) {

        // Use a unique ID based on date to prevent duplicate alerts per day
        String notifId = "${doc.id}_${now.year}_${now.month}_${now.day}";
        DocumentReference notifRef = _db.collection('shops').doc(shopId).collection('notifications').doc(notifId);

        batch.set(notifRef, {
          'title': 'Payment Reminder',
          'body': 'Inactive 5+ days. Due: ₹${balance.toStringAsFixed(0)}',
          'retailerId': doc.id,
          'retailerPhone': data['phone'] ?? '',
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

  // 1. Get Profile Data
  Stream<DocumentSnapshot> getShopProfile() {
    return _db.collection('shops').doc(shopId).snapshots();
  }

  // 2. Update Profile Data
  Future<void> updateShopProfile({required String name, required String phone, required String address}) async {
    await _db.collection('shops').doc(shopId).set({
      'ownerName': name,
      'shopPhone': phone,
      'shopAddress': address,
      'lastUpdated': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true)); // Merge ensures we don't wipe other data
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