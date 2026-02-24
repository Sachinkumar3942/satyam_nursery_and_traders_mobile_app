import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:satyam_nursery_and_traders/services/database_service.dart';
import 'package:satyam_nursery_and_traders/services/report_service.dart';
import 'package:speech_to_text/speech_to_text.dart' as stt;
import 'package:satyam_nursery_and_traders/services/ai_assistant_service.dart';
import 'package:satyam_nursery_and_traders/models/retailer_model.dart';

class ChatbotScreen extends StatefulWidget {
  const ChatbotScreen({super.key});

  @override
  State<ChatbotScreen> createState() => _ChatbotScreenState();
}

class _ChatbotScreenState extends State<ChatbotScreen> {
  final TextEditingController _controller = TextEditingController();

  // --- SPEECH TO TEXT VARIABLES ---
  final stt.SpeechToText _speech = stt.SpeechToText();
  bool _isListening = false;

  final List<Map<String, dynamic>> _messages = [
    {
      'text': "Hello! I am your Smart Assistant. 🤖\n\nYou can ask me to:\n1. Add a retailer (e.g. 'Add Amit 9876543210')\n2. Prepare reports (e.g. 'Give me sales report')\n3. Navigate (e.g. 'Go to collections')\n\nHow can I help?",
      'isUser': false
    }
  ];
  bool _isTyping = false;

  // --- MICROPHONE LOGIC ---
  void _listen() async {
    if (!_isListening) {
      bool available = await _speech.initialize(
        onStatus: (status) {
          // Automatically reset the mic icon when they stop talking
          if (status == 'done' || status == 'notListening') {
            if (mounted) setState(() => _isListening = false);
          }
        },
        onError: (errorNotification) => print('Error: $errorNotification'),
      );

      if (available) {
        setState(() => _isListening = true);
        _speech.listen(
          localeId: 'hi_IN', // Supports Hindi & Hinglish perfectly
          onResult: (val) {
            setState(() {
              // Live update the text field as they speak
              _controller.text = val.recognizedWords;
            });
          },
        );
      }
    } else {
      setState(() => _isListening = false);
      _speech.stop();
    }
  }

  void _sendMessage(String text) async {
    if (text.trim().isEmpty) return;

    // Stop listening if they hit send while the mic is still active
    if (_isListening) {
      _speech.stop();
      setState(() => _isListening = false);
    }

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

    // 1. HARDCODED RULE: Add Retailer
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

    // 2. HARDCODED RULE: Generate PDF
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

    // 3. HARDCODED RULE: Navigation
    if (input.contains("go to") || input.contains("open") || input.contains("show")) {
      if (input.contains("profile")) return "To view your profile, tap the Menu icon (top right) > My Profile.";
      if (input.contains("collection")) return "Tap the 'Collections' tab at the bottom of the screen.";
      if (input.contains("retailer") || input.contains("list")) return "Tap the 'Retailers' tab at the bottom of the screen.";
    }

    // ==========================================
    // 4. THE MAGIC: Send everything else to Gemini to check for Transactions!
    // ==========================================
    try {
      // Fetch retailers so Gemini knows who is in your database
      List<RetailerModel> retailers = await db.getRetailers().first;

      // 🚨 DEBUG PRINT 1: Check if the database is actually sending the list
      print("====== DEBUG 1: Retailers Found = ${retailers.length} ======");
      for(var r in retailers) { print("Retailer: ${r.name} (ID: ${r.id})"); }

      // Pass the spoken text to our Gemini Service
      final aiResult = await AIAssistantService.parseTransactionCommand(input, retailers);

      // 🚨 DEBUG PRINT 2: Check exactly what Gemini responded with!
      print("====== DEBUG 2: Gemini Response = $aiResult ======");

      // If Gemini successfully parsed a transaction:
      if (aiResult != null && aiResult['retailerId'] != null && aiResult['retailerId'] != 'null') {

        DateTime? parsedDate;
        if (aiResult['date'] != null) parsedDate = DateTime.tryParse(aiResult['date']);
        double finalAmount = (aiResult['amount'] as num).toDouble();
        // Save to Database!
        await db.addTransaction(
          retailerId: aiResult['retailerId'],
          retailerName: aiResult['retailerName'],
          amount: finalAmount,
          isCredit: aiResult['isCredit'],
          details: aiResult['details'],
          billNumber: "AI-${DateTime.now().millisecondsSinceEpoch.toString().substring(8)}",
          customDate: parsedDate,
          isCertified: true,
        );

        // Calculate New Balance to show in chat
        RetailerModel targetRetailer = retailers.firstWhere((r) => r.id == aiResult['retailerId']);
        double impact = aiResult['isCredit'] ? -finalAmount : finalAmount;
        double newBalance = targetRetailer.balance + impact;

        String actionText = aiResult['isCredit'] ? "Received payment of" : "Added items worth";
        return "✅ Success! $actionText ₹${aiResult['amount']} to ${aiResult['retailerName']}.\n\nNew Balance: ₹${newBalance.toStringAsFixed(0)}";
      } else {
        print("====== DEBUG 3: Skipped saving. aiResult was null or missing retailerId ======");
      }
    } catch (e) {
      print("====== DEBUG 4: Crash in ChatbotScreen ======");
      print(e.toString());
    }

    // 5. Ultimate Fallback (If AI couldn't parse it)
    return "I didn't quite catch that. You can say things like:\n• 'Khushi traders se 500 rs mila'\n• 'Saraswati traders ka 100 bag add karo 330 rate se'";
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
            child: SafeArea(
              child: Row(
                children: [
                  // Text Field
                  Expanded(
                    child: TextField(
                      controller: _controller,
                      decoration: InputDecoration(
                        hintText: "Type or speak a command...",
                        filled: true,
                        fillColor: isDark ? Colors.grey[800] : Colors.grey[100],
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(25), borderSide: BorderSide.none),
                        contentPadding: const EdgeInsets.symmetric(horizontal: 20),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),

                  // Mic Button
                  GestureDetector(
                    onTap: _listen,
                    child: CircleAvatar(
                      radius: 22,
                      // Turn red when listening to give visual feedback
                      backgroundColor: _isListening ? Colors.red : (isDark ? Colors.grey[800] : Colors.grey[300]),
                      child: Icon(
                          _isListening ? Icons.mic : Icons.mic_none,
                          color: _isListening ? Colors.white : (isDark ? Colors.white : Colors.black87),
                          size: 20
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),

                  // Send Button
                  GestureDetector(
                    onTap: () => _sendMessage(_controller.text),
                    child: CircleAvatar(
                      radius: 22,
                      backgroundColor: Colors.blue[900],
                      child: const Icon(Icons.send, color: Colors.white, size: 20),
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