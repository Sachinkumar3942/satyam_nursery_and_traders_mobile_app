import 'package:cloud_firestore/cloud_firestore.dart';

class NotificationModel {
  final String id;
  final String title;
  final String body;
  final String retailerId;
  final String retailerName;
  final String retailerPhone; // Needed for the auto-message
  final double balance;      // Needed for the auto-message
  final DateTime date;
  final bool isRead;

  NotificationModel({
    required this.id,
    required this.title,
    required this.body,
    required this.retailerId,
    required this.retailerName,
    required this.retailerPhone,
    required this.balance,
    required this.date,
    required this.isRead,
  });

  factory NotificationModel.fromDocument(DocumentSnapshot doc) {
    return NotificationModel(
      id: doc.id,
      title: doc['title'],
      body: doc['body'],
      retailerId: doc['retailerId'],
      retailerName: doc['retailerName'] ?? '',
      retailerPhone: doc['retailerPhone'] ?? '',
      balance: (doc['balance'] ?? 0).toDouble(),
      date: (doc['date'] as Timestamp).toDate(),
      isRead: doc['isRead'] ?? false,
    );
  }
}