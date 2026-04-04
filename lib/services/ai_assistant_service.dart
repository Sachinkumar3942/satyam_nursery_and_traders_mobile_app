import 'dart:convert';
import 'dart:typed_data';
import 'package:google_generative_ai/google_generative_ai.dart';
import 'package:satyam_nursery_and_traders/models/retailer_model.dart';
import 'package:satyam_nursery_and_traders/models/transaction_model.dart';

class AIAssistantService {
  static const String _apiKey = 'AIzaSyBcxj8eAoeWxFQYOwU9jN7hH3mBEn5JNKI';

  static final aiModel = GenerativeModel(
    model: 'gemma-4-31b-it',
    apiKey: _apiKey,
    generationConfig: GenerationConfig(
      temperature: 0.1, // Keep it precise
      maxOutputTokens: 2048, // Give it enough room to handle thinking + JSON
    ),
  );

  static Future<Map<String, dynamic>?> parseTransactionCommand(String spokenText, List<RetailerModel> retailers) async {
    print("🤖 [AI] Waking up...");
    try {
      // Use square brackets to prevent the AI from echoing curly braces
      String customerList = retailers.map((r) => "[ID: '${r.id}', Name: '${r.name}', Balance: ${r.balance}]").join(", ");

      final prompt = '''
      You are an ultra-fast billing assistant for an Indian hardware shop. 
      Determine if the text is a TRANSACTION, a general QUERY, or a RISK_ANALYSIS.
      
      Database: $customerList
      
      CRITICAL INSTRUCTION: DO NOT think out loud. DO NOT explain your steps. DO NOT use markdown lists. Output strictly and ONLY a valid JSON object.
      
      RULES:
      1. RISK_ANALYSIS: If the user asks about "record", "credit score", "risk", "trust", "kaisa hai", or "udhaar dena chahiye ya nahi" for a specific customer.
         Return ONLY: { "intent": "risk_analysis", "retailerId": "exact_id", "retailerName": "exact_name" }
         
      2. QUERY: General questions like "kiska baki hai", "top defaulters", "sabse jyada udhaar", "total balance".
         - If the user asks for "top", "list", or "sabse jyada", you MUST internally sort the Database list by balance (highest first).
         - If they ask for top 5 or 10, provide exactly that many in a beautifully formatted numbered list.
         - Write the response in polite, professional Hinglish.
         Return ONLY: { "intent": "query", "answer": "Detailed Hinglish response with exact numbers and list formatting" }

      3. TRANSACTION: "mila", "diya", "ko", "se" (Adding data). 
         - isCredit: "ko diya/bheja" = false (You GAVE goods). "se mila/aaya" = true (You GOT money).
         - Amount: Multiply quantity by rate if both are present (e.g. 100 bag at 330 = 33000).
         Return ONLY: { "intent": "transaction", "retailerId": "id", "retailerName": "name", "amount": calculated_number, "isCredit": boolean, "details": "string", "date": "YYYY-MM-DD or null" }
      
      Spoken Text: "$spokenText"
      ''';

      print("🤖 [AI] Sending to Gemma...");
      final response = await aiModel.generateContent([Content.text(prompt)]);

      print("🤖 [AI] Gemma Replied: ${response.text}");

      if (response.text != null) {
        String text = response.text!;

        // --- THE INDESTRUCTIBLE JSON HUNTER (Voice Edition) ---
        int startIndex = text.indexOf('{');
        int endIndex = text.lastIndexOf('}');

        if (startIndex != -1 && endIndex != -1 && endIndex > startIndex) {
          String jsonString = text.substring(startIndex, endIndex + 1);
          try {
            return jsonDecode(jsonString);
          } catch (e) {
            print("🚨 [AI PARSE ERROR]: Extracted string is not valid JSON: $e\nExtracted: $jsonString");
            return null;
          }
        } else {
          print("🚨 [AI PARSE ERROR]: No valid JSON brackets found in the response.");
          return null;
        }
      }
      return null;
    } catch (e) {
      print("🚨 [AI CRASH]: $e");
      String errorString = e.toString().toLowerCase();
      if (errorString.contains('quota') || errorString.contains('429') || errorString.contains('rate limit')) {
        return {"error": "quota"};
      }
      return null;
    }
  }

  // --- DEBUG EDITION: Multimodal Image Scanner ---
  static Future<Map<String, dynamic>?> parseCollectionImage(Uint8List imageBytes) async {
    print("📸 [AI] Processing Collection Image (Detailed Slip Parsing)...");
    try {
      final String prompt = '''
      You are an advanced OCR and data extraction system for an Indian hardware business.
      Extract the collection date, approver names, grand total, and a detailed list of individual collections from the handwritten Hindi slip.

      CRITICAL INSTRUCTION: DO NOT think out loud. Output strictly and ONLY a valid JSON object.

      RULES:
      1. ONLY extract legible information seen with 100% certainty. 
      2. For each entry, extract `shopName`, `billNo`, and `amount`.
      3. Translate Hindi shop names into English (e.g., 'संग्राम ट्रेडर्स' -> 'Sangram Traders'). Ignore the city/location.
      4. Amounts end with '/-'. Remove commas and symbols.
      5. Extract the slip date as 'YYYY-MM-DD'.
      6. Identify signatures at the bottom as an array of `approverNames`.
      7. Extract the physically written total as `totalAmount`.

      EXACT JSON FORMAT REQUIRED:
      {
        "slipDate": "2026-02-23",
        "approverNames": ["Sachin"],
        "totalAmount": 90000,
        "entries": [
           { "shopName": "Sangram Traders", "billNo": "2713", "amount": 25000 },
           { "shopName": "Jai Mata Di Traders", "billNo": "2714", "amount": 25000 }
        ]
      }
      ''';

      final content = [ Content.multi([ TextPart(prompt), DataPart('image/jpeg', imageBytes) ]) ];

      print("📸 [AI] Sending image to Gemma API...");
      final response = await aiModel.generateContent(content);

      print("📸 [AI] RAW GEMMA RESPONSE:\n${response.text}");

      if (response.text != null) {
        String text = response.text!;
        String cleanText = text.replaceAll('```json', '').replaceAll('```', '');

        List<int> startIndices = [];
        for (int i = 0; i < cleanText.length; i++) {
          if (cleanText[i] == '{') startIndices.add(i);
        }

        print("📸 [AI] Found ${startIndices.length} possible JSON start points.");

        for (int i = startIndices.length - 1; i >= 0; i--) {
          int start = startIndices[i];
          int end = cleanText.lastIndexOf('}');

          if (end > start) {
            String potentialJson = cleanText.substring(start, end + 1);
            print("📸 [AI] Testing JSON Block (Length: ${potentialJson.length}):\n$potentialJson");

            try {
              Map<String, dynamic> decoded = jsonDecode(potentialJson);
              print("✅ [AI] Successfully Decoded JSON!");

              // Debugging the exact contents of the decoded map
              print("✅ [AI] Keys found: ${decoded.keys.toList()}");
              if (decoded.containsKey('entries')) {
                List entries = decoded['entries'];
                print("✅ [AI] Number of entries parsed: ${entries.length}");
                if (entries.isNotEmpty) {
                  print("✅ [AI] First entry sample: ${entries.first}");
                }
              } else {
                print("⚠️ [AI] WARNING: 'entries' key is completely missing from JSON!");
              }

              return decoded;
            } catch (e) {
              print("🚨 [AI JSON ERROR]: Failed to parse this block. Error: $e");
              continue;
            }
          }
        }
        print("🚨 [AI VISION PARSE ERROR]: Loop finished. No valid JSON found.");
      } else {
        print("🚨 [AI VISION ERROR]: Response text was null.");
      }
      return null;
    } catch (e, stacktrace) {
      print("🚨 [AI VISION FATAL CRASH]: $e");
      print("🚨 [STACKTRACE]: $stacktrace");
      return null;
    }
  }

  static Future<String> generateCreditScore(String retailerName, List<dynamic> transactions) async {
    try {
      String txHistory = transactions.map((t) => "Amount: ₹${t.amount}, isCredit (Payment Received): ${t.isCredit}").join("\n");

      if (transactions.isEmpty) {
        return "⚠️ \$retailerName ka koi purana record nahi hai. Udhaar soch-samajh kar dein.";
      }

      final prompt = '''
      You are an expert financial risk analyst for an Indian hardware shop.
      Analyze this customer's transaction history and calculate a Trust Score.
      
      Customer: $retailerName
      History (isCredit: true means they PAID money. isCredit: false means they TOOK goods on debt):
      $txHistory
      
      RULES:
      1. MATHEMATICAL FORMULA FOR SCORE: 
         - Start with a base score of 50.
         - For every transaction where "isCredit: true" (Payment), ADD 15 points.
         - For every transaction where "isCredit: false" (Debt), SUBTRACT 10 points.
         - Cap the maximum score at 100, and the minimum score at 0.
         - You MUST calculate this exact math. Do not guess or output 42.
         
      2. "summary" MUST be 3 to 4 sentences long, DETAILED, and written strictly in HINGLISH.
         - You MUST explain exactly WHY they got this score based on the math above.
         - EXAMPLE: "Inhone lagatar udhaar liya hai par payment time par nahi kiya. Pichle transactions mein sirf saman gaya hai, isliye inka score kam hai."
         
      3. "recommendation": Choose exactly one: "Safe" (if score > 70), "Caution" (if score 40-70), or "High Risk" (if score < 40).
      
      Return ONLY a JSON object:
      {
        "score": calculated_number,
        "summary": "Detailed Hinglish explanation here",
        "recommendation": "string"
      }
      ''';

      final response = await aiModel.generateContent([Content.text(prompt)]);
      if (response.text != null) {
        String cleanJson = response.text!.replaceAll('```json', '').replaceAll('```', '').trim();
        var result = jsonDecode(cleanJson);

        // Format the AI's JSON into a beautiful Chatbot message
        String emoji = result['score'] > 70 ? "🟢" : (result['score'] > 40 ? "🟡" : "🔴");
        return "$emoji **Credit Score: ${result['score']}/100**\n\n**Analysis:** ${result['summary']}\n\n**Action:** ${result['recommendation']}";
      }
      return "Unable to analyze record at this time.";
    } catch (e) {
      print("Risk Analysis Error: $e");
      return "Error analyzing credit score.";
    }
  }
}