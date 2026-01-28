import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:satyam_nursery_and_traders/main.dart';
import 'package:satyam_nursery_and_traders/models/retailer_model.dart';
import 'package:satyam_nursery_and_traders/models/transaction_model.dart';
import 'package:satyam_nursery_and_traders/screens/retailers/widgets/CustomerDetailScreen.dart';
import 'package:satyam_nursery_and_traders/services/database_service.dart';
import 'package:satyam_nursery_and_traders/screens/collections/CollectionScreen.dart';
import 'package:satyam_nursery_and_traders/screens/retailers/RetailerScreen.dart';
import 'package:satyam_nursery_and_traders/screens/home/widgets/item_banner.dart';
import 'package:satyam_nursery_and_traders/screens/home/widgets/retailer.dart'; // Ensure this matches the file name above
import 'package:satyam_nursery_and_traders/screens/retailers/widgets/customer_profile_screen.dart';//Import for navigation

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  int _selectedIndex = 0;
  int bannerIndex = 0;

  final List<String> banners = [
    'assets/images/acc.png',
    'assets/images/ultratech.png',
    'assets/images/nuvoco.png',
  ];

  void _onItemTapped(int index) {
    setState(() {
      _selectedIndex = index;
    });
  }

  @override
  Widget build(BuildContext context) {
    // Pages List
    final List<Widget> pages = [
      _buildHomeBody(context), // Pass context for Provider
      const CollectionScreen(),
      const RetailerScreen(),
    ];

    return Scaffold(
      backgroundColor: Colors.grey[50],
      appBar: AppBar(
        backgroundColor: Colors.blue[900], // Updated Brand Color
        elevation: 0,
        leading: Padding(
          padding: const EdgeInsets.all(10),
          child: Image.asset('assets/images/logosnt.png', errorBuilder: (c, o, s) => const Icon(Icons.store, color: Colors.white)),
        ),
        title: const Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text("Satyam Nursery", style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: Colors.white)),
            Text("Wholesale & Traders", style: TextStyle(fontSize: 10, color: Colors.white70)),
          ],
        ),
        actions: [
          IconButton(
            onPressed: () {
              MyApp.themeNotifier.value = MyApp.themeNotifier.value == ThemeMode.light
                  ? ThemeMode.dark
                  : ThemeMode.light;
            },
            icon: Icon(MyApp.themeNotifier.value == ThemeMode.dark ? Icons.light_mode : Icons.dark_mode, color: Colors.white),
          ),
          const Padding(
            padding: EdgeInsets.all(10),
            child: Badge(
              label: Text("2"),
              child: Icon(Icons.notifications, color: Colors.white),
            ),
          ),
        ],
      ),

      body: pages[_selectedIndex],

      bottomNavigationBar: BottomNavigationBar(
        currentIndex: _selectedIndex,
        onTap: _onItemTapped,
        selectedItemColor: Colors.blue[900],
        unselectedItemColor: Colors.grey,
        backgroundColor: Colors.white,
        type: BottomNavigationBarType.fixed,
        elevation: 10,
        items: const [
          BottomNavigationBarItem(icon: Icon(Icons.dashboard_rounded), label: "Dashboard"),
          BottomNavigationBarItem(icon: Icon(Icons.account_balance_wallet_rounded), label: "Collections"),
          BottomNavigationBarItem(icon: Icon(Icons.people_alt_rounded), label: "Retailers"),
        ],
      ),
    );
  }

  Widget _buildHomeBody(BuildContext context) {
    final dbService = Provider.of<DatabaseService>(context);

    return SingleChildScrollView(
      child: Column(
        children: [
          // 1. DASHBOARD SUMMARY CARDS (Live Data)
          StreamBuilder<List<TransactionModel>>(
              stream: dbService.getAllTransactions(), // For Today's Collection
              builder: (context, snapshotTrans) {
                double todaysCollection = 0;
                if (snapshotTrans.hasData) {
                  final now = DateTime.now();
                  for (var t in snapshotTrans.data!) {
                    // Calculate Today's CERTIFIED Collection
                    if (t.isCredit && t.isCertified &&
                        t.date.year == now.year && t.date.month == now.month && t.date.day == now.day) {
                      todaysCollection += t.amount;
                    }
                  }
                }

                return StreamBuilder<List<RetailerModel>>(
                    stream: dbService.getRetailers(), // For Total Dues
                    builder: (context, snapshotRetail) {
                      double totalDues = 0;
                      if (snapshotRetail.hasData) {
                        for (var r in snapshotRetail.data!) {
                          // If balance is negative, it means we owe them (Credit).
                          // If balance is positive, they owe us (Debit).
                          // Usually in this app logic: +ve means "You will Get" (Red).
                          if (r.balance > 0) totalDues += r.balance;
                        }
                      }

                      return Container(
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: Colors.blue[900],
                          borderRadius: const BorderRadius.only(
                            bottomLeft: Radius.circular(24),
                            bottomRight: Radius.circular(24),
                          ),
                        ),
                        child: Row(
                          children: [
                            Expanded(
                              child: _buildSummaryCard(
                                  "Today's Collection",
                                  "₹ ${todaysCollection.toStringAsFixed(0)}",
                                  Icons.check_circle,
                                  Colors.green
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: _buildSummaryCard(
                                  "Market Dues",
                                  "₹ ${totalDues.toStringAsFixed(0)}",
                                  Icons.pending_actions,
                                  Colors.orange
                              ),
                            ),
                          ],
                        ),
                      );
                    }
                );
              }
          ),

          const SizedBox(height: 20),

          // 2. BANNERS SLIDER
          SizedBox(
            height: 160,
            child: PageView(
              onPageChanged: (value) => setState(() => bannerIndex = value),
              children: [for (String banner in banners) ItemBanner(image: banner)],
            ),
          ),
          const SizedBox(height: 8),
          // Dots Indicator
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              for (int i = 0; i < banners.length; i++)
                AnimatedContainer(
                  duration: const Duration(milliseconds: 300),
                  margin: const EdgeInsets.symmetric(horizontal: 3),
                  height: 6,
                  width: (bannerIndex == i) ? 16 : 6,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(3),
                    color: (bannerIndex == i) ? Colors.blue[900] : Colors.grey[300],
                  ),
                ),
            ],
          ),

          // 3. QUICK ACTIONS
          Padding(
            padding: const EdgeInsets.all(16.0),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceAround,
              children: [
                _buildQuickAction(Icons.person_add, "Add Retailer", Colors.purple, () {
                  setState(() => _selectedIndex = 2); // Jump to Retailer Tab
                }),
                _buildQuickAction(Icons.schedule_send, "Schedule", Colors.blue, () {
                  setState(() => _selectedIndex = 1); // Jump to Collection Tab
                }),
                _buildQuickAction(Icons.picture_as_pdf, "Reports", Colors.red, () {
                  // Placeholder for PDF
                }),
                _buildQuickAction(Icons.settings, "Settings", Colors.grey, () {}),
              ],
            ),
          ),

          const Divider(),

          // 4. RETAILERS LIST (Horizontal & Real Data)
          ListTile(
            contentPadding: const EdgeInsets.symmetric(horizontal: 20),
            title: const Text("My Retailers", style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18)),
            trailing: TextButton(
              onPressed: () => setState(() => _selectedIndex = 2), // Jump to Retailer Tab
              child: const Text("View All"),
            ),
          ),

          SizedBox(
            height: 110,
            child: StreamBuilder<List<RetailerModel>>(
              stream: dbService.getRetailers(),
              builder: (context, snapshot) {
                if (!snapshot.hasData) return const Center(child: CircularProgressIndicator());
                if (snapshot.data!.isEmpty) {
                  return Center(
                    child: TextButton.icon(
                      icon: const Icon(Icons.add),
                      label: const Text("Add your first retailer"),
                      onPressed: () => setState(() => _selectedIndex = 2),
                    ),
                  );
                }

                // Show last 10 retailers (or all if less than 10)
                final retailers = snapshot.data!;

                return ListView.builder(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  scrollDirection: Axis.horizontal,
                  itemCount: retailers.length,
                  itemBuilder: (context, index) {
                    final retailer = retailers[index];
                    return Padding(
                      padding: const EdgeInsets.only(right: 16.0),
                      child: RetailerWidget(
                        name: retailer.name,
                        imagePath: "", // We use Initial fallback
                        onTap: () {
                          // Navigate to Detail Screen
                          Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (context) => CustomerDetailScreen(retailer: retailer),
                            ),
                          );
                        },
                      ),
                    );
                  },
                );
              },
            ),
          ),

          const SizedBox(height: 80), // Bottom padding
        ],
      ),
    );
  }

  // --- HELPER WIDGETS ---

  Widget _buildSummaryCard(String title, String amount, IconData icon, Color color) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.1), blurRadius: 4, offset: const Offset(0, 2))],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, size: 16, color: color),
              const SizedBox(width: 4),
              Expanded(child: Text(title, style: const TextStyle(fontSize: 12, color: Colors.grey), overflow: TextOverflow.ellipsis)),
            ],
          ),
          const SizedBox(height: 8),
          Text(amount, style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Colors.blue[900])),
        ],
      ),
    );
  }

  Widget _buildQuickAction(IconData icon, String label, Color color, VoidCallback onTap) {
    return InkWell(
      onTap: onTap,
      child: Column(
        children: [
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: color.withOpacity(0.1),
              shape: BoxShape.circle,
            ),
            child: Icon(icon, color: color),
          ),
          const SizedBox(height: 6),
          Text(label, style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w500)),
        ],
      ),
    );
  }
}