import 'dart:convert';
import 'dart:typed_data';
import 'package:google_generative_ai/google_generative_ai.dart';
import 'package:satyam_nursery_and_traders/models/retailer_model.dart';
import 'package:satyam_nursery_and_traders/models/transaction_model.dart';

class AIAssistantService {
  static const String _apiKey = 'AIzaSyBcxj8eAoeWxFQYOwU9jN7hH3mBEn5JNKI';

  static final aiModel = GenerativeModel(
    model: 'gemma-3-27b-it',
    apiKey: _apiKey,
  );

  static Future<Map<String, dynamic>?> parseTransactionCommand(String spokenText, List<RetailerModel> retailers) async {
    print("🤖 [AI] Waking up...");
    try {
      String customerList = retailers.map((r) => "{id: '${r.id}', name: '${r.name}', balance: ${r.balance}}").join(", ");

      final prompt = '''
      You are an ultra-fast billing assistant for an Indian hardware shop. 
      Determine if the text is a TRANSACTION, a general QUERY, or a RISK_ANALYSIS.
      
      Database: [$customerList]
      
      RULES:
      1. RISK_ANALYSIS: If the user asks about "record", "credit score", "risk", "trust", "kaisa hai", or "udhaar dena chahiye ya nahi" for a specific customer.
         Return ONLY: { "intent": "risk_analysis", "retailerId": "exact_id", "retailerName": "exact_name" }
         
      2. QUERY: General questions like "kiska baki hai", "top defaulters", "sabse jyada udhaar", "total balance".
         - If the user asks for "top", "list", or "sabse jyada", you MUST internally sort the Database list by balance (highest first).
         - If they ask for top 5 or 10, provide exactly that many in a beautifully formatted numbered list (e.g., "1. Amit - ₹5000\\n2. Rahul - ₹4000").
         - Write the response in polite, professional Hinglish.
         Return ONLY: { "intent": "query", "answer": "Detailed Hinglish response with exact numbers and list formatting" }

      3. TRANSACTION: "mila", "diya", "ko", "se" (Adding data). 
         - isCredit: "ko diya/bheja" = false (You GAVE goods). "se mila/aaya" = true (You GOT money).
         - Amount: Multiply quantity by rate if both are present (e.g. 100 bag at 330 = 33000).
         Return ONLY: { "intent": "transaction", "retailerId": "id", "retailerName": "name", "amount": calculated_number, "isCredit": boolean, "details": "string", "date": "YYYY-MM-DD or null" }
      
      Spoken Text: "$spokenText"
      ''';

      print("🤖 [AI] Sending to Google...");
      final response = await aiModel.generateContent([Content.text(prompt)]);

      print("🤖 [AI] Google Replied: ${response.text}");

      if (response.text != null) {
        String cleanJson = response.text!.replaceAll('```json', '').replaceAll('```', '').trim();
        return jsonDecode(cleanJson);
      }
      return null;
    } catch (e) {
      print("🚨 [AI CRASH]: $e");
      String errorString = e.toString().toLowerCase();
      // Graceful fallback if you ever hit Gemma's massive 14k limit
      if (errorString.contains('quota') || errorString.contains('429') || errorString.contains('rate limit')) {
        return {"error": "quota"};
      }

      return null;
    }
  }

  // --- NEW FUNCTION: Multimodal Image Scanner (Bill Numbers & Amounts ONLY) ---
  static Future<Map<String, dynamic>?> parseCollectionImage(Uint8List imageBytes) async {
    print("📸 [AI] Processing Collection Image (Numbers Only)...");
    try {
      final prompt = '''
      You are an expert data extractor. 
      Analyze this image of a handwritten daily collection list.

      CRITICAL INSTRUCTIONS:
      1. IGNORE ALL HINDI TEXT. Do not try to read or translate the shop names.
      2. DYNAMIC ROWS: Scan the document line by line.
      3. BILL NUMBERS: Each line starts with a serial number in brackets, followed by a 4-digit bill number (e.g., "(1) 2713) ..."). Extract ONLY that 4-digit bill number.
      4. AMOUNTS: Extract the numerical amount written at the far right end of each row (e.g., "25,000/-" becomes 25000).
      
      Return ONLY a valid JSON object in this EXACT format:
      {
        "collections": [
          {
            "billNumber": "Extract the 4-digit number (e.g., '2713')",
            "amount": calculated_number_only
          }
        ],
        "totalAmount": total_calculated_number_at_bottom,
        "approverName": "Extract the signature at the very bottom (e.g., 'Sachin'). If none, write 'Unknown'."
      }
      ''';

      final content = [
        Content.multi([
          TextPart(prompt),
          DataPart('image/jpeg', imageBytes),
        ])
      ];

      print("📸 [AI] Sending to Gemma...");
      final response = await aiModel.generateContent(content);

      print("📸 [AI] Vision Replied: ${response.text}");

      if (response.text != null) {
        String cleanJson = response.text!.replaceAll('```json', '').replaceAll('```', '').trim();
        return jsonDecode(cleanJson);
      }
      return null;
    } catch (e) {
      print("🚨 [AI VISION CRASH]: $e");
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