import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import 'package:satyam_nursery_and_traders/models/retailer_model.dart';
import 'package:satyam_nursery_and_traders/models/transaction_model.dart';
import 'package:satyam_nursery_and_traders/services/database_service.dart';
import 'package:satyam_nursery_and_traders/screens/collections/widgets/collection_detail_screen.dart';

class CollectionScreen extends StatefulWidget {
  const CollectionScreen({super.key});

  @override
  State<CollectionScreen> createState() => _CollectionScreenState();
}

class _CollectionScreenState extends State<CollectionScreen> {
  // Filters
  final List<String> _filters = ["Today", "Last Week", "Last Month", "Total"];
  String _selectedFilter = "Total";
  String _searchQuery = "";

  @override
  Widget build(BuildContext context) {
    final dbService = Provider.of<DatabaseService>(context);

    return Scaffold(
      backgroundColor: Colors.grey[100],
      body: StreamBuilder<List<TransactionModel>>(
        stream: dbService.getAllTransactions(),
        builder: (context, snapshot) {
          if (!snapshot.hasData) return const Center(child: CircularProgressIndicator());

          // --- 1. FILTERING LOGIC ---
          final now = DateTime.now();
          List<TransactionModel> allItems = snapshot.data!;
          List<TransactionModel> filteredList = [];

          // A. Apply Search & Date Filters First
          filteredList = allItems.where((item) {
            // Search Filter
            bool matchesSearch = _searchQuery.isEmpty ||
                item.retailerName.toLowerCase().contains(_searchQuery.toLowerCase()) ||
                item.amount.toString().contains(_searchQuery);

            // Date Filter
            bool matchesDate = true;
            if (_selectedFilter == "Today") {
              matchesDate = DateUtils.isSameDay(item.date, now);
            } else if (_selectedFilter == "Last Week") {
              matchesDate = item.date.isAfter(now.subtract(const Duration(days: 7)));
            } else if (_selectedFilter == "Last Month") {
              matchesDate = item.date.isAfter(now.subtract(const Duration(days: 30)));
            }

            return matchesSearch && matchesDate;
          }).toList();

          // --- 2. CALCULATE TOTALS (UPDATED LOGIC) ---
          double totalCollected = 0; // Credit (Incoming)
          double totalPayback = 0;   // Debit (Outgoing)

          for (var item in filteredList) {
            if (item.isCredit) {
              // --- CHANGE HERE: Only count Collection if Certified ---
              if (item.isCertified) {
                totalCollected += item.amount;
              }
            } else {
              // Payback (giving goods/money) is counted immediately
              totalPayback += item.amount;
            }
          }

          // --- 3. SORTING & GROUPING ---
          List<TransactionModel> todayList = [];
          List<TransactionModel> futureList = [];
          List<TransactionModel> pastList = [];

          for (var item in filteredList) {
            if (DateUtils.isSameDay(item.date, now)) {
              todayList.add(item);
            } else if (item.date.isAfter(now)) {
              futureList.add(item);
            } else {
              pastList.add(item);
            }
          }

          // Sort Logic
          futureList.sort((a, b) => a.date.compareTo(b.date)); // Future: Ascending
          todayList.sort((a, b) => b.date.compareTo(a.date));  // Today: Descending
          pastList.sort((a, b) => b.date.compareTo(a.date));   // Past: Descending

          final finalDisplayList = [...todayList, ...futureList, ...pastList];

          return Column(
            children: [
              // --- SECTION A: SUMMARY CARD ---
              Container(
                color: Colors.blue[900],
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 20),
                child: Column(
                  children: [
                    TextField(
                      decoration: InputDecoration(
                        hintText: "Search collections...",
                        prefixIcon: const Icon(Icons.search),
                        filled: true,
                        fillColor: Colors.white,
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(30), borderSide: BorderSide.none),
                        contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 0),
                      ),
                      onChanged: (val) => setState(() => _searchQuery = val),
                    ),
                    const SizedBox(height: 20),

                    Row(
                      children: [
                        Expanded(
                          child: Column(
                            children: [
                              const Text("Total Collection", style: TextStyle(color: Colors.white70, fontSize: 12)),
                              const SizedBox(height: 4),
                              Text("₹ ${totalCollected.toStringAsFixed(0)}", style: const TextStyle(color: Colors.greenAccent, fontSize: 24, fontWeight: FontWeight.bold)),
                            ],
                          ),
                        ),
                        Container(height: 40, width: 1, color: Colors.white24),
                        Expanded(
                          child: Column(
                            children: [
                              const Text("Total Payback", style: TextStyle(color: Colors.white70, fontSize: 12)),
                              const SizedBox(height: 4),
                              Text("₹ ${totalPayback.toStringAsFixed(0)}", style: const TextStyle(color: Colors.redAccent, fontSize: 24, fontWeight: FontWeight.bold)),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),

              // --- SECTION B: FILTER TABS ---
              Container(
                height: 50,
                color: Colors.white,
                child: ListView.builder(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  itemCount: _filters.length,
                  itemBuilder: (context, index) {
                    final filter = _filters[index];
                    final isSelected = _selectedFilter == filter;
                    return Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 4),
                      child: ChoiceChip(
                        label: Text(filter),
                        selected: isSelected,
                        onSelected: (selected) => setState(() => _selectedFilter = filter),
                        selectedColor: Colors.blue[900],
                        labelStyle: TextStyle(color: isSelected ? Colors.white : Colors.black, fontWeight: isSelected ? FontWeight.bold : FontWeight.normal),
                        backgroundColor: Colors.grey[200],
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20), side: BorderSide.none),
                        showCheckmark: false,
                      ),
                    );
                  },
                ),
              ),

              // --- SECTION C: LIST ---
              Expanded(
                child: finalDisplayList.isEmpty
                    ? const Center(child: Text("No collections found."))
                    : ListView.builder(
                  padding: const EdgeInsets.only(top: 8),
                  itemCount: finalDisplayList.length,
                  itemBuilder: (context, index) {
                    final item = finalDisplayList[index];

                    // Color Logic
                    Color tileColor;
                    if (DateUtils.isSameDay(item.date, now)) {
                      tileColor = const Color(0xFFE8F5E9);
                    } else if (item.date.isAfter(now)) {
                      tileColor = const Color(0xFFFFFDE7);
                    } else {
                      tileColor = const Color(0xFFE3F2FD);
                    }

                    return Card(
                      color: tileColor,
                      elevation: 0.5,
                      margin: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                      child: ListTile(
                        onTap: () {
                          Navigator.push(context, MaterialPageRoute(builder: (context) => CollectionDetailScreen(transaction: item)));
                        },
                        leading: CircleAvatar(
                          backgroundColor: Colors.white,
                          child: Icon(
                            item.date.isAfter(now) && !DateUtils.isSameDay(item.date, now)
                                ? Icons.event_available
                                : (item.isCredit ? Icons.arrow_downward : Icons.arrow_upward),
                            color: item.date.isAfter(now) && !DateUtils.isSameDay(item.date, now)
                                ? Colors.orange
                                : (item.isCredit ? Colors.green : Colors.red),
                          ),
                        ),
                        title: Text(item.retailerName, style: const TextStyle(fontWeight: FontWeight.bold)),
                        subtitle: Text(DateFormat('dd MMM yyyy • hh:mm a').format(item.date)),
                        trailing: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            Text(
                                "₹ ${item.amount.toStringAsFixed(0)}",
                                style: TextStyle(
                                    color: item.isCredit ? Colors.green[800] : Colors.red[800],
                                    fontWeight: FontWeight.bold,
                                    fontSize: 16
                                )
                            ),
                            if (item.isCertified)
                              const Text("Certified", style: TextStyle(color: Colors.green, fontSize: 10, fontWeight: FontWeight.bold))
                            else if (item.date.isAfter(now) && !DateUtils.isSameDay(item.date, now))
                              const Text("Scheduled", style: TextStyle(color: Colors.orange, fontSize: 10, fontWeight: FontWeight.bold)),
                          ],
                        ),
                      ),
                    );
                  },
                ),
              ),
            ],
          );
        },
      ),

      floatingActionButton: FloatingActionButton.extended(
        backgroundColor: Colors.blue[900],
        onPressed: () => _showScheduleDialog(context, dbService),
        icon: const Icon(Icons.schedule, color: Colors.white),
        label: const Text("Schedule Collection", style: TextStyle(color: Colors.white)),
      ),
    );
  }

  void _showScheduleDialog(BuildContext context, DatabaseService db) {
    final providerCtrl = TextEditingController(text: "Satyam");
    final amountCtrl = TextEditingController();
    final billCtrl = TextEditingController();

    DateTime selectedDate = DateTime.now().add(const Duration(days: 1));

    // CHANGE 1: Use String (ID) instead of the whole Object
    String? selectedRetailerId;

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (context, setStateDialog) {
          return AlertDialog(
            title: const Text("Schedule Future Collection"),
            content: SingleChildScrollView(
              child: SizedBox(
                width: double.maxFinite,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    // --- DROPDOWN (Now uses ID) ---
                    StreamBuilder<List<RetailerModel>>(
                      stream: db.getRetailers(),
                      builder: (context, snapshot) {
                        if (!snapshot.hasData) return const LinearProgressIndicator();

                        // Create dropdown items where value is the ID (String)
                        List<DropdownMenuItem<String>> items = snapshot.data!.map((retailer) {
                          return DropdownMenuItem(
                            value: retailer.id, // <--- Value is ID
                            child: Text(
                              retailer.name,
                              overflow: TextOverflow.ellipsis,
                            ),
                          );
                        }).toList();

                        return DropdownButtonFormField<String>(
                          isExpanded: true,
                          decoration: const InputDecoration(
                              labelText: "Select Retailer",
                              icon: Icon(Icons.store)
                          ),
                          items: items,
                          value: selectedRetailerId,
                          onChanged: (val) => setStateDialog(() => selectedRetailerId = val),
                        );
                      },
                    ),

                    // --- INPUT FIELDS ---
                    TextField(
                        controller: providerCtrl,
                        decoration: const InputDecoration(labelText: "Provider Name", icon: Icon(Icons.person))
                    ),
                    TextField(
                        controller: amountCtrl,
                        keyboardType: TextInputType.number,
                        decoration: const InputDecoration(labelText: "Amount (₹)", icon: Icon(Icons.currency_rupee))
                    ),
                    TextField(
                        controller: billCtrl,
                        decoration: const InputDecoration(labelText: "Bill Number", icon: Icon(Icons.receipt))
                    ),

                    const SizedBox(height: 20),

                    // --- DATE PICKER ---
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Flexible(
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(Icons.calendar_today, color: Colors.grey),
                              const SizedBox(width: 8),
                              Flexible(
                                child: Text(
                                  "Date: ${DateFormat('dd MMM yyyy').format(selectedDate)}",
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                            ],
                          ),
                        ),
                        TextButton(
                          onPressed: () async {
                            DateTime? picked = await showDatePicker(
                              context: context,
                              initialDate: selectedDate,
                              firstDate: DateTime.now(),
                              lastDate: DateTime(2100),
                            );
                            if (picked != null) {
                              setStateDialog(() => selectedDate = picked);
                            }
                          },
                          child: const Text("CHANGE", style: TextStyle(fontWeight: FontWeight.bold)),
                        )
                      ],
                    )
                  ],
                ),
              ),
            ),
            actions: [
              TextButton(onPressed: () => Navigator.pop(ctx), child: const Text("Cancel")),
              ElevatedButton(
                onPressed: () async {
                  // CHANGE 2: Logic to find name from ID
                  if (selectedRetailerId != null && amountCtrl.text.isNotEmpty) {

                    // We need to fetch the Name because we only have the ID selected
                    // We can get it by looking up the ID in the database list
                    final retailers = await db.getRetailers().first;
                    final selectedRetailer = retailers.firstWhere((r) => r.id == selectedRetailerId);

                    await db.addTransaction(
                      retailerId: selectedRetailer.id,
                      retailerName: selectedRetailer.name,
                      amount: double.parse(amountCtrl.text),
                      isCredit: true,
                      details: "Scheduled Collection",
                      billNumber: billCtrl.text,
                      customDate: selectedDate,
                      providerName: providerCtrl.text,
                    );
                    Navigator.pop(ctx);
                    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text("Collection Scheduled!")));
                  }
                },
                child: const Text("Schedule"),
              )
            ],
          );
        },
      ),
    );
  }
}