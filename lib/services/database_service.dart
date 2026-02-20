import 'dart:io';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:satyam_nursery_and_traders/models/retailer_model.dart';
import 'package:satyam_nursery_and_traders/models/transaction_model.dart';
import 'package:satyam_nursery_and_traders/models/notification_model.dart';

import '../models/item_model.dart';

class DatabaseService {
  final FirebaseFirestore _db = FirebaseFirestore.instance;
  final String shopId;
  final String collectionPath; // 'retailers' or 'customers'

  DatabaseService({
    required this.shopId,
    required this.collectionPath,
  });

  // ==============================================================================
  // 1. ONE-TIME MIGRATION TOOL (Fixes "No Collections Found" Issue)
  // ==============================================================================
  Future<void> runMigration() async {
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

  Stream<List<RetailerModel>> getRetailers() {
    return _db
        .collection('shops')
        .doc(shopId)
        .collection(collectionPath)
        .orderBy('lastTransactionDate', descending: true)
        .snapshots()
        .map((snapshot) => snapshot.docs
        .map((doc) => RetailerModel.fromDocument(doc))
        .toList());
  }

  Future<DocumentReference> addRetailerReturnRef(String name, String phone, String address) async {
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
    await addRetailerReturnRef(name, phone, address);
  }

  Future<void> updateRetailer(String id, Map<String, dynamic> data) async {
    await _db.collection('shops').doc(shopId).collection(collectionPath).doc(id).update(data);
  }

  Future<void> deleteRetailer(String id) async {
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
        .where('category', isEqualTo: collectionPath) // <--- CRITICAL FILTER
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
    bool isCertified=false,
  }) async {
    WriteBatch batch = _db.batch();

    DocumentReference transRef = _db.collection('shops').doc(shopId).collection('transactions').doc();

    batch.set(transRef, {
      'retailerId': retailerId,
      'retailerName': retailerName,
      'category': collectionPath, // <--- SAVES MODE ('retailers' or 'customers')
      'providerName': providerName ?? 'Satyam',
      'amount': amount,
      'isCredit': isCredit,
      'isCertified': false,
      'details': details,
      'billNumber': billNumber,
      'date': customDate ?? FieldValue.serverTimestamp(),
      'imagePath': imagePath ?? '',
    });

    DocumentReference retailerRef = _db.collection('shops').doc(shopId).collection(collectionPath).doc(retailerId);

    double impact = isCredit ? -amount : amount;

    batch.update(retailerRef, {
      'balance': FieldValue.increment(impact),
      'lastTransactionDate': customDate ?? FieldValue.serverTimestamp(),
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
      DocumentReference retailerRef = _db.collection('shops').doc(shopId).collection(collectionPath).doc(retailerId);
      batch.update(retailerRef, {
        'balance': FieldValue.increment(netChange),
      });
    }

    await batch.commit();
  }

  Stream<List<ItemModel>> getItems() {
    return _db
        .collection('shops')
        .doc(shopId)
        .collection('items')
        .orderBy('name')
        .snapshots()
        .map((snapshot) => snapshot.docs
        .map((doc) => ItemModel.fromDocument(doc))
        .toList());
  }

  Future<void> addItem({
    required String name,
    required double salesPrice,
    required double purchasePrice,
    required double stock,
    required String unit,
  }) async {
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
    await _db.collection('shops').doc(shopId).collection('items').doc(id).update(data);
  }

  Future<void> deleteItem(String id) async {
    await _db.collection('shops').doc(shopId).collection('items').doc(id).delete();
  }

  Future<void> deleteTransaction(String transactionId, String retailerId, double amount, bool isCredit, bool isCertified) async {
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
    await _db
        .collection('shops')
        .doc(shopId)
        .collection('transactions')
        .doc(transactionId)
        .update({'isCertified': true});
  }

  Future<void> recalculateBalance(String retailerId) async {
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

  Stream<List<NotificationModel>> getNotifications() {
    return _db
        .collection('shops')
        .doc(shopId)
        .collection('notifications')
        .orderBy('date', descending: true)
        .snapshots()
        .map((s) => s.docs.map((d) => NotificationModel.fromDocument(d)).toList());
  }

  Future<void> deleteNotification(String id) async {
    await _db.collection('shops').doc(shopId).collection('notifications').doc(id).delete();
  }

  Future<void> checkInactiveRetailers() async {
    final snapshot = await _db.collection('shops').doc(shopId).collection(collectionPath).get();
    final now = DateTime.now();
    final fiveDaysAgo = now.subtract(const Duration(days: 5));

    WriteBatch batch = _db.batch();
    bool hasUpdates = false;

    for (var doc in snapshot.docs) {
      final data = doc.data();
      Timestamp? lastTs = data['lastTransactionDate'];
      if (lastTs == null) continue;

      DateTime lastDate = lastTs.toDate();
      double balance = (data['balance'] ?? 0).toDouble();

      if (lastDate.isBefore(fiveDaysAgo) && balance > 0) {
        String notifId = "${doc.id}_${now.year}_${now.month}_${now.day}";
        DocumentReference notifRef = _db.collection('shops').doc(shopId).collection('notifications').doc(notifId);

        batch.set(notifRef, {
          'title': 'Payment Reminder',
          'body': 'Inactive 5+ days. Due: ₹${balance.toStringAsFixed(0)}',
          'retailerId': doc.id,
          'retailerPhone': data['phone'] ?? '',
          'retailerName': data['name'] ?? '',
          'balance': balance,
          'date': lastTs,
          'isRead': false,
        });
        hasUpdates = true;
      }
    }

    if (hasUpdates) await batch.commit();
  }

  // ==============================================================================
  // 5. MISC (Uploads & Profile)
  // ==============================================================================

  Future<String> uploadImage(File image) async {
    String fileName = DateTime.now().millisecondsSinceEpoch.toString();
    Reference ref = FirebaseStorage.instance.ref().child('receipts/$shopId/$fileName.jpg');
    UploadTask uploadTask = ref.putFile(image);
    TaskSnapshot snapshot = await uploadTask;
    return await snapshot.ref.getDownloadURL();
  }

  Stream<DocumentSnapshot> getShopProfile() {
    return _db.collection('shops').doc(shopId).snapshots();
  }

  // Updated to accept Map to fix positional argument error
  Future<void> updateShopProfile(Map<String, dynamic> data) async {
    await _db.collection('shops').doc(shopId).set(data, SetOptions(merge: true));
  }
}