import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:satyam_nursery_and_traders/models/retailer_model.dart';
import 'package:satyam_nursery_and_traders/models/transaction_model.dart';

class DatabaseService {
  final FirebaseFirestore _db = FirebaseFirestore.instance;
  final String shopId;

  DatabaseService({required this.shopId});

  // --- RETAILER FUNCTIONS ---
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

  // --- TRANSACTION FUNCTIONS ---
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
  }) async {
    WriteBatch batch = _db.batch();

    DocumentReference transRef = _db
        .collection('shops')
        .doc(shopId)
        .collection('transactions')
        .doc();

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
      'imagePath': '',
    });

    DocumentReference retailerRef = _db
        .collection('shops')
        .doc(shopId)
        .collection('retailers')
        .doc(retailerId);

    // --- LOGIC CHANGE ---
    // If it is a CREDIT (Payment), we do NOT update balance yet. Waiting for Certification.
    // If it is a DEBIT (Sale), we update balance immediately (Because you gave goods).
    double impact = 0;
    if (!isCredit) {
      impact = amount; // Add to debt (Debit)
    }
    // If isCredit is true, impact remains 0.

    if (impact != 0) {
      batch.update(retailerRef, {
        'balance': FieldValue.increment(impact),
      });
    }

    await batch.commit();
  }

  // --- UPDATED: Now accepts Amount and RetailerID to update balance ---
  Future<void> markAsCertified(String transactionId, String retailerId, double amount) async {
    WriteBatch batch = _db.batch();

    // 1. Mark Transaction as Certified
    DocumentReference transRef = _db
        .collection('shops')
        .doc(shopId)
        .collection('transactions')
        .doc(transactionId);

    batch.update(transRef, {'isCertified': true});

    // 2. Update Retailer Balance (Now we actually count the payment)
    DocumentReference retailerRef = _db
        .collection('shops')
        .doc(shopId)
        .collection('retailers')
        .doc(retailerId);

    // Credit means money received -> reduces balance
    batch.update(retailerRef, {
      'balance': FieldValue.increment(-amount)
    });

    await batch.commit();
  }

  // --- UPDATED: Now checks isCertified before reverting ---
  Future<void> deleteTransaction(
      String transactionId, String retailerId, double amount, bool isCredit, bool isCertified) async {
    WriteBatch batch = _db.batch();

    DocumentReference transRef = _db
        .collection('shops')
        .doc(shopId)
        .collection('transactions')
        .doc(transactionId);

    batch.delete(transRef);

    DocumentReference retailerRef = _db
        .collection('shops')
        .doc(shopId)
        .collection('retailers')
        .doc(retailerId);

    // LOGIC:
    // If it was DEBIT (!isCredit), we revert it (subtract amount).
    // If it was CREDIT (isCredit):
    //    - If Certified: We revert it (add amount back).
    //    - If NOT Certified: We do nothing (because it never affected balance).

    double revertAmount = 0;

    if (!isCredit) {
      revertAmount = -amount; // Revert debit
    } else {
      // It is a Credit
      if (isCertified) {
        revertAmount = amount; // Revert credit
      } else {
        revertAmount = 0; // Don't touch balance
      }
    }

    if (revertAmount != 0) {
      batch.update(retailerRef, {
        'balance': FieldValue.increment(revertAmount),
      });
    }

    await batch.commit();
  }
}