import 'package:cloud_firestore/cloud_firestore.dart';

class RetailerModel {
  final String id;
  final String name;
  final String phone;
  final String address;
  final String gstin;
  final String imagePath; // Optional: URL from storage
  final double balance; // Positive = You Get, Negative = You Give
  final DateTime createdAt;
  final DateTime? updatedAt;
  final DateTime? lastTransactionDate;

  RetailerModel({
    required this.id,
    required this.name,
    required this.phone,
    required this.address,
    this.gstin = '',
    this.imagePath = '',
    this.balance = 0.0,
    required this.createdAt,
    this.updatedAt,
    this.lastTransactionDate,
  });

  factory RetailerModel.fromDocument(DocumentSnapshot doc) {
    Map<String, dynamic> data = doc.data() as Map<String, dynamic>;
    return RetailerModel(
      id: doc.id,
      name: data['name'] ?? '',
      phone: data['phone'] ?? '',
      address: data['address'] ?? '',
      gstin: data['gstin'] ?? '',
      imagePath: data['imagePath'] ?? '',
      balance: (data['balance'] ?? 0).toDouble(),
      createdAt: (data['createdAt'] as Timestamp?)?.toDate() ?? DateTime.now(),
      updatedAt: (data['updatedAt'] as Timestamp?)?.toDate(),
      lastTransactionDate: (data['lastTransactionDate'] as Timestamp?)?.toDate(),
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'name': name,
      'phone': phone,
      'address': address,
      'gstin': gstin,
      'imagePath': imagePath,
      'balance': balance,
      'createdAt': createdAt,
      'lastTransactionDate': lastTransactionDate,
    };
  }
}