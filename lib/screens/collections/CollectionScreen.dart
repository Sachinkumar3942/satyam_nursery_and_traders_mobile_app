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
  final List<String> _filters = ["Today", "Last Week", "Last Month", "Total"];
  String _selectedFilter = "Total";
  String _searchQuery = "";
  final NumberFormat _currencyFormat = NumberFormat('#,##,###');

  @override
  Widget build(BuildContext context) {
    final dbService = Provider.of<DatabaseService>(context);
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor, // Dynamic Background
      body: StreamBuilder<List<TransactionModel>>(
        stream: dbService.getAllTransactions(),
        builder: (context, snapshot) {
          if (!snapshot.hasData) return const Center(child: CircularProgressIndicator());

          // --- FILTERING & CALCULATION LOGIC ---
          final now = DateTime.now();
          List<TransactionModel> allItems = snapshot.data!;
          List<TransactionModel> filteredList = allItems.where((item) {
            bool matchesSearch = _searchQuery.isEmpty ||
                item.retailerName.toLowerCase().contains(_searchQuery.toLowerCase()) ||
                item.amount.toString().contains(_searchQuery);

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

          double totalVerified = 0;
          double totalPayback = 0;
          for (var item in filteredList) {
            if (item.isCredit) {
              if (item.isCertified) totalVerified += item.amount;
            } else {
              totalPayback += item.amount;
            }
          }

          // Sorting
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
          futureList.sort((a, b) => a.date.compareTo(b.date));
          todayList.sort((a, b) => b.date.compareTo(a.date));
          pastList.sort((a, b) => b.date.compareTo(a.date));
          final finalDisplayList = [...todayList, ...futureList, ...pastList];

          return Column(
            children: [
              // --- DASHBOARD HEADER ---
              Container(
                color: Theme.of(context).appBarTheme.backgroundColor, // Matches AppBar
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 20),
                child: Column(
                  children: [
                    TextField(
                      style: const TextStyle(color: Colors.black), // Input text always dark on white field
                      decoration: InputDecoration(
                        hintText: "Search collections...",
                        hintStyle: const TextStyle(color: Colors.grey),
                        prefixIcon: const Icon(Icons.search, color: Colors.grey),
                        filled: true,
                        fillColor: Colors.white, // Always white for contrast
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
                              Text("Verified Collection", style: TextStyle(color: isDark ? Colors.white70 : Colors.white70, fontSize: 12)),
                              const SizedBox(height: 4),
                              Text("₹ ${_currencyFormat.format(totalVerified)}", style: const TextStyle(color: Colors.greenAccent, fontSize: 24, fontWeight: FontWeight.bold)),
                            ],
                          ),
                        ),
                        Container(height: 40, width: 1, color: Colors.white24),
                        Expanded(
                          child: Column(
                            children: [
                              Text("Total Payback", style: TextStyle(color: isDark ? Colors.white70 : Colors.white70, fontSize: 12)),
                              const SizedBox(height: 4),
                              Text("₹ ${_currencyFormat.format(totalPayback)}", style: const TextStyle(color: Colors.redAccent, fontSize: 24, fontWeight: FontWeight.bold)),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),

              // --- FILTER TABS ---
              Container(
                height: 50,
                color: isDark ? const Color(0xFF1E1E1E) : Colors.white, // Card Color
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

                        // Dynamic Colors
                        selectedColor: isDark ? Colors.blueAccent : Colors.blue[900],
                        backgroundColor: isDark ? Colors.grey[800] : Colors.grey[200],
                        labelStyle: TextStyle(
                            color: isSelected ? Colors.white : (isDark ? Colors.white70 : Colors.black),
                            fontWeight: isSelected ? FontWeight.bold : FontWeight.normal
                        ),

                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20), side: BorderSide.none),
                        showCheckmark: false,
                      ),
                    );
                  },
                ),
              ),

              // --- LIST ---
              Expanded(
                child: finalDisplayList.isEmpty
                    ? Center(child: Text("No collections found.", style: TextStyle(color: isDark ? Colors.white54 : Colors.grey)))
                    : ListView.builder(
                  padding: const EdgeInsets.only(top: 8),
                  itemCount: finalDisplayList.length,
                  itemBuilder: (context, index) {
                    final item = finalDisplayList[index];

                    // Dynamic Tile Colors (Darker versions for Dark Mode)
                    Color tileColor;
                    if (DateUtils.isSameDay(item.date, now)) {
                      tileColor = isDark ? const Color(0xFF1B3A1B) : const Color(0xFFE8F5E9); // Green tint
                    } else if (item.date.isAfter(now)) {
                      tileColor = isDark ? const Color(0xFF3E3618) : const Color(0xFFFFFDE7); // Yellow tint
                    } else {
                      tileColor = isDark ? const Color(0xFF1A2733) : const Color(0xFFE3F2FD); // Blue tint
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
                          backgroundColor: isDark ? Colors.black45 : Colors.white,
                          child: Icon(
                            item.date.isAfter(now) && !DateUtils.isSameDay(item.date, now)
                                ? Icons.event_available
                                : (item.isCredit ? Icons.arrow_downward : Icons.arrow_upward),
                            color: item.date.isAfter(now) && !DateUtils.isSameDay(item.date, now)
                                ? Colors.orange
                                : (item.isCredit ? Colors.green : Colors.red),
                          ),
                        ),
                        title: Text(item.retailerName,
                            style: TextStyle(fontWeight: FontWeight.bold, color: isDark ? Colors.white : Colors.black)
                        ),
                        subtitle: Text(DateFormat('dd MMM • hh:mm a').format(item.date),
                            style: TextStyle(color: isDark ? Colors.white60 : Colors.black54)
                        ),
                        trailing: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            Text(
                                "₹ ${_currencyFormat.format(item.amount)}",
                                style: TextStyle(
                                    color: item.isCredit
                                        ? (isDark ? Colors.greenAccent : Colors.green[800])
                                        : (isDark ? Colors.redAccent : Colors.red[800]),
                                    fontWeight: FontWeight.bold,
                                    fontSize: 16
                                )
                            ),
                            if (item.isCertified)
                              Text("Certified", style: TextStyle(color: isDark ? Colors.greenAccent : Colors.green, fontSize: 10, fontWeight: FontWeight.bold))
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
        heroTag: null,
        backgroundColor: isDark ? Colors.blueAccent : Colors.blue[900],
        onPressed: () => _showScheduleDialog(context, dbService),
        icon: const Icon(Icons.schedule, color: Colors.white),
        label: const Text("Schedule Collection", style: TextStyle(color: Colors.white)),
      ),
    );
  }

  void _showScheduleDialog(BuildContext context, DatabaseService db) {
    // Note: Dialogs usually adapt automatically if Material App theme is set correctly
    final providerCtrl = TextEditingController(text: "Satyam");
    final amountCtrl = TextEditingController();
    final billCtrl = TextEditingController();
    DateTime selectedDate = DateTime.now().add(const Duration(days: 1));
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
                    StreamBuilder<List<RetailerModel>>(
                      stream: db.getRetailers(),
                      builder: (context, snapshot) {
                        if (!snapshot.hasData) return const LinearProgressIndicator();

                        List<DropdownMenuItem<String>> items = snapshot.data!.map((retailer) {
                          return DropdownMenuItem(
                            value: retailer.id,
                            child: Text(retailer.name, overflow: TextOverflow.ellipsis),
                          );
                        }).toList();

                        return DropdownButtonFormField<String>(
                          isExpanded: true,
                          decoration: const InputDecoration(labelText: "Select Retailer", icon: Icon(Icons.store)),
                          items: items,
                          value: selectedRetailerId,
                          onChanged: (val) => setStateDialog(() => selectedRetailerId = val),
                        );
                      },
                    ),

                    TextField(controller: providerCtrl, decoration: const InputDecoration(labelText: "Provider Name", icon: Icon(Icons.person))),
                    TextField(controller: amountCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: "Amount (₹)", icon: Icon(Icons.currency_rupee))),
                    TextField(controller: billCtrl, decoration: const InputDecoration(labelText: "Bill Number", icon: Icon(Icons.receipt))),

                    const SizedBox(height: 20),

                    Row(
                      children: [
                        const Icon(Icons.calendar_today, color: Colors.grey),
                        const SizedBox(width: 8),
                        Expanded(child: Text("Date: ${DateFormat('dd MMM yyyy').format(selectedDate)}")),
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
                  if (selectedRetailerId != null && amountCtrl.text.isNotEmpty) {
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