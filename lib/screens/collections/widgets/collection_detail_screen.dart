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
  late TransactionModel _currentTransaction;

  // --- Indian Currency Formatter ---
  final NumberFormat _currencyFormat = NumberFormat('#,##,###');

  @override
  void initState() {
    super.initState();
    _currentTransaction = widget.transaction;
    _isCertified = widget.transaction.isCertified;
  }

  void _markAsCertified() async {
    if (_isCertified) return;
    setState(() => _isCertified = true);

    await Provider.of<DatabaseService>(context, listen: false)
        .markAsCertified(_currentTransaction.id);

    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text("Marked as Certified!")));
    }
  }

  void _showEditDialog() {
    final amountCtrl = TextEditingController(text: _currentTransaction.amount.toStringAsFixed(0));
    final detailsCtrl = TextEditingController(text: _currentTransaction.details);
    final billCtrl = TextEditingController(text: _currentTransaction.billNumber);
    DateTime selectedDate = _currentTransaction.date;

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (context, setStateDialog) {
          return AlertDialog(
            title: const Text("Edit Entry"),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextField(
                    controller: amountCtrl,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(labelText: "Amount", icon: Icon(Icons.currency_rupee)),
                  ),
                  TextField(
                    controller: detailsCtrl,
                    decoration: const InputDecoration(labelText: "Details", icon: Icon(Icons.description)),
                  ),
                  TextField(
                    controller: billCtrl,
                    decoration: const InputDecoration(labelText: "Bill No.", icon: Icon(Icons.receipt)),
                  ),
                  const SizedBox(height: 16),
                  Row(
                    children: [
                      const Icon(Icons.calendar_today, color: Colors.grey),
                      const SizedBox(width: 8),
                      Expanded(child: Text(DateFormat('dd MMM yyyy').format(selectedDate))),
                      const Spacer(),
                      TextButton(
                        onPressed: () async {
                          DateTime? picked = await showDatePicker(
                            context: context,
                            initialDate: selectedDate,
                            firstDate: DateTime(2000),
                            lastDate: DateTime(2100),
                          );
                          if (picked != null) {
                            setStateDialog(() => selectedDate = picked);
                          }
                        },
                        child: const Text("CHANGE"),
                      )
                    ],
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(onPressed: () => Navigator.pop(ctx), child: const Text("Cancel")),
              ElevatedButton(
                onPressed: () async {
                  if (amountCtrl.text.isNotEmpty) {
                    double newAmount = double.parse(amountCtrl.text);

                    // Call Database Update
                    await Provider.of<DatabaseService>(context, listen: false).updateTransaction(
                      transactionId: _currentTransaction.id,
                      retailerId: _currentTransaction.retailerId,
                      oldAmount: _currentTransaction.amount,
                      oldIsCredit: _currentTransaction.isCredit,
                      newAmount: newAmount,
                      // PASS EXISTING CREDIT STATUS (Since we aren't toggling type here)
                      newIsCredit: _currentTransaction.isCredit,
                      newDetails: detailsCtrl.text,
                      newBillNumber: billCtrl.text,
                      newDate: selectedDate,
                    );

                    // Update Local State so UI reflects changes immediately
                    if (mounted) {
                      setState(() {
                        _currentTransaction = TransactionModel(
                          id: _currentTransaction.id,
                          retailerId: _currentTransaction.retailerId,
                          retailerName: _currentTransaction.retailerName,
                          amount: newAmount,
                          isCredit: _currentTransaction.isCredit,
                          isCertified: _currentTransaction.isCertified,
                          details: detailsCtrl.text,
                          billNumber: billCtrl.text,
                          date: selectedDate,
                          imagePath: _currentTransaction.imagePath, // Keep existing image
                          runningBalance: _currentTransaction.runningBalance,
                        );
                      });
                      Navigator.pop(ctx);
                      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text("Entry Updated!")));
                    }
                  }
                },
                child: const Text("Save"),
              )
            ],
          );
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    bool isFuture = _currentTransaction.date.isAfter(DateTime.now()) &&
        !DateUtils.isSameDay(_currentTransaction.date, DateTime.now());

    return Scaffold(
      appBar: AppBar(
        title: const Text("Entry Details"),
        backgroundColor: Colors.blue[900],
        foregroundColor: Colors.white,
        actions: [
          // EDIT BUTTON
          IconButton(
            icon: const Icon(Icons.edit),
            onPressed: _showEditDialog,
          ),
        ],
      ),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: Card(
          elevation: 4,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                CircleAvatar(
                    radius: 30,
                    backgroundColor: Colors.blue[50],
                    child: Text(
                      _currentTransaction.retailerName.isNotEmpty ? _currentTransaction.retailerName[0] : "C",
                      style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold, color: Colors.blue[900]),
                    )
                ),
                const SizedBox(height: 10),
                Text(_currentTransaction.retailerName, style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold)),
                Text(DateFormat('dd MMM yyyy').format(_currentTransaction.date), style: const TextStyle(color: Colors.grey)),

                const Divider(height: 30),

                // --- AMOUNT DISPLAY WITH FORMATTER ---
                Text(
                    "₹ ${_currencyFormat.format(_currentTransaction.amount)}",
                    style: TextStyle(
                        fontSize: 32,
                        fontWeight: FontWeight.bold,
                        color: _currentTransaction.isCredit ? Colors.green : Colors.red
                    )
                ),

                if (_currentTransaction.billNumber.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 8.0),
                    child: Text("Bill No: ${_currentTransaction.billNumber}", style: const TextStyle(color: Colors.black87, fontWeight: FontWeight.w500)),
                  ),
                if (_currentTransaction.details.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 4.0),
                    child: Text(_currentTransaction.details, style: const TextStyle(color: Colors.grey)),
                  ),

                const SizedBox(height: 20),

                if (isFuture)
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: Colors.amber[100],
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: Colors.orange),
                    ),
                    child: const FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(Icons.access_time, color: Colors.orange),
                          SizedBox(width: 8),
                          Text("Scheduled Future Payment", style: TextStyle(fontWeight: FontWeight.bold, color: Colors.deepOrange)),
                        ],
                      ),
                    ),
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
                    child: Text("Verified Entry", style: TextStyle(fontSize: 12, color: Colors.grey)),
                  ),

                // DELETE BUTTON
                if (!_isCertified) ...[
                  const SizedBox(height: 20),
                  TextButton.icon(
                    onPressed: () async {
                      // Confirmation Dialog
                      bool? confirm = await showDialog(
                          context: context,
                          builder: (c) => AlertDialog(
                            title: const Text("Delete?"),
                            content: const Text("This cannot be undone."),
                            actions: [
                              TextButton(onPressed: () => Navigator.pop(c, false), child: const Text("Cancel")),
                              TextButton(onPressed: () => Navigator.pop(c, true), child: const Text("Delete", style: TextStyle(color: Colors.red))),
                            ],
                          )
                      );

                      if (confirm == true) {
                        await Provider.of<DatabaseService>(context, listen: false).deleteTransaction(
                            _currentTransaction.id,
                            _currentTransaction.retailerId,
                            _currentTransaction.amount,
                            _currentTransaction.isCredit,
                            _currentTransaction.isCertified
                        );
                        if (mounted) Navigator.pop(context);
                      }
                    },
                    icon: const Icon(Icons.delete, color: Colors.red),
                    label: const Text("Delete Entry", style: TextStyle(color: Colors.red)),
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