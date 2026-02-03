import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:satyam_nursery_and_traders/services/database_service.dart';
import 'package:satyam_nursery_and_traders/services/report_service.dart';

class ChatbotScreen extends StatefulWidget {
  const ChatbotScreen({super.key});

  @override
  State<ChatbotScreen> createState() => _ChatbotScreenState();
}

class _ChatbotScreenState extends State<ChatbotScreen> {
  final TextEditingController _controller = TextEditingController();
  final List<Map<String, dynamic>> _messages = [
    {
      'text': "Hello! I am your Smart Assistant. 🤖\n\nYou can ask me to:\n1. Add a retailer (e.g. 'Add Amit 9876543210')\n2. Prepare reports (e.g. 'Give me sales report')\n3. Navigate (e.g. 'Go to collections')\n\nHow can I help?",
      'isUser': false
    }
  ];
  bool _isTyping = false;

  void _sendMessage(String text) async {
    if (text.trim().isEmpty) return;

    setState(() {
      _messages.add({'text': text, 'isUser': true});
      _isTyping = true;
    });
    _controller.clear();

    await Future.delayed(const Duration(milliseconds: 600));

    String response = await _processCommand(text.toLowerCase());

    if (mounted) {
      setState(() {
        _messages.add({'text': response, 'isUser': false});
        _isTyping = false;
      });
    }
  }

  Future<String> _processCommand(String input) async {
    final db = Provider.of<DatabaseService>(context, listen: false);

    if (input.contains("add") && (input.contains("retailer") || input.contains("customer"))) {
      try {
        RegExp phoneReg = RegExp(r'[6-9]\d{9}');
        Match? phoneMatch = phoneReg.firstMatch(input);

        if (phoneMatch != null) {
          String phone = phoneMatch.group(0)!;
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

    if (input.contains("pdf") || input.contains("report") || input.contains("statement")) {
      try {
        var snapshot = await db.getRetailers().first;
        if (snapshot.isEmpty) return "No data available to generate a report.";
        await ReportService.generateCustomerListReport(snapshot);
        return "📄 PDF Report generated and opened successfully!";
      } catch (e) {
        return "❌ Failed to generate PDF: $e";
      }
    }

    if (input.contains("go to") || input.contains("open") || input.contains("show")) {
      if (input.contains("profile")) return "To view your profile, tap the Menu icon (top right) > My Profile.";
      if (input.contains("collection")) return "Tap the 'Collections' tab at the bottom of the screen.";
      if (input.contains("retailer") || input.contains("list")) return "Tap the 'Retailers' tab at the bottom of the screen.";
    }

    if (input.contains("received") || input.contains("got") || input.contains("paid")) {
      return "To add a transaction, please go to the Retailers list, search for the person, and tap 'You Got' or 'You Gave'. I can't do that directly yet to avoid mistakes!";
    }

    return "I didn't understand that. Try saying:\n• 'Add customer Ravi 9000012345'\n• 'Generate PDF report'\n• 'Where is my profile?'";
  }

  @override
  Widget build(BuildContext context) {
    bool isDark = Theme.of(context).brightness == Brightness.dark;

    return Scaffold(
      appBar: AppBar(
        title: const Row(
          children: [
            Icon(Icons.smart_toy, size: 20),
            SizedBox(width: 8),
            Text("Smart Assistant"),
          ],
        ),
        backgroundColor: isDark ? Colors.grey[900] : Colors.blue[900],
        foregroundColor: Colors.white,
      ),
      body: Column(
        children: [
          // --- MESSAGES LIST ---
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

          // --- TYPING INDICATOR ---
          if (_isTyping)
            const Padding(
              padding: EdgeInsets.only(left: 16, bottom: 10),
              child: Align(
                alignment: Alignment.centerLeft,
                child: Text("Smart Assistant is typing...", style: TextStyle(fontSize: 10, color: Colors.grey)),
              ),
            ),

          // --- INPUT AREA ---
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
            color: isDark ? Colors.black26 : Colors.white,
            child: SafeArea( // Ensures it respects iPhone home bar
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
          ),
        ],
      ),
    );
  }
}