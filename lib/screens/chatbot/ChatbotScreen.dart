import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:satyam_nursery_and_traders/services/database_service.dart';
import 'package:satyam_nursery_and_traders/services/report_service.dart';
import 'package:speech_to_text/speech_to_text.dart' as stt;
import 'package:satyam_nursery_and_traders/services/ai_assistant_service.dart';
import 'package:satyam_nursery_and_traders/models/retailer_model.dart';
import 'package:flutter_tts/flutter_tts.dart';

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

  // --- TEXT TO SPEECH VARIABLES ---
  final FlutterTts flutterTts = FlutterTts();
  bool _isMuted = false; // State for the Mute Toggle

  final List<Map<String, dynamic>> _messages = [
    {
      'text': "Hello! I am your Smart Assistant. 🤖\n\nYou can ask me to:\n1. Add a transaction (e.g. 'Amit se 500 mila')\n2. Check balances (e.g. 'Sabse zyada udhaar kiska hai?')\n3. Analyze Risk (e.g. 'Ravi ka record kaisa hai?')",
      'isUser': false
    }
  ];
  bool _isTyping = false;

  @override
  void initState() {
    super.initState();
    _initTTS();
  }

  // --- TTS SETUP & SPEAK LOGIC ---
  Future<void> _initTTS() async {
    await flutterTts.setLanguage("hi-IN"); // Supports Hindi & Hinglish perfectly
    await flutterTts.setSpeechRate(0.5);
    await flutterTts.setPitch(1.0);
  }

  Future<void> _speak(String text) async {
    if (_isMuted) return; // Don't speak if muted

    // Clean text: Remove asterisks, hashtags, and unsupported emojis so the bot sounds natural
    String cleanText = text.replaceAll(RegExp(r'[*#-]'), '').replaceAll(RegExp(r'[^\x00-\x7F\u0900-\u097F\s.,₹]'), '');
    await flutterTts.speak(cleanText);
  }

  @override
  void dispose() {
    flutterTts.stop(); // Stop audio if user leaves the screen
    super.dispose();
  }

  // --- MICROPHONE LOGIC ---
  void _listen() async {
    if (!_isListening) {
      bool available = await _speech.initialize(
        onStatus: (status) {
          if (status == 'done' || status == 'notListening') {
            if (mounted) setState(() => _isListening = false);
          }
        },
        onError: (errorNotification) => print('Error: $errorNotification'),
      );

      if (available) {
        setState(() => _isListening = true);

        // Stop the bot from talking if the user interrupts it by hitting the mic
        if (!_isMuted) flutterTts.stop();

        _speech.listen(
          localeId: 'hi_IN',
          onResult: (val) {
            setState(() {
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

      // Speak the generated response!
      _speak(response);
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
          return "Successfully added retailer $name with phone $phone!";
        } else {
          return "I couldn't find a valid phone number. Please try: 'Add customer Name 9876543210'";
        }
      } catch (e) {
        return "Error adding retailer: $e";
      }
    }

    // 2. HARDCODED RULE: Generate PDF
    if (input.contains("pdf") || input.contains("report") || input.contains("statement")) {
      try {
        var snapshot = await db.getRetailers().first;
        if (snapshot.isEmpty) return "No data available to generate a report.";
        await ReportService.generateCustomerListReport(snapshot);
        return "PDF Report generated and opened successfully!";
      } catch (e) {
        return "Failed to generate PDF: $e";
      }
    }

    // 3. HARDCODED RULE: Navigation
    if (input.contains("go to") || input.contains("open") || input.contains("show")) {
      if (input.contains("profile")) return "To view your profile, tap the Menu icon at the top right, then My Profile.";
      if (input.contains("collection")) return "Tap the Collections tab at the bottom of the screen.";
      if (input.contains("retailer") || input.contains("list")) return "Tap the Retailers tab at the bottom of the screen.";
    }

    // ==========================================
    // 4. THE MAGIC: Send to Gemini!
    // ==========================================
    try {
      print("🗣️ [CHAT] User said: $input");

      List<RetailerModel> retailers = await db.getRetailers().first;
      print("📊 [CHAT] Found ${retailers.length} retailers in DB.");

      final aiResult = await AIAssistantService.parseTransactionCommand(input, retailers);

      if (aiResult != null) {
        if (aiResult['error'] == 'quota') {
          return "Ledgorax A.I. is taking a rest! The daily free limit has been reached. Please add this entry manually.";
        }

        // --- 4A. HANDLE GENERAL QUESTIONS ---
        if (aiResult['intent'] == 'query') {
          return aiResult['answer'];
        }

        // --- 4B. HANDLE CREDIT SCORE / RISK ANALYSIS ---
        if (aiResult['intent'] == 'risk_analysis' && aiResult['retailerId'] != null) {
          String name = aiResult['retailerName'];
          print("🔍 [AI] Fetching the last 50 transactions for $name...");

          List<dynamic> recentTransactions = await db.getRecentTransactionsForAI(aiResult['retailerId']);
          return await AIAssistantService.generateCreditScore(name, recentTransactions);
        }

        // --- 4C. HANDLE TRANSACTIONS ---
        if (aiResult['intent'] == 'transaction' && aiResult['retailerId'] != null) {
          print("✅ [CHAT] AI parsed Transaction! Saving to DB...");

          DateTime? parsedDate;
          if (aiResult['date'] != null) parsedDate = DateTime.tryParse(aiResult['date']);

          double finalAmount = (aiResult['amount'] as num).toDouble();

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

          RetailerModel targetRetailer = retailers.firstWhere((r) => r.id == aiResult['retailerId']);
          double impact = aiResult['isCredit'] ? -finalAmount : finalAmount;
          double newBalance = targetRetailer.balance + impact;

          String actionText = aiResult['isCredit'] ? "Received payment of" : "Added items worth";
          return "Success! $actionText ₹${finalAmount.toStringAsFixed(0)} to ${aiResult['retailerName']}. New Balance is ₹${newBalance.toStringAsFixed(0)}";
        }
      }
    } catch (e) {
      print("🚨 [CHAT CRASH]: $e");
    }

    // 5. Ultimate Fallback
    return "I didn't quite catch that. Try saying: 'Khushi traders se 500 rs mila', or ask me about a credit score.";
  }

  @override
  Widget build(BuildContext context) {
    bool isDark = Theme.of(context).brightness == Brightness.dark;

    return Scaffold(
      appBar: AppBar(
        title: const Row(
          mainAxisSize: MainAxisSize.min, // <-- FIX 1: Tells the Row to only take the space it actually needs
          children: [
            Icon(Icons.smart_toy, size: 20),
            SizedBox(width: 8),
            Flexible( // <-- FIX 2: Prevents the text from crashing on very narrow phones
              child: Text(
                "Smart Assistant",
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
        backgroundColor: isDark ? Colors.grey[900] : Colors.blue[900],
        foregroundColor: Colors.white,
        actions: [
          // --- MUTE TOGGLE ICON IN APPBAR ---
          IconButton(
            icon: Icon(_isMuted ? Icons.volume_off : Icons.volume_up, color: Colors.white),
            tooltip: _isMuted ? "Unmute AI" : "Mute AI",
            onPressed: () {
              setState(() {
                _isMuted = !_isMuted;
                if (_isMuted) flutterTts.stop(); // Instantly cut off audio if muted
              });
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Text(_isMuted ? "🔇 AI Voice Muted" : "🔊 AI Voice Unmuted"),
                  duration: const Duration(seconds: 1),
                ),
              );
            },
          ),
        ],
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
                      onSubmitted: _sendMessage,
                    ),
                  ),
                  const SizedBox(width: 8),

                  // Mic Button
                  GestureDetector(
                    onTap: _listen,
                    child: CircleAvatar(
                      radius: 22,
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