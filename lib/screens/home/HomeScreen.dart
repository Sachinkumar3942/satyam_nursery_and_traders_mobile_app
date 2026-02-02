import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:satyam_nursery_and_traders/main.dart';
import 'package:satyam_nursery_and_traders/models/notification_model.dart';
import 'package:satyam_nursery_and_traders/models/retailer_model.dart';
import 'package:satyam_nursery_and_traders/models/transaction_model.dart';
import 'package:satyam_nursery_and_traders/screens/retailers/widgets/CustomerDetailScreen.dart';
import 'package:satyam_nursery_and_traders/services/database_service.dart';
import 'package:satyam_nursery_and_traders/services/bulk_upload_service.dart';
import 'package:satyam_nursery_and_traders/screens/collections/CollectionScreen.dart';
import 'package:satyam_nursery_and_traders/screens/retailers/RetailerScreen.dart';
import 'package:satyam_nursery_and_traders/screens/home/widgets/item_banner.dart';
import 'package:satyam_nursery_and_traders/screens/home/widgets/retailer.dart';
import 'package:satyam_nursery_and_traders/screens/notifications/NotificationScreen.dart';
import 'package:satyam_nursery_and_traders/screens/profile/ShopProfileScreen.dart';
import 'package:satyam_nursery_and_traders/screens/chatbot/ChatbotScreen.dart';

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

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      Provider.of<DatabaseService>(context, listen: false).checkInactiveRetailers();
    });
  }

  void _onItemTapped(int index) {
    setState(() {
      _selectedIndex = index;
    });
  }

  void _handleLogout() {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text("Logout"),
        content: const Text("Are you sure you want to log out?"),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text("Cancel")),
          TextButton(
            onPressed: () async {
              Navigator.pop(ctx);
              await FirebaseAuth.instance.signOut();
            },
            child: const Text("Logout", style: TextStyle(color: Colors.red)),
          ),
        ],
      ),
    );
  }

  void _handleImport() async {
    Navigator.pop(context);
    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text("Opening File Picker..."), duration: Duration(seconds: 1)));

    try {
      String result = await BulkUploadService().pickAndUploadFile();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text(result),
          backgroundColor: result.contains("Success") ? Colors.green : Colors.red,
        ));
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text("Error: $e"), backgroundColor: Colors.red));
      }
    }
  }

  void _openChatbot() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => const FractionallySizedBox(
        heightFactor: 0.75,
        child: ChatbotScreen(),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final List<Widget> pages = [
      _buildHomeBody(context),
      const CollectionScreen(),
      const RetailerScreen(),
    ];

    bool isDark = Theme.of(context).brightness == Brightness.dark;

    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,

      appBar: AppBar(
        backgroundColor: Theme.of(context).appBarTheme.backgroundColor,
        elevation: 0,
        leading: Padding(
          padding: const EdgeInsets.all(8.0),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(10),
            child: Image.asset(
              'assets/images/logoSmart-Bahi.png',
              fit: BoxFit.cover,
              errorBuilder: (c, o, s) => const Icon(Icons.store, color: Colors.white),
            ),
          ),
        ),
        title: StreamBuilder<DocumentSnapshot>(
          stream: Provider.of<DatabaseService>(context, listen: false).getShopProfile(),
          builder: (context, snapshot) {
            String displayName = "Smart-Bahi";

            if (snapshot.hasData && snapshot.data!.exists && snapshot.data!.data() != null) {
              final data = snapshot.data!.data() as Map<String, dynamic>;
              if (data['ownerName'] != null && data['ownerName'].toString().trim().isNotEmpty) {
                displayName = data['ownerName'];
              }
            }

            return Text(
              displayName,
              style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: Colors.white),
            );
          },
        ),
        actions: [
          IconButton(
            onPressed: () {
              MyApp.themeNotifier.value = MyApp.themeNotifier.value == ThemeMode.light
                  ? ThemeMode.dark
                  : ThemeMode.light;
            },
            icon: Icon(
                MyApp.themeNotifier.value == ThemeMode.dark ? Icons.light_mode : Icons.dark_mode,
                color: Colors.white
            ),
          ),
          StreamBuilder<List<NotificationModel>>(
              stream: Provider.of<DatabaseService>(context).getNotifications(),
              builder: (context, snapshot) {
                int unreadCount = 0;
                if (snapshot.hasData) {
                  unreadCount = snapshot.data!.where((n) => !n.isRead).length;
                }
                return IconButton(
                  onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (context) => const NotificationScreen())),
                  icon: Badge(
                    label: Text(unreadCount.toString()),
                    isLabelVisible: unreadCount > 0,
                    child: const Icon(Icons.notifications, color: Colors.white),
                  ),
                );
              }
          ),
          Builder(
            builder: (context) => IconButton(
              icon: const Icon(Icons.menu, color: Colors.white),
              onPressed: () => Scaffold.of(context).openEndDrawer(),
            ),
          ),
          const SizedBox(width: 5),
        ],
      ),

      endDrawer: Drawer(
        child: Column(
          children: [
            StreamBuilder<DocumentSnapshot>(
                stream: Provider.of<DatabaseService>(context, listen: false).getShopProfile(),
                builder: (context, snapshot) {
                  String shopName = "Satyam Nursery";
                  String shopPhone = "Owner";

                  if (snapshot.hasData && snapshot.data!.exists && snapshot.data!.data() != null) {
                    final data = snapshot.data!.data() as Map<String, dynamic>;
                    if (data['ownerName'] != null && data['ownerName'].toString().trim().isNotEmpty) shopName = data['ownerName'];
                    if (data['shopPhone'] != null && data['shopPhone'].toString().trim().isNotEmpty) shopPhone = data['shopPhone'];
                  }

                  return DrawerHeader(
                    decoration: BoxDecoration(
                      color: isDark ? Colors.grey[900] : Colors.blue[900],
                    ),
                    padding: const EdgeInsets.all(20),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: Row(
                            children: [
                              Container(
                                width: 50, height: 50,
                                decoration: const BoxDecoration(
                                  shape: BoxShape.circle,
                                  color: Colors.white,
                                  image: DecorationImage(image: AssetImage('assets/images/logoSmart-Bahi.png'), fit: BoxFit.contain),
                                ),
                              ),
                              const SizedBox(width: 15),
                              const Text("Smart-Bahi", style: TextStyle(color: Colors.white, fontSize: 22, fontWeight: FontWeight.bold)),
                            ],
                          ),
                        ),
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(shopName, style: const TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.w600), maxLines: 1, overflow: TextOverflow.ellipsis),
                            Text(shopPhone, style: const TextStyle(color: Colors.white70, fontSize: 14)),
                          ],
                        ),
                      ],
                    ),
                  );
                }
            ),
            ListTile(
              leading: const Icon(Icons.person),
              title: const Text("My Profile"),
              onTap: () {
                Navigator.pop(context);
                Navigator.push(context, MaterialPageRoute(builder: (context) => const ShopProfileScreen()));
              },
            ),
            ListTile(
              leading: const Icon(Icons.upload_file),
              title: const Text("Import CSV/PDF"),
              onTap: _handleImport,
            ),
            const Divider(),
            ListTile(
              leading: const Icon(Icons.logout, color: Colors.red),
              title: const Text("Logout", style: TextStyle(color: Colors.red)),
              onTap: _handleLogout,
            ),
          ],
        ),
      ),

      body: pages[_selectedIndex],

      // --- FLOATING ACTION BUTTON ---
      // Removed the Chat FAB. Now only shows "Add Customer" on Retailer Tab.
      floatingActionButton: _selectedIndex == 2
          ? FloatingActionButton.extended(
        backgroundColor: Colors.red[800],
        icon: const Icon(Icons.person_add, color: Colors.white),
        label: const Text("ADD CUSTOMER", style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
        onPressed: () => _showAddRetailerDialog(context, Provider.of<DatabaseService>(context, listen: false)),
      )
          : null, // Hidden on Dashboard

      bottomNavigationBar: BottomNavigationBar(
        currentIndex: _selectedIndex,
        onTap: _onItemTapped,
        selectedItemColor: Theme.of(context).bottomNavigationBarTheme.selectedItemColor,
        unselectedItemColor: Colors.grey,
        backgroundColor: Theme.of(context).bottomNavigationBarTheme.backgroundColor,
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
    bool isDark = Theme.of(context).brightness == Brightness.dark;

    return SingleChildScrollView(
      child: Column(
        children: [
          StreamBuilder<List<TransactionModel>>(
              stream: dbService.getAllTransactions(),
              builder: (context, snapshotTrans) {
                double todaysCollection = 0;
                if (snapshotTrans.hasData) {
                  final now = DateTime.now();
                  for (var t in snapshotTrans.data!) {
                    if (t.isCredit && t.isCertified &&
                        t.date.year == now.year && t.date.month == now.month && t.date.day == now.day) {
                      todaysCollection += t.amount;
                    }
                  }
                }

                return StreamBuilder<List<RetailerModel>>(
                    stream: dbService.getRetailers(),
                    builder: (context, snapshotRetail) {
                      double totalDues = 0;
                      if (snapshotRetail.hasData) {
                        for (var r in snapshotRetail.data!) {
                          if (r.balance > 0) totalDues += r.balance;
                        }
                      }

                      return Container(
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: Theme.of(context).appBarTheme.backgroundColor,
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

          SizedBox(
            height: 160,
            child: PageView(
              onPageChanged: (value) => setState(() => bannerIndex = value),
              children: [for (String banner in banners) ItemBanner(image: banner)],
            ),
          ),
          const SizedBox(height: 8),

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
                    color: (bannerIndex == i)
                        ? (isDark ? Colors.blueAccent : Colors.blue[900])
                        : Colors.grey[300],
                  ),
                ),
            ],
          ),

          // --- QUICK ACTIONS ---
          Padding(
            padding: const EdgeInsets.all(16.0),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceAround,
              children: [
                _buildQuickAction(Icons.person_add, "Add Retailer", Colors.purple, () => setState(() => _selectedIndex = 2)),
                _buildQuickAction(Icons.schedule_send, "Schedule", Colors.blue, () => setState(() => _selectedIndex = 1)),
                // UPDATED "HELP" BUTTON INSTEAD OF REPORTS
                _buildQuickAction(Icons.chat_bubble, "Help", Colors.blueGrey, _openChatbot),
              ],
            ),
          ),

          const Divider(),

          ListTile(
            contentPadding: const EdgeInsets.symmetric(horizontal: 20),
            title: Text("My Retailers",
                style: TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 18,
                    color: isDark ? Colors.white : Colors.black87
                )
            ),
            trailing: TextButton(
              onPressed: () => setState(() => _selectedIndex = 2),
              child: const Text("View All"),
            ),
          ),

          SizedBox(
            height: 110,
            child: StreamBuilder<List<RetailerModel>>(
              stream: dbService.getRetailers(),
              builder: (context, snapshot) {
                if (!snapshot.hasData) return const Center(child: CircularProgressIndicator());
                if (snapshot.data!.isEmpty) return const Center(child: Text("No retailers yet."));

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
                        imagePath: "",
                        onTap: () {
                          Navigator.push(context, MaterialPageRoute(builder: (context) => CustomerDetailScreen(retailer: retailer)));
                        },
                      ),
                    );
                  },
                );
              },
            ),
          ),
          const SizedBox(height: 80),
        ],
      ),
    );
  }

  Widget _buildSummaryCard(String title, String amount, IconData icon, Color iconColor) {
    bool isDark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Theme.of(context).cardColor,
        borderRadius: BorderRadius.circular(12),
        boxShadow: [
          BoxShadow(
              color: Colors.black.withOpacity(isDark ? 0.3 : 0.1),
              blurRadius: 4,
              offset: const Offset(0, 2)
          )
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, size: 16, color: iconColor),
              const SizedBox(width: 4),
              Expanded(
                  child: Text(title,
                      style: TextStyle(fontSize: 12, color: isDark ? Colors.white70 : Colors.grey),
                      overflow: TextOverflow.ellipsis
                  )
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(amount,
              style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                  color: isDark ? Colors.blueAccent : Colors.blue[900]
              )
          ),
        ],
      ),
    );
  }

  Widget _buildQuickAction(IconData icon, String label, Color color, VoidCallback onTap) {
    bool isDark = Theme.of(context).brightness == Brightness.dark;
    return InkWell(
      onTap: onTap,
      child: Column(
        children: [
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: color.withOpacity(isDark ? 0.2 : 0.1),
              shape: BoxShape.circle,
            ),
            child: Icon(icon, color: isDark ? color.withOpacity(0.9) : color),
          ),
          const SizedBox(height: 6),
          Text(label, style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w500,
              color: isDark ? Colors.white70 : Colors.black87
          )),
        ],
      ),
    );
  }

  void _showAddRetailerDialog(BuildContext context, DatabaseService db) {
    final nameCtrl = TextEditingController();
    final phoneCtrl = TextEditingController();
    final addressCtrl = TextEditingController();

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text("Add New Customer"),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(controller: nameCtrl, decoration: const InputDecoration(labelText: "Name", icon: Icon(Icons.person))),
            TextField(controller: phoneCtrl, keyboardType: TextInputType.phone, decoration: const InputDecoration(labelText: "Phone Number", icon: Icon(Icons.phone))),
            TextField(controller: addressCtrl, decoration: const InputDecoration(labelText: "Address", icon: Icon(Icons.location_on))),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text("Cancel")),
          ElevatedButton(
            onPressed: () {
              if (nameCtrl.text.isNotEmpty && phoneCtrl.text.isNotEmpty) {
                db.addRetailer(nameCtrl.text, phoneCtrl.text, addressCtrl.text);
                Navigator.pop(ctx);
                ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text("Customer Added!")));
              }
            },
            child: const Text("Save"),
          ),
        ],
      ),
    );
  }
}