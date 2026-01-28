import 'package:flutter/material.dart';

/// Call this function to show the bottom sheet
void showDateSelectionSheet({
  required BuildContext context,
  required String name,
  DateTime? currentDate,
  required Function(DateTime?) onDateSelected, // Callback to return the selected date
}) {
  showModalBottomSheet(
    context: context,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
    ),
    builder: (context) {
      return _DatePickerSheetContent(name: name, currentDate:currentDate, onDateSelected: onDateSelected);
    },
  );
}

class _DatePickerSheetContent extends StatelessWidget {
  final String name;
  final DateTime? currentDate;
  final Function(DateTime?) onDateSelected;

  const _DatePickerSheetContent({
    required this.name,
    this.currentDate,
    required this.onDateSelected,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 20, horizontal: 16),
      child: Column(
        mainAxisSize: MainAxisSize.min, // Wrap content height
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      "Set due date for $name",
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      "Satyam Nursery and Traders will remind customer on selected date",
                      style: TextStyle(
                        fontSize: 12,
                        color: Colors.grey[600],
                      ),
                    ),
                  ],
                ),
              ),
              // SHOW REMOVE BUTTON IF DATE EXISTS
              if (currentDate != null)
                IconButton(
                  icon: const Icon(Icons.delete_outline, color: Colors.red),
                  tooltip: "Remove Reminder",
                  onPressed: () {
                    onDateSelected(null); // Pass null to remove
                    Navigator.pop(context);
                  },
                ),
            ],
          ),
          const SizedBox(height: 20),

          // 3. Option: Next Week
          _DateOption(
            label: "Next Week",
            onTap: () {
              DateTime nextWeek = DateTime.now().add(const Duration(days: 7));
              onDateSelected(nextWeek);
              Navigator.pop(context);
            },
          ),

          // 4. Option: Next Month
          _DateOption(
            label: "Next Month",
            onTap: () {
              DateTime nextMonth = DateTime.now().add(const Duration(days: 30));
              onDateSelected(nextMonth);
              Navigator.pop(context);
            },
          ),

          // 5. Option: Calendar
          _DateOption(
            label: "Calendar",
            onTap: () async {
              Navigator.pop(context);
              // Open the system Date Picker
              DateTime? pickedDate = await showDatePicker(
                context: context,
                initialDate: currentDate ?? DateTime.now(),
                firstDate: DateTime.now(),
                lastDate: DateTime(2100),
              );

              if (pickedDate != null) {
                onDateSelected(pickedDate);
              }
            },
          ),
        ],
      ),
    );
  }
}

// Helper Widget for the rows
class _DateOption extends StatelessWidget {
  final String label;
  final VoidCallback onTap;

  const _DateOption({required this.label, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 12.0),
        child: Row(
          children: [
            Container(
              height: 20,
              width: 20,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(color: Colors.grey, width: 2),
              ),
            ),
            const SizedBox(width: 16),
            Text(
              label,
              style: const TextStyle(fontSize: 16, color: Colors.black87),
            ),
          ],
        ),
      ),
    );
  }
}