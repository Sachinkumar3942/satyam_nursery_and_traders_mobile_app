import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:satyam_nursery_and_traders/main.dart';
import 'package:satyam_nursery_and_traders/models/notification_model.dart';
import 'package:satyam_nursery_and_traders/models/retailer_model.dart';
import 'package:satyam_nursery_and_traders/models/transaction_model.dart';
import 'package:satyam_nursery_and_traders/screens/home/widgets/DailyCollectionScreen.dart';
import 'package:satyam_nursery_and_traders/screens/items/items_screen.dart';
import 'package:satyam_nursery_and_traders/screens/retailers/widgets/CustomerDetailScreen.dart';
import 'package:satyam_nursery_and_traders/screens/settings/invoice_settings_screen.dart';
import 'package:satyam_nursery_and_traders/services/database_service.dart';
import 'package:satyam_nursery_and_traders/services/bulk_upload_service.dart';
import 'package:satyam_nursery_and_traders/screens/collections/CollectionScreen.dart';
import 'package:satyam_nursery_and_traders/screens/retailers/RetailerScreen.dart';
import 'package:satyam_nursery_and_traders/screens/home/widgets/item_banner.dart';
import 'package:satyam_nursery_and_traders/screens/home/widgets/retailer.dart';
import 'package:satyam_nursery_and_traders/screens/notifications/NotificationScreen.dart';
import 'package:satyam_nursery_and_traders/screens/profile/ShopProfileScreen.dart';
import 'package:satyam_nursery_and_traders/screens/chatbot/ChatbotScreen.dart';
import 'package:satyam_nursery_and_traders/providers/app_mode_provider.dart';
import 'package:satyam_nursery_and_traders/providers/sos_provider.dart'; // <--- IMPORT SOS PROVIDER
import 'package:intl/intl.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  int _selectedIndex = 0;
  int bannerIndex = 0;
  final NumberFormat _currencyFormat = NumberFormat('#,##,###');

  // --- SOS SECRET TAP VARIABLES ---
  int _tapCount = 0;
  DateTime? _lastTapTime;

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

  // --- SOS TOGGLE LOGIC ---
  void _handleSecretTap() {
    final now = DateTime.now();
    // If the gap between taps is more than 500 milliseconds, reset the counter
    if (_lastTapTime == null || now.difference(_lastTapTime!).inMilliseconds > 500) {
      _tapCount = 1;
    } else {
      _tapCount++;
    }
    _lastTapTime = now;

    // Trigger SOS Mode on 5 continuous taps
    if (_tapCount >= 5) {
      _tapCount = 0; // Reset counter
      final sosProvider = Provider.of<SosProvider>(context, listen: false);
      sosProvider.toggleSosMode(); // Switch mode

      // Show invisible/discreet feedback
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            sosProvider.isSosMode ? "Privacy Mode Enabled" : "Normal Mode Restored",
            style: const TextStyle(color: Colors.white),
          ),
          backgroundColor: sosProvider.isSosMode ? Colors.red : Colors.green,
          duration: const Duration(seconds: 2),
        ),
      );
    }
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
      String result = await BulkUploadService().pickAndUploadFile(context);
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
    Navigator.push(
      context,
      MaterialPageRoute(builder: (context) => const ChatbotScreen()),
    );
  }

  @override
  Widget build(BuildContext context) {
    final appMode = Provider.of<AppModeProvider>(context);

    final List<Widget> pages = [
      _buildHomeBody(context),
      const RetailerScreen(),
      const CollectionScreen(),
      const ItemsScreen(),
    ];

    bool isDark = Theme.of(context).brightness == Brightness.dark;

    // Check SOS status to optionally change app bar color or style as a personal reminder
    bool isSos = Provider.of<SosProvider>(context).isSosMode;

    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,

      appBar: AppBar(
        // Optional: Change AppBar color slightly when in SOS mode so YOU know it's on
        backgroundColor: isSos ? Colors.red[900] : Theme.of(context).appBarTheme.backgroundColor,
        elevation: 0,
        leading: Padding(
          padding: const EdgeInsets.all(8.0),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(10),
            child: Image.asset(
              'assets/images/ledgorax.png',
              fit: BoxFit.cover,
              errorBuilder: (c, o, s) => const Icon(Icons.store, color: Colors.white),
            ),
          ),
        ),
        // --- WRAPPED TITLE WITH GESTURE DETECTOR FOR 5 TAPS ---
        title: GestureDetector(
          onTap: _handleSecretTap,
          behavior: HitTestBehavior.opaque, // Ensures the entire area is tappable
          child: StreamBuilder<DocumentSnapshot>(
            stream: Provider.of<DatabaseService>(context, listen: false).getShopProfile(),
            builder: (context, snapshot) {
              String displayName = "Ledgorax";
              if (snapshot.hasData && snapshot.data!.exists && snapshot.data!.data() != null) {
                final data = snapshot.data!.data() as Map<String, dynamic>;
                if (data['ownerName'] != null && data['ownerName'].toString().trim().isNotEmpty) {
                  displayName = data['ownerName'];
                }
              }
              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(displayName, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: Colors.white)),
                  Text(appMode.isWholesale ? "Wholesale Mode" : "Retail Mode", style: const TextStyle(fontSize: 10, color: Colors.white70))
                ],
              );
            },
          ),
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
        child: ListView(
          padding: EdgeInsets.zero,
          children: [
            // Drawer Header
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
                    decoration: BoxDecoration(color: isDark ? Colors.grey[900] : (isSos ? Colors.red[900] : Colors.blue[900])),
                    padding: const EdgeInsets.all(20),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: Row(
                            children: [
                              Container(
                                width: 50, height: 50,
                                decoration: const BoxDecoration(shape: BoxShape.circle, color: Colors.white, image: DecorationImage(image: AssetImage('assets/images/ledgorax.png'), fit: BoxFit.contain)),
                              ),
                              const SizedBox(width: 15),
                              const Text("Ledgorax", style: TextStyle(color: Colors.white, fontSize: 22, fontWeight: FontWeight.bold)),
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

            // WHOLESALE / RETAIL TOGGLE
            Consumer<AppModeProvider>(
              builder: (context, mode, child) {
                return Container(
                  color: mode.isWholesale ? Colors.blue.withOpacity(0.1) : Colors.green.withOpacity(0.1),
                  child: SwitchListTile(
                    title: Text(mode.isWholesale ? "Wholesale Mode" : "Retail Mode", style: TextStyle(fontWeight: FontWeight.bold, color: mode.isWholesale ? Colors.blue[900] : Colors.green[900])),
                    subtitle: Text(mode.isWholesale ? "Managing Retailers" : "Managing Customers"),
                    secondary: Icon(mode.isWholesale ? Icons.domain : Icons.store, color: mode.isWholesale ? Colors.blue : Colors.green),
                    value: mode.isWholesale,
                    activeColor: Colors.blue[900],
                    inactiveThumbColor: Colors.green,
                    inactiveTrackColor: Colors.green[200],
                    onChanged: (val) {
                      mode.toggleMode(val);
                      Navigator.pop(context);
                      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text("Switched to ${val ? 'Wholesale' : 'Retail'} Database")));
                    },
                  ),
                );
              },
            ),
            const Divider(),

            ListTile(leading: const Icon(Icons.person), title: const Text("My Profile"), onTap: () { Navigator.pop(context); Navigator.push(context, MaterialPageRoute(builder: (context) => const ShopProfileScreen())); }),
            ListTile(leading: const Icon(Icons.upload_file), title: const Text("Import CSV/PDF"), onTap: _handleImport),

            // Migration
            ListTile(
              leading: const Icon(Icons.build, color: Colors.orange),
              title: const Text("Fix Old Data (Migration)", style: TextStyle(color: Colors.orange)),
              onTap: () async {
                Navigator.pop(context);
                ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text("Fixing old data... please wait")));
                await Provider.of<DatabaseService>(context, listen: false).runMigration();
                if (context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text("Data Fixed! Refreshing...")));
                }
              },
            ),
            ListTile(
                leading: const Icon(Icons.receipt_long, color: Colors.deepPurple),
                title: const Text("Invoice Settings"),
                onTap: () {
                  Navigator.pop(context);
                  Navigator.push(context, MaterialPageRoute(builder: (context) => const InvoiceSettingsScreen()));
                }
            ),
            ListTile(
              leading: const Icon(Icons.document_scanner, color: Colors.blue),
              title: const Text('Daily Collection Scanner'),
              onTap: () {
                Navigator.pop(context); // Close the drawer
                Navigator.push(
                  context,
                  MaterialPageRoute(builder: (context) => const DailyCollectionScreen()),
                );
              },
            ),
            const Divider(),
            ListTile(leading: const Icon(Icons.logout, color: Colors.red), title: const Text("Logout", style: TextStyle(color: Colors.red)), onTap: _handleLogout),
          ],
        ),
      ),

      body: pages[_selectedIndex],

      bottomNavigationBar: BottomNavigationBar(
        currentIndex: _selectedIndex,
        onTap: _onItemTapped,
        selectedItemColor: isSos ? Colors.red : Theme.of(context).bottomNavigationBarTheme.selectedItemColor,
        unselectedItemColor: Colors.grey,
        backgroundColor: Theme.of(context).bottomNavigationBarTheme.backgroundColor,
        type: BottomNavigationBarType.fixed,
        elevation: 10,
        items: [
          const BottomNavigationBarItem(icon: Icon(Icons.dashboard_rounded), label: "Dashboard"),
          BottomNavigationBarItem(icon: const Icon(Icons.people_alt_rounded), label: "${appMode.entityName}s"),
          const BottomNavigationBarItem(icon: Icon(Icons.account_balance_wallet_rounded), label: "Collections"),
          const BottomNavigationBarItem(icon: Icon(Icons.inventory), label: "Items"),
        ],
      ),
    );
  }

  Widget _buildHomeBody(BuildContext context) {
    final dbService = Provider.of<DatabaseService>(context);
    final appMode = Provider.of<AppModeProvider>(context);
    bool isDark = Theme.of(context).brightness == Brightness.dark;
    bool isSos = Provider.of<SosProvider>(context).isSosMode;

    return SingleChildScrollView(
      child: Column(
        children: [
          StreamBuilder<List<TransactionModel>>(
              stream: dbService.getTodaysTransactions(),
              builder: (context, snapshotTrans) {
                double todaysCollection = 0;
                if (snapshotTrans.hasData) {
                  final now = DateTime.now();
                  for (var t in snapshotTrans.data!) {
                    if (t.isCredit && t.date.year == now.year && t.date.month == now.month && t.date.day == now.day) {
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
                            color: isSos ? Colors.red[900] : Theme.of(context).appBarTheme.backgroundColor,
                            borderRadius: const BorderRadius.only(bottomLeft: Radius.circular(24), bottomRight: Radius.circular(24))
                        ),
                        child: Row(
                          children: [
                            Expanded(child: _buildSummaryCard("Today's Collection", "₹ ${_currencyFormat.format(todaysCollection)}", Icons.check_circle, Colors.green)),
                            const SizedBox(width: 12),
                            Expanded(child: _buildSummaryCard("${appMode.entityName} Dues", "₹ ${_currencyFormat.format(totalDues)}", Icons.pending_actions, Colors.orange)),
                          ],
                        ),
                      );
                    }
                );
              }
          ),

          const SizedBox(height: 20),
          SizedBox(height: 160, child: PageView(onPageChanged: (value) => setState(() => bannerIndex = value), children: [for (String banner in banners) ItemBanner(image: banner)])),
          const SizedBox(height: 8),
          Row(mainAxisAlignment: MainAxisAlignment.center, children: [for (int i = 0; i < banners.length; i++) AnimatedContainer(duration: const Duration(milliseconds: 300), margin: const EdgeInsets.symmetric(horizontal: 3), height: 6, width: (bannerIndex == i) ? 16 : 6, decoration: BoxDecoration(borderRadius: BorderRadius.circular(3), color: (bannerIndex == i) ? (isDark ? Colors.blueAccent : Colors.blue[900]) : Colors.grey[300]))]),

          Padding(
            padding: const EdgeInsets.all(16.0),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceAround,
              children: [
                _buildQuickAction(Icons.person_add, "Add ${appMode.entityName}", Colors.purple, () => setState(() => _selectedIndex = 3)), // Fixed index to Retailers tab
                _buildQuickAction(Icons.schedule_send, "Schedule", Colors.blue, () => setState(() => _selectedIndex = 1)),
                _buildQuickAction(Icons.chat_bubble, "Help", Colors.blueGrey, _openChatbot),
              ],
            ),
          ),

          const Divider(),
          ListTile(contentPadding: const EdgeInsets.symmetric(horizontal: 20), title: Text("My ${appMode.entityName}s", style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18, color: isDark ? Colors.white : Colors.black87)), trailing: TextButton(onPressed: () => setState(() => _selectedIndex = 3), child: const Text("View All"))),

          SizedBox(
            height: 110,
            child: StreamBuilder<List<RetailerModel>>(
              stream: dbService.getRetailers(),
              builder: (context, snapshot) {
                if (!snapshot.hasData) return const Center(child: CircularProgressIndicator());
                if (snapshot.data!.isEmpty) return Center(child: Text("No ${appMode.entityName.toLowerCase()}s yet."));
                final retailers = List<RetailerModel>.from(snapshot.data!);
                retailers.sort((a, b) {
                  DateTime dateA = a.updatedAt ?? a.lastTransactionDate ?? DateTime(2000);
                  DateTime dateB = b.updatedAt ?? b.lastTransactionDate ?? DateTime(2000);
                  return dateB.compareTo(dateA);
                });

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
      decoration: BoxDecoration(color: Theme.of(context).cardColor, borderRadius: BorderRadius.circular(12), boxShadow: [BoxShadow(color: Colors.black.withOpacity(isDark ? 0.3 : 0.1), blurRadius: 4, offset: const Offset(0, 2))]),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Row(children: [Icon(icon, size: 16, color: iconColor), const SizedBox(width: 4), Expanded(child: Text(title, style: TextStyle(fontSize: 12, color: isDark ? Colors.white70 : Colors.grey), overflow: TextOverflow.ellipsis))]), const SizedBox(height: 8), Text(amount, style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: isDark ? Colors.blueAccent : Colors.blue[900]))]),
    );
  }

  Widget _buildQuickAction(IconData icon, String label, Color color, VoidCallback onTap) {
    bool isDark = Theme.of(context).brightness == Brightness.dark;
    return InkWell(
      onTap: onTap,
      child: Column(children: [Container(padding: const EdgeInsets.all(12), decoration: BoxDecoration(color: color.withOpacity(isDark ? 0.2 : 0.1), shape: BoxShape.circle), child: Icon(icon, color: isDark ? color.withOpacity(0.9) : color)), const SizedBox(height: 6), Text(label, style: TextStyle(fontSize: 11, fontWeight: FontWeight.w500, color: isDark ? Colors.white70 : Colors.black87))]),
    );
  }
}