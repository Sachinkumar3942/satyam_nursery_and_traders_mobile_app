import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:satyam_nursery_and_traders/screens/collections/widgets/collection_detail_screen.dart';

// Simple model to hold collection data
class CollectionModel {
  final String retailerName;
  final String providerName; // Added for search context
  final DateTime date;
  final double amount;
  final String imagePath;
  bool isCertified;

  CollectionModel({
    required this.retailerName,
    required this.providerName,
    required this.date,
    required this.amount,
    required this.imagePath,
    this.isCertified=false,
  });
}

class CollectionScreen extends StatefulWidget {
  const CollectionScreen({super.key});

  @override
  State<CollectionScreen> createState() => _CollectionScreenState();
}

class _CollectionScreenState extends State<CollectionScreen> {
  // Filters
  final List<String> _filters = [
    "Today",
    "Last Week",
    "Last Month",
    "Last Year",
    "Total"
  ];
  String _selectedFilter = "Total";
  String _searchQuery = "";

  // Mock Data
  final List<CollectionModel> _allCollections = [
    CollectionModel(retailerName: "Anand Traders", providerName: "Satyam", date: DateTime.now(), amount: 456.0, imagePath: ""),
    CollectionModel(retailerName: "Sachin Nursery", providerName: "Satyam", date: DateTime.now().add(const Duration(days: 2)), amount: 1500.0, imagePath: ""), // Future
    CollectionModel(retailerName: "Jay Shree Ram Traders", providerName: "Satyam", date: DateTime.now().subtract(const Duration(days: 1)), amount: 5000.0, imagePath: ""), // Past
    CollectionModel(retailerName: "Dinesh Store", providerName: "Satyam", date: DateTime.now().subtract(const Duration(days: 10)), amount: 1200.0, imagePath: ""),
    CollectionModel(retailerName: "Suresh Trading", providerName: "Satyam", date: DateTime.now().add(const Duration(days: 5)), amount: 300.0, imagePath: ""),
  ];

  // Helper to format currency
  String getCurrency(double amount) {
    return "₹ ${amount.toStringAsFixed(1)}";
  }

  // Helper to get Date string
  String getDateString(DateTime date) {
    if (DateUtils.isSameDay(date, DateTime.now())) {
      return "Today, ${DateFormat('hm a').format(date)}";
    }
    return DateFormat('dd MMM yyyy').format(date);
  }

  // Logic to determine Tile Color
  Color getTileColor(DateTime date) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final checkDate = DateTime(date.year, date.month, date.day);

    if (checkDate.isAtSameMomentAs(today)) {
      return Colors.green.shade50; // Same Day
    } else if (checkDate.isAfter(today)) {
      return Colors.amber.shade50; // Future
    } else {
      return Colors.blue.shade50; // Past
    }
  }

  // Logic to filter list based on Time and Search
  List<CollectionModel> get _filteredList {
    DateTime now = DateTime.now();
    DateTime todayDate = DateTime(now.year, now.month, now.day);

    // 1. FILTERING
    List<CollectionModel> activeList = _allCollections.where((item) {
      bool timeMatch = false;

      // Time Filters
      if (_selectedFilter == "Total") {
        timeMatch = true;
      } else if (_selectedFilter == "Today") {
        timeMatch = DateUtils.isSameDay(item.date, now);
      } else if (_selectedFilter == "Last Week") {
        timeMatch = item.date.isAfter(now.subtract(const Duration(days: 7))) &&
            item.date.isBefore(now);
      } else if (_selectedFilter == "Last Month") {
        timeMatch = item.date.isAfter(now.subtract(const Duration(days: 30)));
      } else if (_selectedFilter == "Last Year") {
        timeMatch = item.date.isAfter(now.subtract(const Duration(days: 365)));
      } else {
        // Fallback: If filter is unknown, show everything to prevent null error
        timeMatch = true;
      }

      // If time doesn't match, we MUST return false immediately
      if (!timeMatch) return false;

      // Search Filter
      if (_searchQuery.isEmpty) return true;

      final query = _searchQuery.toLowerCase();

      // *** MAKE SURE THE WORD 'return' IS HERE ***
      return item.retailerName.toLowerCase().contains(query) ||
          item.providerName.toLowerCase().contains(query) ||
          item.amount.toString().contains(query) ||
          getDateString(item.date).toLowerCase().contains(query);
    }).toList();

    // 2. SORTING (The logic we added previously)
    List<CollectionModel> todayList = [];
    List<CollectionModel> futureList = [];
    List<CollectionModel> pastList = [];

    for (var item in activeList) {
      DateTime itemDateOnly = DateTime(item.date.year, item.date.month, item.date.day);
      if (itemDateOnly.isAtSameMomentAs(todayDate)) {
        todayList.add(item);
      } else if (itemDateOnly.isAfter(todayDate)) {
        futureList.add(item);
      } else {
        pastList.add(item);
      }
    }

    todayList.sort((a, b) => a.date.compareTo(b.date));
    futureList.sort((a, b) => a.date.compareTo(b.date));
    pastList.sort((a, b) => b.date.compareTo(a.date));

    return [...todayList, ...futureList, ...pastList];
  }

  @override
  Widget build(BuildContext context) {
    // Calculate Totals for the Summary Card based on current view
    double totalCollected = 0;
    double totalPayback = 0; // Assuming negative amounts or separate logic for payback

    // For this example, I'll treat all positive as collection.
    // You can modify logic if you have an 'isPayback' boolean in your model.
    for (var item in _filteredList) {
      totalCollected += item.amount;
    }

    return Scaffold(
      backgroundColor: Colors.grey[100],
      body: Column(
        children: [
          // 1. Header Section (Summary Card)
          Container(
            color: Colors.blue[900],
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 20),
            child: Card(
              elevation: 4,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 20.0),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        children: [
                          const Text("Total Collection", style: TextStyle(color: Colors.grey, fontSize: 14)),
                          const SizedBox(height: 4),
                          Text(getCurrency(totalCollected),
                              style: const TextStyle(color: Colors.green, fontSize: 20, fontWeight: FontWeight.bold)),
                        ],
                      ),
                    ),
                    Container(height: 40, width: 1, color: Colors.grey[300]),
                    Expanded(
                      child: Column(
                        children: [
                          const Text("Total Payback", style: TextStyle(color: Colors.grey, fontSize: 14)),
                          const SizedBox(height: 4),
                          // Hardcoded 0 for demo, replace with actual logic
                          Text(getCurrency(totalPayback),
                              style: const TextStyle(color: Colors.red, fontSize: 20, fontWeight: FontWeight.bold)),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),

          // 2. Filter Section
          Container(
            color: Colors.white,
            padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 16),
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: _filters.map((filter) {
                  bool isSelected = _selectedFilter == filter;
                  return Padding(
                    padding: const EdgeInsets.only(right: 8.0),
                    child: ChoiceChip(
                      label: Text(filter),
                      selected: isSelected,
                      selectedColor: Colors.blue[900],
                      labelStyle: TextStyle(
                        color: isSelected ? Colors.white : Colors.black,
                        fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
                      ),
                      backgroundColor: Colors.grey[200],
                      onSelected: (bool selected) {
                        setState(() {
                          _selectedFilter = filter;
                        });
                      },
                    ),
                  );
                }).toList(),
              ),
            ),
          ),

          // 3. Search Bar
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            child: Card(
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
              child: TextField(
                onChanged: (val) {
                  setState(() {
                    _searchQuery = val;
                  });
                },
                decoration: const InputDecoration(
                  hintText: "Search by Name, Date, Amount...",
                  prefixIcon: Icon(Icons.search, color: Colors.blue),
                  suffixIcon: Icon(Icons.filter_list, color: Colors.blue),
                  border: InputBorder.none,
                  contentPadding: EdgeInsets.symmetric(vertical: 15),
                ),
              ),
            ),
          ),

          // 4. List View
          Expanded(
            child: ListView.builder(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              itemCount: _filteredList.length,
              itemBuilder: (context, index) {
                final item = _filteredList[index];

                return Card(
                  color: getTileColor(item.date),
                  margin: const EdgeInsets.only(bottom: 10),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                  child: ListTile(
                    onTap: () async {
                      // 1. Wait for result from Detail Screen
                      await Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (context) => CollectionDetailScreen(collection: item),
                        ),
                      );
                      // 2. Rebuild list when coming back (to show new Certified status)
                      setState(() {});
                    },
                    contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                    leading: CircleAvatar(
                      backgroundColor: Colors.grey[300],
                      backgroundImage: item.imagePath.isNotEmpty ? AssetImage(item.imagePath) : null,
                      child: item.imagePath.isEmpty ? const Icon(Icons.person, color: Colors.grey) : null,
                    ),
                    title: Text(
                      item.retailerName,
                      style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                    ),
                    subtitle: Text(
                      getDateString(item.date),
                      style: TextStyle(color: Colors.grey[600], fontSize: 13),
                    ),
                    trailing: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Text(
                          getCurrency(item.amount),
                          style: const TextStyle(color: Colors.green, fontWeight: FontWeight.bold, fontSize: 16),
                        ),
                        const SizedBox(height: 6),

                        // --- STATUS INDICATOR (Read Only) ---
                        if (item.isCertified)
                        // CERTIFIED STATUS
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                "Certified",
                                style: TextStyle(fontSize: 12, color: Colors.green[800], fontWeight: FontWeight.w600),
                              ),
                              const SizedBox(width: 4),
                              const Icon(Icons.check_circle, size: 16, color: Colors.green),
                            ],
                          )
                        else
                        // UNCERTIFIED STATUS
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                "Uncertified",
                                style: TextStyle(fontSize: 12, color: Colors.grey[600], fontWeight: FontWeight.w600),
                              ),
                              const SizedBox(width: 4),
                              Icon(Icons.info_outline, size: 16, color: Colors.grey[600]),
                            ],
                          ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () {},
        backgroundColor: Colors.pink[800],
        icon: const Icon(Icons.add, color: Colors.white),
        label: const Text(
          "Add Collection",
          style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
        ),
      ),
    );
  }
}