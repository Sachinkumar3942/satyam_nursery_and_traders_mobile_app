import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:intl/intl.dart';
import 'package:satyam_nursery_and_traders/services/database_service.dart';
import 'package:satyam_nursery_and_traders/services/report_service.dart';
import 'package:satyam_nursery_and_traders/models/retailer_model.dart';

class ChatbotScreen extends StatefulWidget {
  const ChatbotScreen({super.key});

  @override
  State<ChatbotScreen> createState() => _ChatbotScreenState();
}

class _ChatbotScreenState extends State<ChatbotScreen> {
  final TextEditingController _controller = TextEditingController();
  final List<Map<String, dynamic>> _messages = [
    {'text': "Hello! I am your Smart Assistant. 🤖\n\nYou can ask me to:\n1. Add a retailer (e.g. 'Add Amit 9876543210')\n2. Prepare reports (e.g. 'Give me sales report')\n3. Navigate (e.g. 'Go to collections')\n\nHow can I help?", 'isUser': false}
  ];
  bool _isTyping = false;

  void _sendMessage(String text) async {
    if (text.trim().isEmpty) return;

    setState(() {
      _messages.add({'text': text, 'isUser': true});
      _isTyping = true;
    });
    _controller.clear();

    // --- ARTIFICIAL DELAY FOR REALISM ---
    await Future.delayed(const Duration(milliseconds: 600));

    // --- PROCESS COMMAND ---
    String response = await _processCommand(text.toLowerCase());

    setState(() {
      _messages.add({'text': response, 'isUser': false});
      _isTyping = false;
    });
  }

  Future<String> _processCommand(String input) async {
    final db = Provider.of<DatabaseService>(context, listen: false);

    // ---------------------------------------------------------
    // 1. ADD RETAILER LOGIC
    // Input: "Add customer Ravi 9999999999"
    // ---------------------------------------------------------
    if (input.contains("add") && (input.contains("retailer") || input.contains("customer"))) {
      try {
        // Simple Regex to extract Phone (10 digits)
        RegExp phoneReg = RegExp(r'[6-9]\d{9}');
        Match? phoneMatch = phoneReg.firstMatch(input);

        if (phoneMatch != null) {
          String phone = phoneMatch.group(0)!;
          // Assume name is everything after "add customer" and before phone?
          // Simplification: asking user for details properly is safer.
          // Let's try to extract name:
          String temp = input.replaceAll("add", "").replaceAll("customer", "").replaceAll("retailer", "").replaceAll(phone, "").trim();
          String name = temp.split(" ").map((str) => str.isNotEmpty ? "${str[0].toUpperCase()}${str.substring(1)}" : "").join(" ");

          if (name.isEmpty) return "I found the phone number ($phone), but I didn't catch the name. Please say 'Add customer Name Phone'.";

          await db.addRetailer(name, phone, "Added via Chat");
          return "✅ Successfully added retailer **$name** with phone **$phone**!";
        } else {
          return "I couldn't find a valid phone number. Please try: 'Add customer Name 9876543210'";
        }
      } catch (e) {
        return "❌ Error adding retailer: $e";
      }
    }

    // ---------------------------------------------------------
    // 2. REPORT / PDF LOGIC
    // Input: "Prepare pdf" or "Give me report"
    // ---------------------------------------------------------
    if (input.contains("pdf") || input.contains("report") || input.contains("statement")) {
      try {
        // Fetch retailers to generate report
        var snapshot = await db.getRetailers().first;
        if (snapshot.isEmpty) return "No data available to generate a report.";

        // Call the service
        await ReportService.generateCustomerListReport(snapshot);
        return "📄 PDF Report generated and opened successfully!";
      } catch (e) {
        return "❌ Failed to generate PDF: $e";
      }
    }

    // ---------------------------------------------------------
    // 3. NAVIGATION LOGIC
    // Input: "Go to profile", "Open collections"
    // ---------------------------------------------------------
    if (input.contains("go to") || input.contains("open") || input.contains("show")) {
      if (input.contains("profile")) {
        // We can't navigate easily from here without context passing or closing sheet first.
        // We return a special code or instruction.
        return "To view your profile, tap the Menu icon (top right) > My Profile.";
      }
      if (input.contains("collection")) {
        return "Tap the 'Collections' tab at the bottom of the screen.";
      }
      if (input.contains("retailer") || input.contains("list")) {
        return "Tap the 'Retailers' tab at the bottom of the screen.";
      }
    }

    // ---------------------------------------------------------
    // 4. ADD TRANSACTION (Complex)
    // Input: "Received 5000 from Ravi"
    // ---------------------------------------------------------
    if (input.contains("received") || input.contains("got") || input.contains("paid")) {
      return "To add a transaction, please go to the Retailers list, search for the person, and tap 'You Got' or 'You Gave'. I can't do that directly yet to avoid mistakes!";
    }

    // ---------------------------------------------------------
    // 5. HELP / FALLBACK
    // ---------------------------------------------------------
    return "I didn't understand that. Try saying:\n• 'Add customer Ravi 9000012345'\n• 'Generate PDF report'\n• 'Where is my profile?'";
  }

  @override
  Widget build(BuildContext context) {
    bool isDark = Theme.of(context).brightness == Brightness.dark;

    return Container(
      decoration: BoxDecoration(
        color: Theme.of(context).scaffoldBackgroundColor,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
      ),
      child: Column(
        children: [
          // Header
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: isDark ? Colors.grey[900] : Colors.blue[900],
              borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
            ),
            child: Row(
              children: [
                const CircleAvatar(
                  backgroundColor: Colors.white,
                  child: Icon(Icons.smart_toy, color: Colors.blue),
                ),
                const SizedBox(width: 10),
                const Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text("Smart Assistant", style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 16)),
                    Text("Ask me anything...", style: TextStyle(color: Colors.white70, fontSize: 12)),
                  ],
                ),
                const Spacer(),
                IconButton(icon: const Icon(Icons.close, color: Colors.white), onPressed: () => Navigator.pop(context)),
              ],
            ),
          ),

          // Messages
          Expanded(
            child: ListView.builder(
              padding: const EdgeInsets.all(16),
              itemCount: _messages.length,
              itemBuilder: (context, index) {
                final msg = _messages[index];
                bool isUser = msg['isUser'];
                return Align(
                  alignment: isUser ? Alignment.centerRight : Alignment.centerLeft,
                  child: Container(
                    margin: const EdgeInsets.symmetric(vertical: 5),
                    padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 14),
                    decoration: BoxDecoration(
                      color: isUser ? (isDark ? Colors.blueAccent : Colors.blue[100]) : (isDark ? Colors.grey[800] : Colors.grey[200]),
                      borderRadius: BorderRadius.only(
                        topLeft: const Radius.circular(12),
                        topRight: const Radius.circular(12),
                        bottomLeft: isUser ? const Radius.circular(12) : Radius.zero,
                        bottomRight: isUser ? Radius.zero : const Radius.circular(12),
                      ),
                    ),
                    child: Text(
                      msg['text'],
                      style: TextStyle(color: isUser ? (isDark ? Colors.white : Colors.black) : (isDark ? Colors.white : Colors.black87)),
                    ),
                  ),
                );
              },
            ),
          ),

          if (_isTyping)
            const Padding(
              padding: EdgeInsets.only(left: 16, bottom: 10),
              child: Align(
                alignment: Alignment.centerLeft,
                child: Text("Smart Assistant is typing...", style: TextStyle(fontSize: 10, color: Colors.grey)),
              ),
            ),

          // Input
          Padding(
            padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom + 10, left: 10, right: 10, top: 5),
            child: Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _controller,
                    decoration: InputDecoration(
                      hintText: "Type a command...",
                      filled: true,
                      fillColor: isDark ? Colors.grey[800] : Colors.grey[100],
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(25), borderSide: BorderSide.none),
                      contentPadding: const EdgeInsets.symmetric(horizontal: 20),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                CircleAvatar(
                  radius: 24,
                  backgroundColor: Colors.blue[900],
                  child: IconButton(
                    icon: const Icon(Icons.send, color: Colors.white, size: 20),
                    onPressed: () => _sendMessage(_controller.text),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}