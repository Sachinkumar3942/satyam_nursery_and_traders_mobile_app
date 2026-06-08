import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:intl/intl.dart';
import 'package:satyam_nursery_and_traders/models/transaction_model.dart';
import 'package:satyam_nursery_and_traders/services/database_service.dart';
import 'package:satyam_nursery_and_traders/services/report_service.dart';

class CustomerTransactionsReportScreen extends StatefulWidget {
  const CustomerTransactionsReportScreen({super.key});

  @override
  State<CustomerTransactionsReportScreen> createState() => _CustomerTransactionsReportScreenState();
}

class _CustomerTransactionsReportScreenState extends State<CustomerTransactionsReportScreen> {
  final NumberFormat _currencyFormat = NumberFormat('#,##,###');
  
  late DateTime _startDate;
  late DateTime _endDate;
  String _searchQuery = "";
  String _presetPeriod = "THIS MONTH";

  final TextEditingController _searchController = TextEditingController();

  @override
  void initState() {
    super.initState();
    _setDateRangeForPreset("THIS MONTH");
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  void _setDateRangeForPreset(String preset) {
    final now = DateTime.now();
    DateTime start;
    DateTime end;

    switch (preset) {
      case "THIS MONTH":
        start = DateTime(now.year, now.month, 1);
        end = DateTime(now.year, now.month + 1, 1).subtract(const Duration(seconds: 1));
        break;
      case "LAST MONTH":
        start = DateTime(now.year, now.month - 1, 1);
        end = DateTime(now.year, now.month, 1).subtract(const Duration(seconds: 1));
        break;
      case "THIS WEEK":
        int daysToSubtract = now.weekday - 1; // Assuming Monday start
        start = DateTime(now.year, now.month, now.day).subtract(Duration(days: daysToSubtract));
        end = DateTime(now.year, now.month, now.day, 23, 59, 59);
        break;
      case "ALL TIME":
        start = DateTime(2000, 1, 1);
        end = DateTime(2100, 12, 31, 23, 59, 59);
        break;
      default:
        return; // CUSTOM mode does not change dates automatically
    }

    setState(() {
      _startDate = start;
      _endDate = end;
      _presetPeriod = preset;
    });
  }

  Future<void> _selectStartDate() async {
    final DateTime? picked = await showDatePicker(
      context: context,
      initialDate: _startDate,
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
    );
    if (picked != null) {
      setState(() {
        _startDate = DateTime(picked.year, picked.month, picked.day);
        _presetPeriod = "CUSTOM";
      });
    }
  }

  Future<void> _selectEndDate() async {
    final DateTime? picked = await showDatePicker(
      context: context,
      initialDate: _endDate,
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
    );
    if (picked != null) {
      setState(() {
        _endDate = DateTime(picked.year, picked.month, picked.day, 23, 59, 59);
        _presetPeriod = "CUSTOM";
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final dbService = Provider.of<DatabaseService>(context, listen: false);
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final primaryColor = isDark ? Colors.blueAccent : Colors.blue[900]!;

    return Scaffold(
      backgroundColor: isDark ? Colors.grey[900] : Colors.white,
      appBar: AppBar(
        backgroundColor: primaryColor,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: Colors.white),
          onPressed: () => Navigator.pop(context),
        ),
        title: const Text(
          "View Report",
          style: TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.bold),
        ),
      ),
      body: StreamBuilder<List<TransactionModel>>(
        stream: dbService.getAllTransactions(),
        builder: (context, snapshot) {
          if (!snapshot.hasData) {
            return const Center(child: CircularProgressIndicator());
          }

          final allTransactions = snapshot.data!;

          // Filter by date range and search query
          final filteredTransactions = allTransactions.where((t) {
            final matchesDate = t.date.isAfter(_startDate.subtract(const Duration(seconds: 1))) &&
                t.date.isBefore(_endDate.add(const Duration(seconds: 1)));
            final matchesQuery = t.retailerName.toLowerCase().contains(_searchQuery.toLowerCase()) ||
                t.billNumber.toLowerCase().contains(_searchQuery.toLowerCase()) ||
                t.details.toLowerCase().contains(_searchQuery.toLowerCase());
            return matchesDate && matchesQuery;
          }).toList();

          // Calculations
          double totalYouGave = 0;
          double totalYouGot = 0;
          for (var t in filteredTransactions) {
            if (t.isCredit) {
              totalYouGot += t.amount;
            } else {
              totalYouGave += t.amount;
            }
          }
          double netBalance = totalYouGot - totalYouGave;

          return Column(
            children: [
              // --- DATE SELECTOR HEADER ---
              Container(
                color: primaryColor,
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
                child: Column(
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: GestureDetector(
                            onTap: _selectStartDate,
                            child: Container(
                              padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 16),
                              decoration: BoxDecoration(
                                color: Colors.white,
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Row(
                                children: [
                                  Icon(Icons.calendar_today, color: Colors.grey[600], size: 18),
                                  const SizedBox(width: 8),
                                  Text(
                                    DateFormat('dd MMM yy').format(_startDate).toUpperCase(),
                                    style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14, color: Colors.black87),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: GestureDetector(
                            onTap: _selectEndDate,
                            child: Container(
                              padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 16),
                              decoration: BoxDecoration(
                                color: Colors.white,
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Row(
                                children: [
                                  Icon(Icons.calendar_today, color: Colors.grey[600], size: 18),
                                  const SizedBox(width: 8),
                                  Text(
                                    DateFormat('dd MMM yy').format(_endDate).toUpperCase(),
                                    style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14, color: Colors.black87),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),

                    // --- SEARCH & FILTER ROW ---
                    Row(
                      children: [
                        Expanded(
                          child: Container(
                            height: 45,
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: TextField(
                              controller: _searchController,
                              onChanged: (val) => setState(() => _searchQuery = val),
                              style: const TextStyle(color: Colors.black),
                              decoration: InputDecoration(
                                hintText: "Search Entries",
                                hintStyle: TextStyle(color: Colors.grey[500], fontSize: 14),
                                prefixIcon: Icon(Icons.search, color: Colors.blue[900]),
                                suffixIcon: _searchQuery.isNotEmpty
                                    ? IconButton(
                                        icon: const Icon(Icons.clear, color: Colors.grey, size: 20),
                                        onPressed: () {
                                          _searchController.clear();
                                          setState(() => _searchQuery = "");
                                        },
                                      )
                                    : null,
                                border: InputBorder.none,
                                contentPadding: const EdgeInsets.symmetric(vertical: 10),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Container(
                          height: 45,
                          padding: const EdgeInsets.symmetric(horizontal: 12),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: DropdownButtonHideUnderline(
                            child: DropdownButton<String>(
                              value: _presetPeriod,
                              style: TextStyle(color: Colors.blue[900], fontWeight: FontWeight.bold, fontSize: 13),
                              icon: Icon(Icons.keyboard_arrow_down, color: Colors.blue[900]),
                              items: ["THIS MONTH", "LAST MONTH", "THIS WEEK", "ALL TIME", "CUSTOM"].map((String val) {
                                return DropdownMenuItem<String>(
                                  value: val,
                                  child: Text(val),
                                );
                              }).toList(),
                              onChanged: (val) {
                                if (val != null) {
                                  _setDateRangeForPreset(val);
                                }
                              },
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),

              // --- SUMMARY CARD ---
              Container(
                color: isDark ? Colors.grey[900] : Colors.white,
                padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 16.0),
                child: Column(
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text(
                          "Net Balance",
                          style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Colors.black87),
                        ),
                        Text(
                          "₹ ${_currencyFormat.format(netBalance.abs())}",
                          style: TextStyle(
                            fontSize: 22,
                            fontWeight: FontWeight.bold,
                            color: netBalance >= 0 ? Colors.green[800] : Colors.red[800],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    const Divider(height: 1, color: Colors.grey),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          flex: 2,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                "TOTAL",
                                style: TextStyle(color: Colors.grey[500], fontSize: 10, fontWeight: FontWeight.bold),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                "${filteredTransactions.length} Entries",
                                style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14, color: Colors.black87),
                              ),
                            ],
                          ),
                        ),
                        Expanded(
                          flex: 1,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.end,
                            children: [
                              Text(
                                "YOU GAVE",
                                style: TextStyle(color: Colors.grey[500], fontSize: 10, fontWeight: FontWeight.bold),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                "₹ ${_currencyFormat.format(totalYouGave)}",
                                style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14, color: Colors.red),
                              ),
                            ],
                          ),
                        ),
                        Expanded(
                          flex: 1,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.end,
                            children: [
                              Text(
                                "YOU GOT",
                                style: TextStyle(color: Colors.grey[500], fontSize: 10, fontWeight: FontWeight.bold),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                "₹ ${_currencyFormat.format(totalYouGot)}",
                                style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14, color: Colors.green),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),

              const Divider(height: 1, thickness: 1),

              // --- TRANSACTIONS LEDGER ---
              Expanded(
                child: filteredTransactions.isEmpty
                    ? Center(
                        child: Text(
                          "No entries found for this range.",
                          style: TextStyle(color: Colors.grey[500], fontSize: 14),
                        ),
                      )
                    : ListView.separated(
                        itemCount: filteredTransactions.length,
                        separatorBuilder: (context, index) => const Divider(height: 1, thickness: 0.5),
                        itemBuilder: (context, index) {
                          final t = filteredTransactions[index];
                          final timeStr = DateFormat('dd Jun 26 • hh:mm a').format(t.date);

                          return Row(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              // Left Info Column (50% width)
                              Expanded(
                                flex: 2,
                                child: Padding(
                                  padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 12.0),
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    children: [
                                      Text(
                                        t.retailerName,
                                        style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14, color: Colors.black87),
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                      const SizedBox(height: 4),
                                      Text(
                                        timeStr,
                                        style: TextStyle(color: Colors.grey[500], fontSize: 11),
                                      ),
                                      if (t.billNumber.isNotEmpty) ...[
                                        const SizedBox(height: 2),
                                        Text(
                                          "Bill No. ${t.billNumber}",
                                          style: TextStyle(color: Colors.grey[700], fontSize: 12, fontWeight: FontWeight.w500),
                                        ),
                                      ],
                                      if (t.details.isNotEmpty) ...[
                                        const SizedBox(height: 2),
                                        Text(
                                          t.details,
                                          style: TextStyle(color: Colors.grey[600], fontSize: 12),
                                          maxLines: 2,
                                          overflow: TextOverflow.ellipsis,
                                        ),
                                      ],
                                    ],
                                  ),
                                ),
                              ),

                              // Middle You Gave Column (25% width with light pink/red background)
                              Expanded(
                                flex: 1,
                                child: Container(
                                  color: Colors.red[50]?.withOpacity(0.4),
                                  alignment: Alignment.centerRight,
                                  padding: const EdgeInsets.only(right: 12.0),
                                  child: !t.isCredit
                                      ? Text(
                                          "₹ ${_currencyFormat.format(t.amount)}",
                                          style: const TextStyle(fontWeight: FontWeight.bold, color: Colors.red, fontSize: 14),
                                        )
                                      : const SizedBox.shrink(),
                                ),
                              ),

                              // Right You Got Column (25% width)
                              Expanded(
                                flex: 1,
                                child: Container(
                                  alignment: Alignment.centerRight,
                                  padding: const EdgeInsets.only(right: 12.0),
                                  child: t.isCredit
                                      ? Text(
                                          "₹ ${_currencyFormat.format(t.amount)}",
                                          style: const TextStyle(fontWeight: FontWeight.bold, color: Colors.green, fontSize: 14),
                                        )
                                      : const SizedBox.shrink(),
                                ),
                              ),
                            ],
                          );
                        },
                      ),
              ),

              // --- DOWNLOAD BUTTON ---
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(16.0),
                color: isDark ? Colors.grey[900] : Colors.white,
                child: ElevatedButton.icon(
                  onPressed: () async {
                    if (filteredTransactions.isEmpty) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(content: Text("No transactions to download.")),
                      );
                      return;
                    }
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(content: Text("Generating PDF Ledger...")),
                    );
                    await ReportService.generateTransactionsReport(
                      transactions: filteredTransactions,
                      startDate: _startDate,
                      endDate: _endDate,
                      totalYouGave: totalYouGave,
                      totalYouGot: totalYouGot,
                      netBalance: netBalance,
                    );
                  },
                  icon: const Icon(Icons.picture_as_pdf, color: Colors.white),
                  label: const Text(
                    "DOWNLOAD",
                    style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16, color: Colors.white),
                  ),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: primaryColor,
                    padding: const EdgeInsets.symmetric(vertical: 14.0),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}
