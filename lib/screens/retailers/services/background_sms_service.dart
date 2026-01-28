import 'package:android_alarm_manager_plus/android_alarm_manager_plus.dart';
import 'package:telephony/telephony.dart';
import 'package:flutter/material.dart';

// 1. Define the Background Task ID
const int smsAlarmId = 0;

// 2. The Background Function
// IMPORTANT: This must be a static function or top-level function.
// It runs in a separate process, so it cannot access 'context' or UI.
@pragma('vm:entry-point')
void sendScheduledSms() async {
  print("⏰ Alarm Fired! Sending SMS...");

  final Telephony telephony = Telephony.instance;

  // HARDCODED NUMBERS FOR DEMO
  // In a real app, you might pass these via SharedPreferences or database
  String myNumber = "7870388525";
  String retailerNumber = "7061870817";

  try {
    await telephony.sendSms(
      to: myNumber,
      message: "Reminder: Payment due from Retailer today.",
    );

    // Send to Retailer
    await telephony.sendSms(
      to: retailerNumber,
      message: "Hello, this is a gentle reminder regarding your due balance.",
    );

    print("✅ SMS sent to both numbers.");
  } catch (e) {
    print("❌ Failed to send background SMS: $e");
  }
}