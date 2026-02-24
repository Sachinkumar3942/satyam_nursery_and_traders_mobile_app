import 'dart:convert';
import 'package:google_generative_ai/google_generative_ai.dart';
import 'package:satyam_nursery_and_traders/models/retailer_model.dart';

class AIAssistantService {
  static const String _apiKey = 'AIzaSyBcxj8eAoeWxFQYOwU9jN7hH3mBEn5JNKI';

  // Flash is the absolute fastest model for instant JSON extraction
  static final _model = GenerativeModel(
    model: 'gemini-2.5-flash',
    apiKey: _apiKey,
  );

  static Future<Map<String, dynamic>?> parseTransactionCommand(String spokenText, List<RetailerModel> retailers) async {
    try {
      // 1. Create a list of your actual customers so the AI knows who to look for
      String customerList = retailers.map((r) => "{id: '${r.id}', name: '${r.name}'}").join(", ");

      final prompt = '''
      You are an ultra-fast billing assistant for an Indian hardware shop. 
      The user will speak a transaction in English, Hinglish, or pure Hindi.
      
      RULES:
      1. Transaction Type (isCredit):
         - "ko diya", "ko diye", "bheja", "add karo", "दिया" (You GAVE goods TO them) -> isCredit: false
         - "se mila", "aaya", "jama", "received", "मिला", "जमा" (You GOT money FROM them) -> isCredit: true
      2. Calculate the Amount:
         - If the user gives a quantity and a rate (e.g., "100 bag 330 rupye" or "100 at 330"), you MUST multiply them to calculate the final amount (100 * 330 = 33000).
         - If it's a direct payment (e.g., "500 mila"), the amount is just the number spoken (500).
         - The amount MUST be a calculated number, never 0 unless specifically said.
      3. Match the spoken customer name to the closest match in this Database List: [$customerList].
      4. Extract the items/reason into the "details" field (e.g., "100 bag ultratech cement").
      
      Return ONLY a JSON object:
      {
        "retailerId": "exact_id_from_list",
        "retailerName": "Exact Name From List",
        "amount": calculated_number,
        "isCredit": boolean,
        "details": "string",
        "date": "YYYY-MM-DD or null"
      }
      
      Spoken Text: "$spokenText"
      ''';

      final response = await _model.generateContent([Content.text(prompt)]);

      if (response.text != null) {
        // --- THE FIX: Clean up hidden markdown backticks before decoding ---
        String cleanJson = response.text!.replaceAll('```json', '').replaceAll('```', '').trim();
        return jsonDecode(cleanJson);
      }
      return null;
    } catch (e) {
      // This will print the EXACT reason it failed in your VS Code / Android Studio console
      print("========= AI ERROR =========");
      print(e.toString());
      print("============================");
      return null;
    }
  }
}