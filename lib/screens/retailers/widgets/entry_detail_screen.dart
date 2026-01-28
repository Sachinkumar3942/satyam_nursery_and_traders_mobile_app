import 'package:flutter/material.dart';

class EntryDetailScreen extends StatelessWidget {
  final String customerName;
  final String date;
  final String time;
  final String balance;
  final String billNumber; // 'ref' from your previous code
  final String details;
  final String amount;
  final bool isCredit; // true if "You got" (Green), false if "You gave" (Red)

  const EntryDetailScreen({
    Key? key,
    required this.customerName,
    required this.date,
    required this.time,
    required this.balance,
    required this.billNumber,
    required this.details,
    required this.amount,
    required this.isCredit,
  }) : super(key: key);

  @override
  Widget build(BuildContext context) {
    Color primaryColor = Colors.blue[900]!;
    Color amountColor = isCredit ? Colors.green : Colors.red;
    String typeLabel = isCredit ? "You got" : "You gave";

    return Scaffold(
      backgroundColor: Colors.grey[100],
      appBar: AppBar(
        backgroundColor: primaryColor,
        title: const Text("Entry Details", style: TextStyle(color: Colors.white)),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: Colors.white),
          onPressed: () => Navigator.pop(context),
        ),
        elevation: 0,
      ),
      body: Column(
        children: [
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(16.0),
              child: Column(
                children: [
                  // 1. MAIN CARD
                  Container(
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(8),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.grey.withOpacity(0.2),
                          blurRadius: 4,
                          spreadRadius: 1,
                        )
                      ],
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        // Header: Name, Date, Amount
                        Padding(
                          padding: const EdgeInsets.all(16.0),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Expanded(
                                child: Row(
                                  children: [
                                    CircleAvatar(
                                      radius: 20,
                                      backgroundColor: primaryColor,
                                      child: Text(
                                        customerName.isNotEmpty ? customerName[0].toUpperCase() : "?",
                                        style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
                                      ),
                                    ),
                                    const SizedBox(width: 12),


                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            customerName,
                                            style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                                            // 3. IMPORTANT: Add overflow handling
                                            overflow: TextOverflow.ellipsis,
                                            maxLines: 1,
                                          ),
                                          const SizedBox(height: 4),
                                          Text(
                                            "$date • $time",
                                            style: const TextStyle(color: Colors.grey, fontSize: 12),
                                            overflow: TextOverflow.ellipsis,
                                            maxLines: 1,
                                          ),
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                              ),

                              // Add a small gap between name and amount so they don't touch
                              const SizedBox(width: 8),

                              // Right Side: Amount (Keeps its natural width)
                              Column(
                                crossAxisAlignment: CrossAxisAlignment.end,
                                children: [
                                  Text(
                                    "₹ $amount",
                                    style: TextStyle(
                                      color: amountColor,
                                      fontWeight: FontWeight.bold,
                                      fontSize: 18,
                                    ),
                                  ),
                                  Text(
                                    typeLabel,
                                    style: const TextStyle(color: Colors.grey, fontSize: 12),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                        const Divider(height: 1),

                        // Details Section
                        Padding(
                          padding: const EdgeInsets.all(16.0),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text("Details", style: TextStyle(color: Colors.grey, fontSize: 12)),
                              const SizedBox(height: 4),
                              Text(details, style: const TextStyle(fontSize: 14)),
                              const SizedBox(height: 20),

                              const Text("Photo Attachments", style: TextStyle(color: Colors.grey, fontSize: 12)),
                              const SizedBox(height: 8),
                              // Placeholder for Image
                              Container(
                                height: 60,
                                width: 60,
                                decoration: BoxDecoration(
                                  border: Border.all(color: Colors.grey[300]!),
                                  borderRadius: BorderRadius.circular(4),
                                ),
                                child: Icon(Icons.image, color: Colors.grey[400]),
                              ),
                              const SizedBox(height: 20),

                              Row(
                                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                children: [
                                  Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      const Text("Bill Number", style: TextStyle(color: Colors.grey, fontSize: 12)),
                                      const SizedBox(height: 4),
                                      Text(billNumber, style: const TextStyle(fontSize: 14)),
                                    ],
                                  ),
                                  TextButton(
                                    onPressed: () {},
                                    child: const Text("View Details"),
                                  )
                                ],
                              ),
                              const SizedBox(height: 10),
                              const Divider(),
                              const SizedBox(height: 10),

                              Row(
                                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                children: [
                                  const Text("Running Balance", style: TextStyle(fontWeight: FontWeight.bold)),
                                  Text(
                                    "₹ $balance",
                                    style: const TextStyle(color: Colors.red, fontWeight: FontWeight.bold),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 10),

                              // Edit Button
                              Center(
                                child: TextButton.icon(
                                  onPressed: () {},
                                  icon: Icon(Icons.edit, size: 16, color: primaryColor),
                                  label: Text("EDIT ENTRY", style: TextStyle(color: primaryColor, fontWeight: FontWeight.bold)),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 16),

                  // 2. SMS Status Card
                  // Container(
                  //   width: double.infinity,
                  //   padding: const EdgeInsets.all(16),
                  //   decoration: BoxDecoration(
                  //     color: Colors.white,
                  //     borderRadius: BorderRadius.circular(8),
                  //   ),
                  //   child: Column(
                  //     crossAxisAlignment: CrossAxisAlignment.start,
                  //     children: [
                  //       Row(
                  //         children: [
                  //           const Icon(Icons.sms_failed_outlined, size: 16, color: Colors.black54),
                  //           const SizedBox(width: 8),
                  //           const Text("SMS disabled", style: TextStyle(fontWeight: FontWeight.bold)),
                  //         ],
                  //       ),
                  //       const SizedBox(height: 8),
                  //       Container(
                  //         padding: const EdgeInsets.all(12),
                  //         decoration: BoxDecoration(
                  //           color: Colors.grey[100],
                  //           borderRadius: BorderRadius.circular(4),
                  //         ),
                  //         child: Column(
                  //           crossAxisAlignment: CrossAxisAlignment.start,
                  //           children: [
                  //             Text("$typeLabel: ₹ $amount"),
                  //             Text("Balance: ₹ $balance"),
                  //             const Text("https://khatabook.com/t/WtaciAVqD1", style: TextStyle(color: Colors.blue)),
                  //           ],
                  //         ),
                  //       )
                  //     ],
                  //   ),
                  // ),
                ],
              ),
            ),
          ),

          // 3. Bottom Action Bar
          Container(
            color: Colors.white,
            padding: const EdgeInsets.all(16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(Icons.cloud_done, size: 16, color: Colors.grey[600]),
                    const SizedBox(width: 4),
                    Text("Entry is backed up", style: TextStyle(color: Colors.grey[600], fontSize: 12)),
                  ],
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: () {},
                        icon: const Icon(Icons.delete_outline, color: Colors.red),
                        label: const Text("DELETE", style: TextStyle(color: Colors.red)),
                        style: OutlinedButton.styleFrom(
                          side: const BorderSide(color: Colors.red),
                          padding: const EdgeInsets.symmetric(vertical: 12),
                        ),
                      ),
                    ),
                    const SizedBox(width: 16),
                    Expanded(
                      child: ElevatedButton.icon(
                        onPressed: () {},
                        icon: const Icon(Icons.share, color: Colors.white),
                        label: const Text("SHARE", style: TextStyle(color: Colors.white)),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: primaryColor,
                          padding: const EdgeInsets.symmetric(vertical: 12),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}