import 'package:flutter/material.dart';
import 'package:satyam_nursery_and_traders/models/item_model.dart';

class ItemSearchScreen extends StatefulWidget {
  final List<ItemModel> availableItems;

  const ItemSearchScreen({super.key, required this.availableItems});

  @override
  State<ItemSearchScreen> createState() => _ItemSearchScreenState();
}

class _ItemSearchScreenState extends State<ItemSearchScreen> {
  String searchQuery = "";
  late TextEditingController _searchController;

  @override
  void initState() {
    super.initState();
    _searchController = TextEditingController();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // Filter the items based on search
    List<ItemModel> filteredItems = widget.availableItems.where(
            (item) => item.name.toLowerCase().contains(searchQuery.toLowerCase())
    ).toList();

    // Check if what the user typed is a brand new item
    bool isNewItem = searchQuery.isNotEmpty && !widget.availableItems.any(
            (item) => item.name.toLowerCase() == searchQuery.toLowerCase()
    );

    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        backgroundColor: Colors.blue[900],
        iconTheme: const IconThemeData(color: Colors.white),
        title: TextField(
          controller: _searchController,
          autofocus: true, // Keyboard opens automatically
          style: const TextStyle(color: Colors.white, fontSize: 18),
          cursorColor: Colors.white,
          decoration: const InputDecoration(
            hintText: "Search or type new item...",
            hintStyle: TextStyle(color: Colors.white70),
            border: InputBorder.none,
          ),
          onChanged: (val) {
            setState(() {
              searchQuery = val.trim();
            });
          },
        ),
        actions: [
          if (searchQuery.isNotEmpty)
            IconButton(
              icon: const Icon(Icons.clear),
              onPressed: () {
                _searchController.clear();
                setState(() { searchQuery = ""; });
              },
            )
        ],
      ),
      body: ListView(
        children: [
          // 1. Show "Add as New Item" button if it doesn't exist
          if (isNewItem)
            ListTile(
              leading: const Icon(Icons.add_circle, color: Colors.blue, size: 30),
              title: Text('Add "$searchQuery" as new item', style: const TextStyle(fontWeight: FontWeight.bold, color: Colors.blue)),
              subtitle: const Text("Will be saved to inventory on print"),
              contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
              onTap: () {
                // Return the new item details back to the previous screen
                Navigator.pop(context, {
                  'name': searchQuery,
                  'rate': 0.0, // Let user enter price manually
                });
              },
            ),

          // 2. Show Existing Items with well gaps
          ...filteredItems.map((item) => Column(
            children: [
              ListTile(
                contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
                title: Text(item.name, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
                trailing: Text("₹ ${item.salesPrice.toStringAsFixed(0)}", style: const TextStyle(fontSize: 18, color: Colors.green, fontWeight: FontWeight.bold)),
                onTap: () {
                  // Return the existing item details back to the previous screen
                  Navigator.pop(context, {
                    'name': item.name,
                    'rate': item.salesPrice,
                  });
                },
              ),
              const Divider(height: 1, indent: 20, endIndent: 20),
            ],
          )),
        ],
      ),
    );
  }
}