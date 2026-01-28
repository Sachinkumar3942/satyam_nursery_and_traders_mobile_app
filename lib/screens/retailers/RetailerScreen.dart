import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:satyam_nursery_and_traders/models/retailer_model.dart';
import 'package:satyam_nursery_and_traders/services/database_service.dart';
import 'package:satyam_nursery_and_traders/screens/retailers/widgets/CustomerListTile.dart';

class RetailerScreen extends StatefulWidget {
  const RetailerScreen({super.key});

  @override
  State<RetailerScreen> createState() => _RetailerScreenState();
}

class _RetailerScreenState extends State<RetailerScreen> {
  String _searchQuery = "";

  @override
  Widget build(BuildContext context) {
    final dbService = Provider.of<DatabaseService>(context);

    return Scaffold(
      backgroundColor: Colors.grey[100],
      body: StreamBuilder<List<RetailerModel>>(
        stream: dbService.getRetailers(),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }

          if (!snapshot.hasData || snapshot.data!.isEmpty) {
            return const Center(child: Text("No retailers found. Add one!"));
          }

          List<RetailerModel> retailers = snapshot.data!;
          if (_searchQuery.isNotEmpty) {
            retailers = retailers.where((r) =>
                r.name.toLowerCase().contains(_searchQuery.toLowerCase())).toList();
          }

          double totalToGive = 0;
          double totalToGet = 0;

          for (var r in retailers) {
            if (r.balance < 0) {
              totalToGive += r.balance.abs();
            } else {
              totalToGet += r.balance;
            }
          }

          return Column(
            children: [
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
                              const Text("You will give", style: TextStyle(color: Colors.grey, fontSize: 14)),
                              const SizedBox(height: 4),
                              Text("₹ ${totalToGive.toStringAsFixed(0)}", style: const TextStyle(color: Colors.green, fontSize: 20, fontWeight: FontWeight.bold)),
                            ],
                          ),
                        ),
                        Container(height: 40, width: 1, color: Colors.grey[300]),
                        Expanded(
                          child: Column(
                            children: [
                              const Text("You will get", style: TextStyle(color: Colors.grey, fontSize: 14)),
                              const SizedBox(height: 4),
                              Text("₹ ${totalToGet.toStringAsFixed(0)}", style: const TextStyle(color: Colors.red, fontSize: 20, fontWeight: FontWeight.bold)),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.all(16.0),
                child: Card(
                  child: TextField(
                    onChanged: (val) {
                      setState(() {
                        _searchQuery = val;
                      });
                    },
                    decoration: const InputDecoration(
                      hintText: "Search Retailers",
                      prefixIcon: Icon(Icons.search, color: Colors.blue),
                      border: InputBorder.none,
                      contentPadding: EdgeInsets.symmetric(vertical: 15),
                    ),
                  ),
                ),
              ),
              Expanded(
                child: ListView.builder(
                  padding: EdgeInsets.zero,
                  itemCount: retailers.length,
                  itemBuilder: (context, index) {
                    final retailer = retailers[index];
                    return CustomerListTile(retailerModel: retailer);
                  },
                ),
              ),
            ],
          );
        },
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _showAddRetailerDialog(context, dbService),
        backgroundColor: Colors.pink[800],
        icon: const Icon(Icons.person_add, color: Colors.white),
        label: const Text("Add Retailer", style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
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
        title: const Text("Add New Retailer"),
        // --- FIX IS HERE: Wrapped Column in SingleChildScrollView ---
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                  controller: nameCtrl,
                  decoration: const InputDecoration(labelText: "Shop Name", icon: Icon(Icons.store))
              ),
              const SizedBox(height: 10),
              TextField(
                  controller: phoneCtrl,
                  decoration: const InputDecoration(labelText: "Phone Number", icon: Icon(Icons.phone)),
                  keyboardType: TextInputType.phone
              ),
              const SizedBox(height: 10),
              TextField(
                  controller: addressCtrl,
                  decoration: const InputDecoration(labelText: "Address", icon: Icon(Icons.location_on))
              ),
            ],
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text("Cancel")),
          ElevatedButton(
            onPressed: () {
              if (nameCtrl.text.isNotEmpty) {
                db.addRetailer(nameCtrl.text, phoneCtrl.text, addressCtrl.text);
                Navigator.pop(ctx);
              }
            },
            child: const Text("Save"),
          )
        ],
      ),
    );
  }
}