import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:satyam_nursery_and_traders/models/transaction_model.dart';
import 'package:satyam_nursery_and_traders/services/database_service.dart';
import 'package:intl/intl.dart';

class EntryDetailScreen extends StatelessWidget {
  final TransactionModel transaction;
  final String customerName;

  const EntryDetailScreen({
    super.key,
    required this.transaction,
    required this.customerName,
  });

  @override
  Widget build(BuildContext context) {
    final dbService = Provider.of<DatabaseService>(context, listen: false);
    Color color = transaction.isCredit ? Colors.green : Colors.red;
    String typeLabel = transaction.isCredit ? "You got" : "You gave";

    return Scaffold(
      backgroundColor: Colors.grey[100],
      appBar: AppBar(title: const Text("Entry Details"), backgroundColor: Colors.blue[900]),
      body: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          children: [
            Card(
              child: Padding(
                padding: const EdgeInsets.all(20.0),
                child: Column(
                  children: [
                    Text(customerName, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                    const SizedBox(height: 10),
                    Text("₹ ${transaction.amount.toStringAsFixed(0)}", style: TextStyle(fontSize: 32, fontWeight: FontWeight.bold, color: color)),
                    Text(typeLabel, style: const TextStyle(color: Colors.grey)),
                    const Divider(height: 30),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text("Date"),
                        Text(DateFormat('dd MMM yyyy, hh:mm a').format(transaction.date)),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text("Bill/Ref"),
                        Text(transaction.billNumber.isEmpty ? "-" : transaction.billNumber),
                      ],
                    ),
                  ],
                ),
              ),
            ),
            const Spacer(),
            SizedBox(
              width: double.infinity,
              child: OutlinedButton.icon(
                style: OutlinedButton.styleFrom(
                  side: const BorderSide(color: Colors.red),
                  padding: const EdgeInsets.symmetric(vertical: 16),
                ),
                icon: const Icon(Icons.delete, color: Colors.red),
                label: const Text("DELETE ENTRY", style: TextStyle(color: Colors.red, fontWeight: FontWeight.bold)),
                onPressed: () async {
                  bool? confirm = await showDialog(
                    context: context,
                    builder: (ctx) => AlertDialog(
                      title: const Text("Delete Entry?"),
                      content: const Text("This will revert the balance (if applicable)."),
                      actions: [
                        TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text("Cancel")),
                        TextButton(onPressed: () => Navigator.pop(ctx, true), child: const Text("Delete", style: TextStyle(color: Colors.red))),
                      ],
                    ),
                  );

                  if (confirm == true) {
                    await dbService.deleteTransaction(
                        transaction.id,
                        transaction.retailerId,
                        transaction.amount,
                        transaction.isCredit,
                        transaction.isCertified // --- UPDATED: Pass isCertified
                    );
                    Navigator.pop(context);
                  }
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}