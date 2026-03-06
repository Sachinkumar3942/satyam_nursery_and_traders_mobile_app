import 'package:cloud_firestore/cloud_firestore.dart';

class TransactionModel {
  final String id;
  final String retailerId;
  final String retailerName;
  final String category;
  final String providerName;
  final double amount;
  final bool isCredit;
  final bool isCertified;
  final String details;
  final String billNumber;
  final DateTime date;
  final String imagePath;
  final double runningBalance;

  TransactionModel({
    required this.id,
    required this.retailerId,
    required this.retailerName,
    this.category = 'retailers',
    this.providerName = 'Satyam', // Default value
    required this.amount,
    required this.isCredit,
    this.isCertified = false,
    required this.details,
    required this.billNumber,
    required this.date,
    this.imagePath = '',
    required this.runningBalance,
  });

  // Convert Firebase Document to Dart Object
  factory TransactionModel.fromDocument(DocumentSnapshot doc) {
    Map<String, dynamic> data = doc.data() as Map<String, dynamic>;
    return TransactionModel(
      id: doc.id,
      retailerId: data['retailerId'] ?? '',
      retailerName: data['retailerName'] ?? 'Unknown',
      category: data['category'] ?? 'retailers',
      providerName: data['providerName'] ?? 'Satyam',
      amount: (data['amount'] ?? 0).toDouble(),
      isCredit: data['isCredit'] ?? false,
      isCertified: data['isCertified'] ?? false,
      details: data['details'] ?? '',
      billNumber: data['billNumber'] ?? '',
      date: (data['date'] as Timestamp?)?.toDate() ?? DateTime.now(),
      imagePath: data['imagePath'] ?? '',
      runningBalance: (data['runningBalance'] ?? 0).toDouble(),
    );
  }

  // Convert Dart Object to Map for Firebase
  Map<String, dynamic> toMap() {
    return {
      'retailerId': retailerId,
      'retailerName': retailerName,
      'category' : category,
      'providerName': providerName,
      'amount': amount,
      'isCredit': isCredit,
      'isCertified': isCertified,
      'details': details,
      'billNumber': billNumber,
      'date': date,
      'imagePath': imagePath,
      'runningBalance': runningBalance,
    };
  }
}