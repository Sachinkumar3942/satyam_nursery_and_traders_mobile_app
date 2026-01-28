import 'package:flutter/material.dart';

class Racks extends StatelessWidget {
  final String imagePath;
  final DateTime date; // 1. Changed from String name to DateTime date

  const Racks({
    super.key,
    required this.imagePath,
    required this.date, // 2. Updated Constructor
  });

  // 3. Helper function to format date as "DD/MM/YYYY"
  String get formattedDate {
    return "${date.day}/${date.month}/${date.year}";
  }

  @override
  Widget build(BuildContext context) {
    bool isDarkMode = Theme.of(context).brightness == Brightness.dark;

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          height: 55,
          width: 55,
          decoration: BoxDecoration(
            color: Colors.grey[200],
            shape: BoxShape.circle,
            border: Border.all(
              color: Colors.grey.shade300,
              width: 2,
            ),
            image: DecorationImage(
              fit: BoxFit.cover,
              image: AssetImage(imagePath),
            ),
          ),
        ),
        SizedBox(height: 8),
        Text(
          formattedDate, // 4. Display the formatted date string here
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w600,
            color: (isDarkMode) ? Colors.white : Colors.black87,
          ),
        ),
      ],
    );
  }
}