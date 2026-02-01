import 'dart:io';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart'; // Ensure this is in pubspec
import 'package:satyam_nursery_and_traders/models/notification_model.dart';
import 'package:satyam_nursery_and_traders/services/database_service.dart';
import 'package:intl/intl.dart';

class NotificationScreen extends StatelessWidget {
  const NotificationScreen({super.key});

  void _sendAutoMessage(BuildContext context, NotificationModel notif) async {
    // 1. Mark as Read
    Provider.of<DatabaseService>(context, listen: false).markNotificationRead(notif.id);

    // 2. Prepare WhatsApp Message
    String phone = notif.retailerPhone;
    String cleanPhone = phone.replaceAll(RegExp(r'\D'), '');
    if (!cleanPhone.startsWith('91')) cleanPhone = '91$cleanPhone';

    String dateStr = DateFormat('dd MMM yyyy').format(notif.date);

    String message = "Namaste! Yeh Satyam Nursery ki taraf se ek reminder hai. "
        "$dateStr se aapse koi transactions nahi hui hai. "
        "Aapki bakaya rashi ₹${notif.balance.toStringAsFixed(0)} hai. "
        "Kripya jald se jald iska bhugtan karein.";

    Uri url;
    if (Platform.isAndroid) {
      url = Uri.parse("whatsapp://send?phone=$cleanPhone&text=${Uri.encodeComponent(message)}");
    } else {
      url = Uri.parse("https://wa.me/$cleanPhone?text=${Uri.encodeComponent(message)}");
    }

    if (await canLaunchUrl(url)) {
      await launchUrl(url);
    } else {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text("Could not launch WhatsApp")));
    }
  }

  @override
  Widget build(BuildContext context) {
    final db = Provider.of<DatabaseService>(context);

    return Scaffold(
      appBar: AppBar(
        title: const Text("Notifications"),
        backgroundColor: Colors.blue[900],
      ),
      body: StreamBuilder<List<NotificationModel>>(
        stream: db.getNotifications(),
        builder: (context, snapshot) {
          if (!snapshot.hasData) return const Center(child: CircularProgressIndicator());

          if (snapshot.data!.isEmpty) {
            return const Center(child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(Icons.notifications_off, size: 64, color: Colors.grey),
                SizedBox(height: 10),
                Text("No new alerts", style: TextStyle(color: Colors.grey)),
              ],
            ));
          }

          return ListView.builder(
            itemCount: snapshot.data!.length,
            itemBuilder: (context, index) {
              final notif = snapshot.data![index];
              return Card(
                color: notif.isRead ? Colors.white : Colors.blue[50], // Highlight unread
                margin: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                child: ListTile(
                  leading: CircleAvatar(
                    backgroundColor: Colors.red[100],
                    child: const Icon(Icons.warning, color: Colors.red),
                  ),
                  title: Text(notif.title, style: TextStyle(fontWeight: notif.isRead ? FontWeight.normal : FontWeight.bold)),
                  subtitle: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(notif.body),
                      const SizedBox(height: 4),
                      Text(DateFormat('dd MMM • hh:mm a').format(notif.date), style: const TextStyle(fontSize: 10, color: Colors.grey)),
                    ],
                  ),
                  trailing: IconButton(
                    icon: const Icon(Icons.send, color: Colors.green),
                    onPressed: () => _sendAutoMessage(context, notif),
                  ),
                  onTap: () => _sendAutoMessage(context, notif), // Clicking tile also triggers action
                ),
              );
            },
          );
        },
      ),
    );
  }
}