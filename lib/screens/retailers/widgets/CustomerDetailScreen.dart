import 'package:flutter/material.dart';
import 'package:satyam_nursery_and_traders/screens/retailers/widgets/customer_profile_screen.dart';
import 'package:satyam_nursery_and_traders/screens/retailers/widgets/date_picker_sheet.dart';
import 'package:satyam_nursery_and_traders/screens/retailers/widgets/entry_detail_screen.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:telephony/telephony.dart';
import 'dart:io';
import 'package:flutter_phone_direct_caller/flutter_phone_direct_caller.dart';
import 'package:android_alarm_manager_plus/android_alarm_manager_plus.dart';
import 'package:satyam_nursery_and_traders/screens/retailers/services/background_sms_service.dart';


class CustomerDetailScreen extends StatefulWidget {
  final String name;
  final String imagePath;
  final String amount;

  const CustomerDetailScreen({
    super.key,
    required this.name,
    this.imagePath = "",
    this.amount = "-456",
  });

  @override
  State<CustomerDetailScreen> createState() => _CustomerDetailScreenState();
}

class _CustomerDetailScreenState extends State<CustomerDetailScreen> {
  // Mock data for the transaction list to match your image
  final Telephony telephony = Telephony.instance;
  DateTime? _reminderDate;

  final List<Map<String, dynamic>> transactions = [
    {
      "date": "15 Jan 26",
      "time": "11:30 AM",
      "balance": "45754",
      "ref": "AC-1214",
      "got": 50000, // Amount you received
      "gave": 0,
      "isGot": true,
    },
    {
      "date": "03 Jan 26",
      "time": "11:50 AM",
      "balance": "3,39,857",
      "ref": "AC-1214",
      "got": 30000,
      "gave": 0,
      "isGot": true,
    },
    {
      "date": "22 Dec 25",
      "time": "05:13 PM",
      "balance": "3,69,857",
      "ref": "Bill No. 2300",
      "details": "Cash\n8/247",
      "got": 0,
      "gave": 80456,
      "isGot": true,
    },
  ];

  Future<void> _callNumberDirectly(String phoneNumber) async {
    if (phoneNumber.isNotEmpty) {
      bool? res = await FlutterPhoneDirectCaller.callNumber(phoneNumber);
      if (res == null || !res) {
        print("Could not initiate call");
      }
    }
  }

  Future<void> _sendWhatsApp(String phoneNumber) async {
    String message = "Hello, here is a reminder about your balance.";
    String url;
    if (Platform.isAndroid) {
      url =
          "whatsapp://send?phone=$phoneNumber&text=${Uri.encodeComponent(message)}";
    } else {
      url = "https://wa.me/$phoneNumber?text=${Uri.encodeComponent(message)}";
    }
    try {
      if (await canLaunchUrl(Uri.parse(url))) {
        await launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication);
      } else {
        final webUrl =
            "https://wa.me/$phoneNumber?text=${Uri.encodeComponent(message)}";
        if (await canLaunchUrl(Uri.parse(webUrl))) {
          await launchUrl(
            Uri.parse(webUrl),
            mode: LaunchMode.externalApplication,
          );
        } else {
          throw 'Could not launch WhatsApp';
        }
      }
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text("WhatsApp not installed or could not launch."),
        ),
      );
    }
  }

  void _scheduleSmsReminder(DateTime date) async {
    DateTime scheduledTime = DateTime(
      date.year,
      date.month,
      date.day,
      10,
      0,
    );


    if (scheduledTime.isBefore(DateTime.now())) {
      scheduledTime = scheduledTime.add(const Duration(days: 1));
    }

    // 2. Schedule the Alarm
    await AndroidAlarmManager.oneShotAt(
      scheduledTime,
      // Use a unique ID for each customer if possible (e.g., convert phone to int)
      // For now, we use a random ID or 1
      1,
      sendScheduledSms , // The function from Step 3
      exact: true,
      wakeup: true, // Wake up the phone if screen is off
    );

    print("📅 SMS Scheduled for: $scheduledTime");
  }

  void _sendBackgroundSMS(String phoneNumber) async {
    try {
      bool? permissionsGranted = await telephony.requestPhoneAndSmsPermissions;

      if (permissionsGranted == true) {
        telephony.sendSms(
          to: phoneNumber,
          message: "Hello, here is a reminder about your balance.",
          statusListener: (SendStatus status) {
            if (status == SendStatus.SENT) {
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text("SMS Sent Successfully!")),
              );
            }
          },
        );
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text("SMS permission not granted.")),
        );
      }
    } catch (e) {
      // Handle error (e.g., on devices without SIM)
      print("Error sending SMS: $e");
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text("Failed to send SMS.")));
    }
  }

  @override
  Widget build(BuildContext context) {
    // Get the initials for the avatar if image is missing
    String initials = widget.name.isNotEmpty ? widget.name[0] : "C";
    if (widget.name.contains(" ")) {
      var parts = widget.name.split(" ");
      if (parts.length > 1) initials = "${parts[0][0]}${parts[1][0]}";
    }

    return Scaffold(
      backgroundColor: Colors.grey[100],
      appBar: AppBar(
        backgroundColor: Colors.blue[900],
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: Colors.white),
          onPressed: () => Navigator.pop(context),
        ),
        titleSpacing: 0,
        title: GestureDetector(
          onTap: () {
            // Navigate to the new Profile Screen
            Navigator.push(
              context,
              MaterialPageRoute(
                builder: (context) => CustomerProfileScreen(
                  name: widget.name,
                  phoneNumber: "9876543210",
                ),
              ),
            );
          },
          child: Row(
            children: [
              CircleAvatar(
                radius: 20,
                backgroundColor: Colors.white,
                child: Text(
                  // Logic to get initials (e.g., taking first letter)
                  widget.name.isNotEmpty ? widget.name[0].toUpperCase() : "?",
                  style: TextStyle(
                    color: Colors.blue[900],
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      widget.name,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                      ),
                      overflow: TextOverflow.ellipsis,
                    ),
                    const Text(
                      "View settings",
                      style: TextStyle(color: Colors.white70, fontSize: 12),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.phone, color: Colors.white),
            onPressed: () {
              _callNumberDirectly("7061870817");
            },
          ),
        ],
        elevation: 0,
      ),
      body: Column(
        children: [
          // 1. Top Section (Blue Background + Summary Card)
          Container(
            color: Colors.blue[900],
            padding: EdgeInsets.only(left: 16, right: 16, bottom: 20),
            child: Card(
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(8),
              ),
              child: Padding(
                padding: EdgeInsets.all(16.0),
                child: Column(
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          (widget.amount.startsWith('-'))
                              ? "You will give"
                              : "You will get",
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w500,
                            color: Colors.black87,
                          ),
                        ),
                        Text(
                          (widget.amount.startsWith('-'))
                              ? "₹ ${widget.amount.substring(1)}"
                              : "₹ ${widget.amount}",
                          style: TextStyle(
                            fontSize: 20,
                            fontWeight: FontWeight.bold,
                            color: (widget.amount.startsWith('-'))
                                ? Colors.green
                                : Colors.red,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    const Divider(height: 1),
                    const SizedBox(height: 10),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Expanded(
                          child: Row(
                            children: [
                              // Change Icon color if date is set
                              Icon(
                                Icons.calendar_today,
                                size: 16,
                                color: _reminderDate == null ? Colors.black54 : Colors.blue[900],
                              ),
                              const SizedBox(width: 8),
                              Flexible(
                                child: Text(
                                  // CONDITIONAL TEXT LOGIC:
                                  _reminderDate == null
                                      ? "Set collection reminder"
                                      : "Due on: ${_reminderDate!.day}/${_reminderDate!.month}/${_reminderDate!.year}",
                                  style: TextStyle(
                                    // Make text darker/bolder if a date is set
                                    color: _reminderDate == null ? Colors.black54 : Colors.black87,
                                    fontWeight: _reminderDate == null ? FontWeight.normal : FontWeight.w600,
                                  ),
                                  overflow: TextOverflow.ellipsis,
                                  maxLines: 1,
                                ),
                              ),
                            ],
                          ),
                        ),

                        TextButton(
                          onPressed: () {
                            showDateSelectionSheet(
                              context: context,
                              name: widget.name,
                              currentDate: _reminderDate,
                              onDateSelected: (DateTime? selectedDate) {
                                setState(() {
                                  _reminderDate = selectedDate;
                                });

                                // --- NEW LOGIC ADDED HERE ---
                                if (selectedDate != null) {
                                  // 1. If a date is chosen, schedule the SMS
                                  _scheduleSmsReminder(selectedDate);

                                  ScaffoldMessenger.of(context).showSnackBar(
                                    SnackBar(content: Text("Auto-SMS scheduled for ${selectedDate.toString().split(' ')[0]}")),
                                  );
                                } else {
                                  // 2. If date is null (removed), cancel the alarm
                                  // Note: Use the same ID (1) you used in _scheduleSmsReminder
                                  AndroidAlarmManager.cancel(1);

                                  ScaffoldMessenger.of(context).showSnackBar(
                                    const SnackBar(content: Text("Reminder and Auto-SMS removed")),
                                  );
                                }
                                // ---------------------------
                              },
                            );
                          },
                          child: Text(_reminderDate == null ? "SET DATE" : "CHANGE"),
                        )
                      ],
                    )
                  ],
                ),
              ),
            ),
          ),

          // 2. Action Buttons (Report, Reminder, SMS)
          Container(
            color: Colors.white,
            padding: const EdgeInsets.symmetric(vertical: 12),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: [
                _buildActionIcon(Icons.picture_as_pdf, "Report", () {}),
                _buildActionIcon(Icons.facebook, "Reminder", () {
                  String cleanNumber = "917061870817";
                  _sendWhatsApp(cleanNumber);
                }),
                _buildActionIcon(Icons.sms_outlined, "SMS", () {
                  _sendBackgroundSMS("7061870817");
                }),
              ],
            ),
          ),

          const SizedBox(height: 10),

          // 3. List Headers
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 8),
            child: Row(
              children: const [
                Expanded(
                  flex: 4,
                  child: Text(
                    "ENTRIES",
                    style: TextStyle(color: Colors.grey, fontSize: 12),
                  ),
                ),
                Expanded(
                  flex: 3,
                  child: Text(
                    "YOU GAVE",
                    textAlign: TextAlign.right,
                    style: TextStyle(color: Colors.grey, fontSize: 12),
                  ),
                ),
                Expanded(
                  flex: 3,
                  child: Text(
                    "YOU GOT",
                    textAlign: TextAlign.right,
                    style: TextStyle(color: Colors.grey, fontSize: 12),
                  ),
                ),
              ],
            ),
          ),

          // 4. Transaction List
          Expanded(
            child: ListView.builder(
              itemCount: transactions.length,
              itemBuilder: (context, index) {
                final item = transactions[index];
                return Container(
                  color: Colors.white,
                  padding: const EdgeInsets.symmetric(
                    vertical: 12,
                    horizontal: 16,
                  ),
                  margin: const EdgeInsets.only(bottom: 1), // Separator line
                  child: InkWell(
                    onTap: () {
                      // Determine if it is Credit ("You got") or Debit ("You gave")
                      bool isCredit = item['got']!=0;
                      String amount = isCredit ? item['got'].toString() : item['gave'].toString();

                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (context) => EntryDetailScreen(
                            customerName: widget.name, // Pass widget.name here
                            date: item['date'],
                            time: item['time'],
                            balance: item['balance'],
                            billNumber: item['ref'],
                            details: item['details'] ?? "Cash", // Fallback if details missing
                            amount: amount,
                            isCredit: isCredit,
                          ),
                        ),
                      );
                    },
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 8.0), // Add padding for touch target
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          // Left Side: Date & Details
                          Expanded(
                            flex: 4,
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  "${item['date']} • ${item['time']}",
                                  style: const TextStyle(
                                    fontSize: 12,
                                    color: Colors.black54,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                  decoration: BoxDecoration(
                                    color: Colors.grey[200],
                                    borderRadius: BorderRadius.circular(4),
                                  ),
                                  child: Text(
                                    "Bal. ₹ ${item['balance']}",
                                    style: TextStyle(fontSize: 11, color: Colors.grey[700]),
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  item['ref'],
                                  style: const TextStyle(fontSize: 14, color: Colors.black87),
                                ),
                                if (item.containsKey('details')) ...[
                                  const SizedBox(height: 2),
                                  Text(
                                    item['details'],
                                    style: const TextStyle(fontSize: 12, color: Colors.black45),
                                  ),
                                ],
                              ],
                            ),
                          ),

                          // Middle: You Gave (Red)
                          Expanded(
                            flex: 3,
                            child: item['gave'].toString().isNotEmpty
                                ? Text(
                              "₹ ${item['gave']}",
                              textAlign: TextAlign.right,
                              style: const TextStyle(color: Colors.red, fontWeight: FontWeight.bold),
                            )
                                : const SizedBox(),
                          ),

                          // Right: You Got (Green)
                          Expanded(
                            flex: 3,
                            child: item['got'].toString().isNotEmpty
                                ? Text(
                              "₹ ${item['got']}",
                              textAlign: TextAlign.right,
                              style: const TextStyle(color: Colors.green, fontWeight: FontWeight.bold),
                            )
                                : const SizedBox(),
                          ),
                        ],
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
        ],
      ),

      // 5. Bottom Navigation Buttons
      bottomNavigationBar: Container(
        color: Colors.white,
        padding: const EdgeInsets.all(12),
        child: Row(
          children: [
            Expanded(
              child: ElevatedButton(
                onPressed: () {},
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.red[700],
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(4),
                  ),
                ),
                child: const Text(
                  "YOU GAVE ₹",
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.bold,
                    color: Colors.white,
                  ),
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: ElevatedButton(
                onPressed: () {},
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.green[700],
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(4),
                  ),
                ),
                child: const Text(
                  "YOU GOT ₹",
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.bold,
                    color: Colors.white,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // Helper widget for the top actions (PDF, Whatsapp, SMS)
  Widget _buildActionIcon(IconData icon, String label, VoidCallback onTap) {
    return InkWell(
      // Wrap in InkWell for clickability
      onTap: onTap,
      child: Column(
        children: [
          Icon(icon, color: Colors.grey[700], size: 24),
          const SizedBox(height: 4),
          Text(label, style: TextStyle(color: Colors.grey[700], fontSize: 12)),
        ],
      ),
    );
  }
}
