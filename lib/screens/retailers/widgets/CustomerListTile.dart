import 'package:flutter/material.dart';
import 'package:satyam_nursery_and_traders/models/retailer_model.dart';
import 'package:satyam_nursery_and_traders/screens/retailers/widgets/CustomerDetailScreen.dart';

class CustomerListTile extends StatelessWidget {
  final RetailerModel retailerModel;

  const CustomerListTile({super.key, required this.retailerModel});

  @override
  Widget build(BuildContext context) {
    // Logic: Positive Balance = You Get (Red), Negative = You Give (Green)
    bool isYouGet = retailerModel.balance >= 0;
    Color balanceColor = isYouGet ? Colors.red : Colors.green;

    return Container(
      color: Colors.white,
      padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 16),
      margin: const EdgeInsets.only(bottom: 1),
      child: Row(
        children: [
          CircleAvatar(
            radius: 22,
            backgroundColor: Colors.indigo[100],
            child: Text(
              retailerModel.name.isNotEmpty ? retailerModel.name[0].toUpperCase() : "?",
              style: const TextStyle(fontWeight: FontWeight.bold, color: Colors.indigo),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: InkWell(
              onTap: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (context) => CustomerDetailScreen(retailer: retailerModel),
                  ),
                );
              },
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    retailerModel.name,
                    style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w500),
                  ),
                  const SizedBox(height: 4),
                  Text("Tap to view transactions", style: TextStyle(fontSize: 12, color: Colors.grey[600])),
                ],
              ),
            ),
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                "₹ ${retailerModel.balance.abs().toStringAsFixed(0)}",
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                  color: balanceColor,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                isYouGet ? "You'll Get" : "You'll Give",
                style: TextStyle(fontSize: 10, color: Colors.grey[600]),
              )
            ],
          ),
        ],
      ),
    );
  }
}