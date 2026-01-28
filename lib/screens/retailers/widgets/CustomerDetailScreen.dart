import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:satyam_nursery_and_traders/models/retailer_model.dart';
import 'package:satyam_nursery_and_traders/models/transaction_model.dart';
import 'package:satyam_nursery_and_traders/services/database_service.dart';
import 'package:satyam_nursery_and_traders/screens/retailers/widgets/customer_profile_screen.dart';
import 'package:satyam_nursery_and_traders/screens/retailers/widgets/entry_detail_screen.dart';
import 'package:intl/intl.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:telephony/telephony.dart';
import 'package:flutter_phone_direct_caller/flutter_phone_direct_caller.dart'; // IMPORT THIS
import 'dart:io';

class CustomerDetailScreen extends StatefulWidget {
  final RetailerModel retailer;

  const CustomerDetailScreen({super.key, required this.retailer});

  @override
  State<CustomerDetailScreen> createState() => _CustomerDetailScreenState();
}

class _CustomerDetailScreenState extends State<CustomerDetailScreen> {
  final Telephony telephony = Telephony.instance;

  // 1. DIRECT CALL FUNCTION (Updated)
  void _makePhoneCall(String phoneNumber) async {
    // This connects the call immediately without opening the dial pad
    await FlutterPhoneDirectCaller.callNumber(phoneNumber);
  }

  // 2. WHATSAPP FUNCTION
  void _sendWhatsAppReminder() async {
    if (widget.retailer.balance <= 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text("No payment pending to remind!")),
      );
      return;
    }

    String phone = widget.retailer.phone;
    String name = widget.retailer.name;
    String amount = widget.retailer.balance.toStringAsFixed(0);
    String message = "Hello $name, Greetings from Satyam Nursery. Your pending balance is ₹ $amount. Please pay at your earliest convenience.";

    String cleanPhone = phone.replaceAll(RegExp(r'\D'), '');
    if (!cleanPhone.startsWith('91')) {
      cleanPhone = '91$cleanPhone';
    }

    Uri whatsappUrl;
    if (Platform.isAndroid) {
      whatsappUrl = Uri.parse("whatsapp://send?phone=$cleanPhone&text=${Uri.encodeComponent(message)}");
    } else {
      whatsappUrl = Uri.parse("https://wa.me/$cleanPhone?text=${Uri.encodeComponent(message)}");
    }

    try {
      if (await canLaunchUrl(whatsappUrl)) {
        await launchUrl(whatsappUrl);
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text("WhatsApp not installed or could not launch.")),
        );
      }
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text("Error: $e")));
    }
  }

  // 3. SMS FUNCTION
  void _sendBackgroundSms() async {
    if (widget.retailer.balance <= 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text("No payment pending to remind!")),
      );
      return;
    }

    bool? permissionsGranted = await telephony.requestPhoneAndSmsPermissions;
    if (permissionsGranted != true) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text("SMS Permission Denied")));
      return;
    }

    String amount = widget.retailer.balance.toStringAsFixed(0);
    String name = widget.retailer.name;
    String message = "Hello $name, Greetings from Satyam Nursery. Your pending balance is Rs. $amount. Please pay soon.";

    try {
      await telephony.sendSms(
        to: widget.retailer.phone,
        message: message,
        isMultipart: true,
      );
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text("SMS Sent Successfully!"), backgroundColor: Colors.green),
      );
    } catch (e) {
      final Uri smsLaunchUri = Uri(
        scheme: 'sms',
        path: widget.retailer.phone,
        queryParameters: <String, String>{'body': message},
      );
      if (await canLaunchUrl(smsLaunchUri)) await launchUrl(smsLaunchUri);
    }
  }

  @override
  Widget build(BuildContext context) {
    final dbService = Provider.of<DatabaseService>(context, listen: false);

    return Scaffold(
      backgroundColor: Colors.grey[100],
      appBar: AppBar(
        backgroundColor: Colors.blue[900],
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: Colors.white),
          onPressed: () => Navigator.pop(context),
        ),
        titleSpacing: 0,
        title: InkWell(
          onTap: () {
            Navigator.push(
              context,
              MaterialPageRoute(builder: (context) => CustomerProfileScreen(retailer: widget.retailer)),
            );
          },
          child: Row(
            children: [
              CircleAvatar(
                radius: 18,
                backgroundColor: Colors.white,
                child: Text(
                  widget.retailer.name.isNotEmpty ? widget.retailer.name[0].toUpperCase() : "C",
                  style: TextStyle(color: Colors.blue[900], fontWeight: FontWeight.bold),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      widget.retailer.name,
                      style: const TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.bold),
                      overflow: TextOverflow.ellipsis,
                    ),
                    const Text("View settings", style: TextStyle(color: Colors.white70, fontSize: 12)),
                  ],
                ),
              ),
            ],
          ),
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.call, color: Colors.white),
            onPressed: () => _makePhoneCall(widget.retailer.phone),
          ),
        ],
      ),
      body: Column(
        children: [
          // --- TOP SUMMARY ---
          Container(
            color: Colors.blue[900],
            padding: const EdgeInsets.only(bottom: 20, left: 16, right: 16),
            child: Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(8)),
              child: Column(
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(widget.retailer.balance >= 0 ? "You will get" : "You will give",
                          style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w500)),
                      Text(
                        "₹ ${widget.retailer.balance.abs().toStringAsFixed(0)}",
                        style: TextStyle(
                            fontSize: 22, fontWeight: FontWeight.bold,
                            color: widget.retailer.balance >= 0 ? Colors.red : Colors.green),
                      ),
                    ],
                  ),
                  const Divider(height: 24),
                  InkWell(
                    onTap: () async {
                      DateTime? picked = await showDatePicker(
                          context: context, initialDate: DateTime.now(), firstDate: DateTime.now(), lastDate: DateTime(2100));
                      if (picked != null) {
                        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text("Reminder set for ${DateFormat('dd MMM').format(picked)}")));
                      }
                    },
                    child: Row(
                      children: [
                        const Icon(Icons.calendar_today, size: 16, color: Colors.blue),
                        const SizedBox(width: 8),
                        const Expanded(child: Text("Set collection reminder", style: TextStyle(color: Colors.black54))),
                        Text("SET DATE", style: TextStyle(color: Colors.blue[900], fontWeight: FontWeight.bold, fontSize: 12)),
                      ],
                    ),
                  )
                ],
              ),
            ),
          ),

          // --- ACTION BUTTONS ---
          Container(
            color: Colors.white,
            padding: const EdgeInsets.symmetric(vertical: 12),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: [
                _buildActionIcon(Icons.picture_as_pdf, "Report", () {}),
                _buildActionIcon(Icons.facebook , "WhatsApp", _sendWhatsAppReminder),
                _buildActionIcon(Icons.sms, "SMS", _sendBackgroundSms),
              ],
            ),
          ),
          const SizedBox(height: 8),

          // --- TRANSACTION LIST ---
          Expanded(
            child: StreamBuilder<List<TransactionModel>>(
              stream: dbService.getTransactions(widget.retailer.id),
              builder: (context, snapshot) {
                if (snapshot.hasError) return Center(child: Text("Error: ${snapshot.error}", style: const TextStyle(color: Colors.red)));
                if (snapshot.connectionState == ConnectionState.waiting) return const Center(child: CircularProgressIndicator());

                final transactions = snapshot.data ?? [];
                if (transactions.isEmpty) return const Center(child: Text("No entries yet."));

                double runningBal = widget.retailer.balance;

                return ListView.builder(
                  itemCount: transactions.length,
                  itemBuilder: (context, index) {
                    final item = transactions[index];
                    double currentRowBal = runningBal;

                    if (item.isCredit) runningBal += item.amount;
                    else runningBal -= item.amount;

                    bool showHeader = false;
                    if (index == 0) {
                      showHeader = true;
                    } else {
                      final prevDate = transactions[index - 1].date;
                      if (!DateUtils.isSameDay(prevDate, item.date)) showHeader = true;
                    }

                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        if (showHeader)
                          Padding(
                            padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 16),
                            child: Center(
                                child: Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                                    decoration: BoxDecoration(color: Colors.grey[300], borderRadius: BorderRadius.circular(12)),
                                    child: Text(DateFormat('dd MMM yy').format(item.date),
                                        style: const TextStyle(fontSize: 12, color: Colors.black54, fontWeight: FontWeight.bold)))),
                          ),
                        InkWell(
                          onTap: () {
                            Navigator.push(context, MaterialPageRoute(builder: (context) => EntryDetailScreen(transaction: item, customerName: widget.retailer.name)));
                          },
                          child: Container(
                            color: Colors.white,
                            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(DateFormat('dd MMM • hh:mm a').format(item.date), style: const TextStyle(fontSize: 12, color: Colors.grey)),
                                    const SizedBox(height: 4),
                                    Text("Bal. ₹ ${currentRowBal.toStringAsFixed(0)}", style: const TextStyle(fontSize: 13, fontWeight: FontWeight.bold)),
                                    const SizedBox(height: 4),
                                    Text(item.details.isEmpty ? (item.billNumber.isNotEmpty ? "Bill: ${item.billNumber}" : "Cash") : item.details, style: const TextStyle(fontSize: 14, color: Colors.black54)),
                                  ],
                                ),
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                  decoration: BoxDecoration(
                                    color: item.isCredit ? Colors.green[50] : Colors.red[50],
                                    borderRadius: BorderRadius.circular(4),
                                  ),
                                  child: Text("₹ ${item.amount.toStringAsFixed(0)}",
                                      style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: item.isCredit ? Colors.green[800] : Colors.red[800])),
                                ),
                              ],
                            ),
                          ),
                        ),
                        Divider(height: 1, color: Colors.grey[200]),
                      ],
                    );
                  },
                );
              },
            ),
          ),

          // --- BOTTOM BUTTONS ---
          Container(
            padding: const EdgeInsets.all(12),
            color: Colors.white,
            child: Row(
              children: [
                Expanded(
                  child: ElevatedButton(
                    style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFFD32F2F),
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6))),
                    onPressed: () => _showAddEntryDialog(context, dbService, false),
                    child: const Text("YOU GAVE ₹", style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 16)),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: ElevatedButton(
                    style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF388E3C),
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6))),
                    onPressed: () => _showAddEntryDialog(context, dbService, true),
                    child: const Text("YOU GOT ₹", style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 16)),
                  ),
                ),
              ],
            ),
          )
        ],
      ),
    );
  }

  Widget _buildActionIcon(IconData icon, String label, VoidCallback onTap) {
    return InkWell(
      onTap: onTap,
      child: Column(
        children: [
          Icon(icon, color: Colors.grey[700], size: 24),
          const SizedBox(height: 4),
          Text(label, style: TextStyle(fontSize: 12, color: Colors.grey[700])),
        ],
      ),
    );
  }

  void _showAddEntryDialog(BuildContext context, DatabaseService db, bool isCredit) {
    final amountCtrl = TextEditingController();
    final detailsCtrl = TextEditingController();
    final billCtrl = TextEditingController();

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(isCredit ? "You Received Payment" : "You Gave Items"),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(controller: amountCtrl, keyboardType: TextInputType.number, autofocus: true, decoration: const InputDecoration(labelText: "Amount (₹)")),
              const SizedBox(height: 10),
              TextField(controller: detailsCtrl, decoration: const InputDecoration(labelText: "Details")),
              const SizedBox(height: 10),
              TextField(controller: billCtrl, decoration: const InputDecoration(labelText: "Bill No.")),
            ],
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text("Cancel")),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: isCredit ? Colors.green : Colors.red),
            onPressed: () async {
              if (amountCtrl.text.isNotEmpty) {
                await db.addTransaction(
                    retailerId: widget.retailer.id,
                    retailerName: widget.retailer.name,
                    amount: double.parse(amountCtrl.text),
                    isCredit: isCredit,
                    details: detailsCtrl.text,
                    billNumber: billCtrl.text);
                Navigator.pop(ctx);
              }
            },
            child: const Text("Save", style: TextStyle(color: Colors.white)),
          )
        ],
      ),
    );
  }
}