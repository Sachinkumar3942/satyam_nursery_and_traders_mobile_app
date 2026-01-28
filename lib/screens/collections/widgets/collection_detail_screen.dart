import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:satyam_nursery_and_traders/screens/collections/CollectionScreen.dart';

class CollectionDetailScreen extends StatefulWidget {
  final CollectionModel collection;

  const CollectionDetailScreen({super.key, required this.collection});

  @override
  State<CollectionDetailScreen> createState() => _CollectionDetailScreenState();
}

class _CollectionDetailScreenState extends State<CollectionDetailScreen> {
  late bool isFuture;

  @override
  void initState() {
    super.initState();
    DateTime now = DateTime.now();
    DateTime today = DateTime(now.year, now.month, now.day);
    DateTime itemDate = DateTime(widget.collection.date.year, widget.collection.date.month, widget.collection.date.day);
    isFuture = itemDate.isAfter(today);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.grey[100],
      appBar: AppBar(
        backgroundColor: Colors.blue[900],
        title: const Text("Entry Details", style: TextStyle(color: Colors.white)),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: Colors.white),
          onPressed: () => Navigator.pop(context, true),
        ),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          children: [
            Card(
              elevation: 2,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              child: Padding(
                padding: const EdgeInsets.all(16.0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // --- FIX: UPDATED ROW LAYOUT ---
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        // 1. Avatar (Fixed Size)
                        CircleAvatar(
                          radius: 24,
                          backgroundColor: Colors.blue[100],
                          child: Text(
                            widget.collection.retailerName.isNotEmpty
                                ? widget.collection.retailerName.substring(0, 1).toUpperCase()
                                : "?",
                            style: TextStyle(color: Colors.blue[900], fontWeight: FontWeight.bold),
                          ),
                        ),

                        const SizedBox(width: 12),

                        // 2. Name & Date (Flexible / Expanded)
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                widget.collection.retailerName,
                                maxLines: 1, // Force single line
                                overflow: TextOverflow.ellipsis, // Add "..." if too long
                                style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                DateFormat('dd MMM yy • hh:mm a').format(widget.collection.date),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(fontSize: 12, color: Colors.grey[600]),
                              ),
                            ],
                          ),
                        ),

                        const SizedBox(width: 8),

                        // 3. Amount (Unconstrained width, but kept visible)
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            Text(
                              "₹ ${widget.collection.amount.toStringAsFixed(0)}",
                              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                            ),
                            const Text(
                              "You got",
                              style: TextStyle(fontSize: 12, color: Colors.grey),
                            ),
                          ],
                        ),
                      ],
                    ),
                    // ------------------------------------

                    const Divider(height: 30),

                    // --- CERTIFY SECTION ---
                    if (isFuture)
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(12),
                        color: Colors.amber.withOpacity(0.1),
                        child: const Center(
                            child: Text("Upcoming Transaction", style: TextStyle(color: Colors.amber, fontWeight: FontWeight.bold))
                        ),
                      )
                    else if (widget.collection.isCertified)
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        decoration: BoxDecoration(
                          color: Colors.green.withOpacity(0.1),
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(color: Colors.green),
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            const Icon(Icons.check_circle, color: Colors.green),
                            const SizedBox(width: 8),
                            Text(
                              "CERTIFIED",
                              style: TextStyle(color: Colors.green[800], fontWeight: FontWeight.bold, fontSize: 16),
                            ),
                          ],
                        ),
                      )
                    else
                      InkWell(
                        onTap: () {
                          setState(() {
                            widget.collection.isCertified = true;
                          });
                        },
                        child: Container(
                          width: double.infinity,
                          padding: const EdgeInsets.symmetric(vertical: 12),
                          decoration: BoxDecoration(
                            color: Colors.grey[100],
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(color: Colors.blue),
                          ),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Text(
                                "Mark as Certified",
                                style: TextStyle(color: Colors.blue[800], fontWeight: FontWeight.bold, fontSize: 16),
                              ),
                              const SizedBox(width: 10),
                              Icon(Icons.radio_button_unchecked, color: Colors.blue[800]),
                            ],
                          ),
                        ),
                      ),

                    const Divider(height: 30),

                    _buildLabel("Details"),
                    const Text("Cash Payment", style: TextStyle(fontSize: 15, fontWeight: FontWeight.w500)),
                    const SizedBox(height: 4),
                    Text(
                      "Provider: ${widget.collection.providerName}",
                      style: TextStyle(fontSize: 14, color: Colors.grey[700]),
                      overflow: TextOverflow.ellipsis,
                      maxLines: 2,
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildLabel(String text) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 4.0),
      child: Text(text, style: TextStyle(fontSize: 12, color: Colors.grey[600])),
    );
  }
}