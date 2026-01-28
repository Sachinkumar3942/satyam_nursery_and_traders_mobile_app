import 'package:flutter/material.dart';

class RetailerWidget extends StatelessWidget {
  final String name;
  final String imagePath;
  final VoidCallback onTap;

  const RetailerWidget({
    super.key,
    required this.name,
    required this.imagePath,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    bool isDarkMode = Theme.of(context).brightness == Brightness.dark;

    return GestureDetector(
      onTap: onTap,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            height: 60,
            width: 60,
            decoration: BoxDecoration(
              color: Colors.blue[100],
              shape: BoxShape.circle,
              border: Border.all(
                color: Colors.blue.shade900,
                width: 2,
              ),
              // If imagePath is empty, show initial. Else show image.
              image: imagePath.isNotEmpty
                  ? DecorationImage(fit: BoxFit.cover, image: AssetImage(imagePath))
                  : null,
            ),
            child: imagePath.isEmpty
                ? Center(
                child: Text(
                    name.isNotEmpty ? name[0].toUpperCase() : "C",
                    style: TextStyle(
                        fontSize: 24,
                        fontWeight: FontWeight.bold,
                        color: Colors.blue[900]
                    )
                )
            )
                : null,
          ),
          const SizedBox(height: 8),
          SizedBox(
            width: 70, // Limit width to prevent text overflow
            child: Text(
              name,
              textAlign: TextAlign.center,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: (isDarkMode) ? Colors.white : Colors.black87,
              ),
            ),
          ),
        ],
      ),
    );
  }
}