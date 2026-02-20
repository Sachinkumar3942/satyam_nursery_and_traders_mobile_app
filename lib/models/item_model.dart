import 'package:cloud_firestore/cloud_firestore.dart';

class ItemModel {
  final String id;
  final String name;
  final double salesPrice;
  final double purchasePrice;
  final double stockQuantity;
  final String unit; // e.g., PCS, KG, PKT

  ItemModel({
    required this.id,
    required this.name,
    required this.salesPrice,
    required this.purchasePrice,
    required this.stockQuantity,
    required this.unit,
  });

  factory ItemModel.fromDocument(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>;
    return ItemModel(
      id: doc.id,
      name: data['name'] ?? '',
      salesPrice: (data['salesPrice'] ?? 0).toDouble(),
      purchasePrice: (data['purchasePrice'] ?? 0).toDouble(),
      stockQuantity: (data['stockQuantity'] ?? 0).toDouble(),
      unit: data['unit'] ?? 'PCS',
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'name': name,
      'salesPrice': salesPrice,
      'purchasePrice': purchasePrice,
      'stockQuantity': stockQuantity,
      'unit': unit,
    };
  }
}