import "package:flutter/material.dart";
import "package:satyam_nursery_and_traders/screens/collections/CollectionScreen.dart";
import "package:satyam_nursery_and_traders/screens/home/widgets/item_banner.dart";
import "package:satyam_nursery_and_traders/screens/home/widgets/retailer.dart";
import "package:satyam_nursery_and_traders/main.dart";
import "package:satyam_nursery_and_traders/screens/retailers/RetailerScreen.dart";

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
    final List<Widget> pages = [
      _buildHomeBody(),
      const CollectionScreen(),
      const RetailerScreen(),
    ];

    return Scaffold(
      appBar: AppBar(
        backgroundColor: Colors.grey,
        leading: Padding(
          padding: const EdgeInsets.all(10),
          child: Image.asset('assets/images/logosnt.png'),
        ),
        title: const Text(
          "Satyam Nursery Wholesale",
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.bold,
            color: Colors.white,
          ),
        ),
        actions: [
          IconButton(
            onPressed: () {
              MyApp.themeNotifier.value =
              MyApp.themeNotifier.value == ThemeMode.light
                  ? ThemeMode.dark
                  : ThemeMode.light;
            },
            icon: Icon(
              MyApp.themeNotifier.value == ThemeMode.dark
                  ? Icons.light_mode
                  : Icons.dark_mode,
              color: Colors.white,
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(10),
            child: Badge(
              child: const Icon(Icons.notifications, color: Colors.white),
              textColor: Colors.white,
            ),
          ),
        ],
      ),

      body: pages[_selectedIndex],

      bottomNavigationBar: BottomNavigationBar(
        currentIndex: _selectedIndex,
        onTap: _onItemTapped,
        selectedItemColor: Colors.indigo,
        unselectedItemColor: Colors.grey,
        type: BottomNavigationBarType.fixed,
        items: const [
          BottomNavigationBarItem(
            icon: Icon(Icons.home),
            label: "Home",
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.attach_money),
            label: "Collection",
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.store),
            label: "Retailer",
          ),
        ],
      ),
    );
  }

  Widget _buildHomeBody() {
    return ListView(
      children: [
        Card(
          margin: const EdgeInsets.all(10),
          child: const TextField(
            decoration: InputDecoration(
              hintText: "Search",
              prefixIcon: Icon(Icons.search),
              suffixIcon: Icon(Icons.filter_list),
              border: InputBorder.none,
            ),
          ),
        ),

        SizedBox(
          height: 200,
          child: PageView(
            onPageChanged: (value) {
              setState(() {
                bannerIndex = value;
              });
            },
            children: [
              for (String banner in banners) ItemBanner(image: banner),
            ],
          ),
        ),

        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            for (int i = 0; i < banners.length; i++)
              Container(
                margin: const EdgeInsets.symmetric(horizontal: 2.5),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 300),
                  height: (bannerIndex == i) ? 12 : 10,
                  width: (bannerIndex == i) ? 12 : 10,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: (bannerIndex == i) ? Colors.black : Colors.grey,
                  ),
                ),
              ),
          ],
        ),

        ListTile(
          title: const Text("Retailers"),
          trailing: const Text(
            "Show All",
            style: TextStyle(fontWeight: FontWeight.bold, color: Colors.blue),
          ),
        ),
        SizedBox(
          height: 120,
          child: ListView(
            padding: const EdgeInsets.all(10),
            scrollDirection: Axis.horizontal,
            children: [
              for (int i = 0; i < 10; i++)
                Padding(
                  padding: const EdgeInsets.only(right: 15.0),
                  child: Retailer(
                    name: "Om Traders",
                    imagePath: "assets/images/sachin.png",
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }
}