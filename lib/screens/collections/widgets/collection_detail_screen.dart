import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import 'package:satyam_nursery_and_traders/models/transaction_model.dart';
import 'package:satyam_nursery_and_traders/services/database_service.dart';

class CollectionDetailScreen extends StatefulWidget {
  final TransactionModel transaction;
  const CollectionDetailScreen({super.key, required this.transaction});

  @override
  State<CollectionDetailScreen> createState() => _CollectionDetailScreenState();
}

class _CollectionDetailScreenState extends State<CollectionDetailScreen> {
  late bool _isCertified;

  @override
  void initState() {
    super.initState();
    _isCertified = widget.transaction.isCertified;
  }

  void _markAsCertified() async {
    if (_isCertified) return;

    setState(() => _isCertified = true);

    // UPDATED CALL: Passing RetailerID and Amount to update balance
    await Provider.of<DatabaseService>(context, listen: false)
        .markAsCertified(widget.transaction.id, widget.transaction.retailerId, widget.transaction.amount);

    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text("Certified! Balance Updated.")));
  }

  @override
  Widget build(BuildContext context) {
    // Check if Future Transaction (Tomorrow or later)
    bool isFuture = widget.transaction.date.isAfter(DateTime.now()) &&
        !DateUtils.isSameDay(widget.transaction.date, DateTime.now());

    return Scaffold(
      appBar: AppBar(title: const Text("Entry Details"), backgroundColor: Colors.blue[900]),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                CircleAvatar(radius: 30, child: Text(widget.transaction.retailerName[0])),
                const SizedBox(height: 10),
                Text(widget.transaction.retailerName, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
                Text(DateFormat('dd MMM yyyy').format(widget.transaction.date)),
                const Divider(height: 30),
                Text(
                    "₹ ${widget.transaction.amount.toStringAsFixed(0)}",
                    style: TextStyle(
                        fontSize: 30,
                        fontWeight: FontWeight.bold,
                        color: widget.transaction.isCredit ? Colors.green : Colors.red
                    )
                ),
                const SizedBox(height: 20),

                // --- CONDITIONALLY SHOW BUTTON ---
                if (isFuture)
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: Colors.amber[100],
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: Colors.orange),
                    ),
                    child: FittedBox(
                      child: const Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(Icons.access_time, color: Colors.orange),
                          SizedBox(width: 8),
                          Text("Scheduled Future Payment", style: TextStyle(fontWeight: FontWeight.bold, color: Colors.deepOrange)),
                        ],
                      ),
                    )
                  )
                else
                  InkWell(
                    onTap: _isCertified ? null : _markAsCertified,
                    child: Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: _isCertified ? Colors.green[100] : Colors.grey[200],
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: _isCertified ? Colors.green : Colors.grey),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(
                              _isCertified ? Icons.lock : Icons.check_circle_outline,
                              color: _isCertified ? Colors.green : Colors.grey
                          ),
                          const SizedBox(width: 8),
                          Text(
                              _isCertified ? "CERTIFIED (Locked)" : "Mark as Certified",
                              style: TextStyle(
                                  fontWeight: FontWeight.bold,
                                  color: _isCertified ? Colors.green[800] : Colors.black
                              )
                          ),
                        ],
                      ),
                    ),
                  ),

                if (_isCertified)
                  const Padding(
                    padding: EdgeInsets.only(top: 8.0),
                    child: Text("This entry is verified and cannot be changed.", style: TextStyle(fontSize: 12, color: Colors.grey)),
                  ),

                // DELETE BUTTON (Updated for safety)
                if (!_isCertified) ...[
                  const SizedBox(height: 20),
                  TextButton.icon(
                      onPressed: () async {
                        await Provider.of<DatabaseService>(context, listen: false).deleteTransaction(
                            widget.transaction.id,
                            widget.transaction.retailerId,
                            widget.transaction.amount,
                            widget.transaction.isCredit,
                            widget.transaction.isCertified // Pass certification status
                        );
                        Navigator.pop(context);
                      },
                      icon: const Icon(Icons.delete, color: Colors.red),
                      label: const Text("Delete Entry", style: TextStyle(color: Colors.red))
                  )
                ]
              ],
            ),
          ),
        ),
      ),
    );
  }
}