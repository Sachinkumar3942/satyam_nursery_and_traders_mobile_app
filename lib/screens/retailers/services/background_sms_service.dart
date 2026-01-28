import 'package:android_alarm_manager_plus/android_alarm_manager_plus.dart';
import 'package:telephony/telephony.dart';
import 'package:flutter/material.dart';

const int smsAlarmId = 0;

@pragma('vm:entry-point')
void sendScheduledSms() async {
  print("⏰ Alarm Fired! Sending SMS...");

  final Telephony telephony = Telephony.instance;

  String myNumber = "7870388525";
  String retailerNumber = "7061870817";

  try {
    await telephony.sendSms(
      to: myNumber,
      message: "Reminder: Payment due from Retailer today.",
    );

    await telephony.sendSms(
      to: retailerNumber,
      message: "Hello, this is a gentle reminder regarding your due balance.",
    );

    print("✅ SMS sent to both numbers.");
  } catch (e) {
    print("❌ Failed to send background SMS: $e");
  }
}