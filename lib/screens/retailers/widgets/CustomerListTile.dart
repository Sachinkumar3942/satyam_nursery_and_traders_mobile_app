import 'package:flutter/material.dart';
import 'package:satyam_nursery_and_traders/screens/retailers/widgets/CustomerDetailScreen.dart';

class CustomerListTile extends StatelessWidget {
  final String name;
  final String imagePath; // Pass your asset path here (e.g., 'assets/profile.jpg')
  final String amount;
  final String time;

  const CustomerListTile({
    super.key,
    required this.name,
    required this.imagePath,
    required this.amount,
    this.time = "Just now", // Default text if no time is passed
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      color: Colors.white,
      padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 16),
      child: Row(
        children: [
          CircleAvatar(
            radius: 22,
            backgroundColor: Colors.grey[300],
            backgroundImage: AssetImage(imagePath),
            onBackgroundImageError: (_, __) {
              // Fallback logic if image is missing (optional)
            },
            child: (name.isNotEmpty && imagePath.isEmpty)? Text(name[0], style: TextStyle( fontWeight: FontWeight.bold, color: Colors.black12, backgroundColor: Colors.indigoAccent),):null,
          ),

          const SizedBox(width: 12),

          // 2. Name and Time Section
          Expanded(
            child: InkWell(
              onTap: () {
                // Navigate to the details page
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (context) => CustomerDetailScreen(
                      name: name,
                      amount: amount,
                      imagePath: imagePath,
                    ),
                  ),
                );
              },
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    name,
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w500,
                      color: Colors.black87,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 4),
                  Text(
                    time,
                    style: TextStyle(
                      fontSize: 12,
                      color: Colors.grey[600],
                    ),
                  ),
                ],
              ),
            ),
          ),

          // 3. Amount and Remind Button Section
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                "₹ ${amount.startsWith('-') ? amount.substring(1) : amount}",
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                  color: (amount.isNotEmpty && amount[0] == '-') ? Colors.green : Colors.red,
                ),
              ),
              const SizedBox(height: 4),
              // The "REMIND >" button
              InkWell(
                onTap: () {
                  // Handle remind tap
                },
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: const [
                    Text(
                      "REMIND",
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.bold,
                        color: Colors.indigo,
                      ),
                    ),
                    Icon(Icons.chevron_right, size: 14, color: Colors.indigo),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}