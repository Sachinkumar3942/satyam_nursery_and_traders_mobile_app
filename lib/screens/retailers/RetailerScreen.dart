import 'package:flutter/material.dart';
import 'package:satyam_nursery_and_traders/screens/retailers/widgets/CustomerListTile.dart';

class RetailerScreen extends StatefulWidget {
  const RetailerScreen({super.key});

  @override
  State<RetailerScreen> createState() => _RetailerScreenState();
}

class _RetailerScreenState extends State<RetailerScreen> {
  String amountGive="",amountRecieve="";
  double amountToGive=0, amountToRecieve=0;
  List<String> name = [
    "Anand Traders",
    "Anand Brothers",
    "Anand Nursery",
    "Sachin Brothers",
    "Sachin Nursery",
    "Sachin Nursery & Traders",
    "Jay shree ram traders",
    "Sachin Cement bhandar",
    "Sachin Trade",
    "Satyam nursing",
    "Satyam traders",
    "Dinesh store",
    "savita traders",
    "Dinesh lal traders",
    "Suresh trading",
  ];
  List<String> imagePath = [
    "assets/images/sachin.png",
    "assets/images/sachin.png",
    "assets/images/sachin.png",
    "assets/images/sachin.png",
    "assets/images/sachin.png",
    "assets/images/sachin.png",
    "assets/images/sachin.png",
    "assets/images/sachin.png",
    "assets/images/sachin.png",
    "assets/images/sachin.png",
    "assets/images/sachin.png",
    "assets/images/sachin.png",
    "assets/images/sachin.png",
    "assets/images/sachin.png",
    "assets/images/sachin.png",
  ];
  List<double> amount = [
    -456,
    150,
    45689,
    15478,
    46541,
    154651,
    4641354,
    45,
    15754,
    4156,
    4315,
    464,
    565487,
    687651,
    -4578,
  ];
  @override
  void initState() {
    super.initState();
    for (double val in amount) {
      if (val < 0.0) {
        amountToGive += val;
      } else {
        amountToRecieve += val;
      }
    }
    amountToGive*=-1;
    amountGive=amountToGive.toString();
    amountRecieve=amountToRecieve.toString();
    print(amountGive);
  }
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.grey[100],
      body: ListView(
        children: [
          Container(
            color: Colors.blue[900], // Blue background behind the top card
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 20),
            child: Card(
              elevation: 4,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
              child: Column(
                children: [
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 20.0),
                    child: Row(
                      children: [
                        Expanded(
                          child: Column(
                            children:  [
                              Text(
                                "You will give",
                                style: TextStyle(
                                  color: Colors.grey,
                                  fontSize: 14,
                                ),
                              ),
                              SizedBox(height: 4),
                              Text(
                                amountGive,
                                style: TextStyle(
                                  color: Colors.green, // Green color per image
                                  fontSize: 20,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ],
                          ),
                        ),
                        Container(
                          height: 40,
                          width: 1,
                          color: Colors.grey[300],
                        ),
                        Expanded(
                          child: Column(
                            children: [
                              Text(
                                "You will get",
                                style: TextStyle(
                                  color: Colors.grey,
                                  fontSize: 14,
                                ),
                              ),
                              SizedBox(height: 4),
                              Text(
                                amountRecieve,
                                style: TextStyle(
                                  color: Colors.red, // Red color per image
                                  fontSize: 20,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),

                  const Divider(height: 1, thickness: 1),

                  InkWell(
                    onTap: () {
                      // Add view reports logic here
                    },
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 12.0),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: const [
                          Icon(
                            Icons.picture_as_pdf,
                            color: Colors.indigo,
                            size: 20,
                          ),
                          SizedBox(width: 8),
                          Text(
                            "View Reports",
                            style: TextStyle(
                              color: Colors.indigo,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          Icon(
                            Icons.chevron_right,
                            color: Colors.grey,
                            size: 18,
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),

          const SizedBox(height: 10),

          Card(
            margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(8),
            ),
            child: const TextField(
              decoration: InputDecoration(
                hintText: "Search Retailers",
                prefixIcon: Icon(Icons.search, color: Colors.blue),
                suffixIcon: Icon(Icons.filter_list, color: Colors.blue),
                border: InputBorder.none,
                contentPadding: EdgeInsets.symmetric(vertical: 15),
              ),
            ),
          ),
          for(int i=0;i<name.length;i++)
            CustomerListTile(name: name[i], imagePath: imagePath[i], amount: amount[i].toString())
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () {},
        backgroundColor: Colors.pink[800],
        icon: const Icon(Icons.person_add, color: Colors.white),
        label: const Text(
          "Add Retailers",
          style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
        ),
      ),
    );
  }
}
