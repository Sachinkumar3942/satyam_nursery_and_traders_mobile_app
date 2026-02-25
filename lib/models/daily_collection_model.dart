import 'package:cloud_firestore/cloud_firestore.dart';

class DailyCollectionModel {
  final String id;
  final DateTime date;
  final String collectorName;
  final String approverName;
  final double totalAmount;
  final List<dynamic> details;
  final String imageBase64;

  DailyCollectionModel({
    required this.id,
    required this.date,
    required this.collectorName,
    required this.approverName,
    required this.totalAmount,
    required this.details,
    required this.imageBase64,
  });

  factory DailyCollectionModel.fromMap(Map<String, dynamic> data, String documentId) {
    return DailyCollectionModel(
      id: documentId,
      date: (data['date'] as Timestamp).toDate(),
      collectorName: data['collectorName'] ?? 'Unknown',
      approverName: data['approverName'] ?? 'Unknown',
      totalAmount: (data['totalAmount'] ?? 0).toDouble(),
      details: data['details'] ?? [],
      imageBase64: data['imageBase64'] ?? '',
    );
  }
}