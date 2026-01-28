import 'package:cloud_firestore/cloud_firestore.dart';

class TransactionModel {
  final String id;
  final String retailerId;
  final String retailerName; // Stored here to show in list easily
  final String providerName; // e.g., "Satyam"
  final double amount;
  final bool isCredit;       // true = You Got (Green), false = You Gave (Red)
  final bool isCertified;    // true = Green Checkmark
  final String details;      // e.g., "Cash", "Online"
  final String billNumber;   // "Ref" or "Bill No"
  final DateTime date;
  final String imagePath;    // For retailer avatar (optional)

  TransactionModel({
    required this.id,
    required this.retailerId,
    required this.retailerName,
    this.providerName = 'Satyam', // Default value
    required this.amount,
    required this.isCredit,
    this.isCertified = false,
    required this.details,
    required this.billNumber,
    required this.date,
    this.imagePath = '',
  });

  // Convert Firebase Document to Dart Object
  factory TransactionModel.fromDocument(DocumentSnapshot doc) {
    Map<String, dynamic> data = doc.data() as Map<String, dynamic>;
    return TransactionModel(
      id: doc.id,
      retailerId: data['retailerId'] ?? '',
      retailerName: data['retailerName'] ?? 'Unknown',
      providerName: data['providerName'] ?? 'Satyam',
      amount: (data['amount'] ?? 0).toDouble(),
      isCredit: data['isCredit'] ?? false,
      isCertified: data['isCertified'] ?? false,
      details: data['details'] ?? '',
      billNumber: data['billNumber'] ?? '',
      date: (data['date'] as Timestamp?)?.toDate() ?? DateTime.now(),
      imagePath: data['imagePath'] ?? '',
    );
  }

  // Convert Dart Object to Map for Firebase
  Map<String, dynamic> toMap() {
    return {
      'retailerId': retailerId,
      'retailerName': retailerName,
      'providerName': providerName,
      'amount': amount,
      'isCredit': isCredit,
      'isCertified': isCertified,
      'details': details,
      'billNumber': billNumber,
      'date': date,
      'imagePath': imagePath,
    };
  }
}