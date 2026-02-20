import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:satyam_nursery_and_traders/models/item_model.dart';
import 'package:satyam_nursery_and_traders/services/database_service.dart';

class ItemsScreen extends StatefulWidget {
  const ItemsScreen({super.key});

  @override
  State<ItemsScreen> createState() => _ItemsScreenState();
}

class _ItemsScreenState extends State<ItemsScreen> {

  void _showAddItemDialog(BuildContext context, [ItemModel? item]) {
    final nameCtrl = TextEditingController(text: item?.name ?? '');
    final salesCtrl = TextEditingController(text: item?.salesPrice.toString() ?? '');
    final purchaseCtrl = TextEditingController(text: item?.purchasePrice.toString() ?? '');
    final stockCtrl = TextEditingController(text: item?.stockQuantity.toString() ?? '0');
    final unitCtrl = TextEditingController(text: item?.unit ?? 'PCS');

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(item == null ? "Add New Item" : "Edit Item"),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(controller: nameCtrl, decoration: const InputDecoration(labelText: "Item Name", border: OutlineInputBorder())),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(child: TextField(controller: salesCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: "Sale Price", border: OutlineInputBorder()))),
                  const SizedBox(width: 10),
                  Expanded(child: TextField(controller: purchaseCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: "Purchase Price", border: OutlineInputBorder()))),
                ],
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(child: TextField(controller: stockCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: "Opening Stock", border: OutlineInputBorder()))),
                  const SizedBox(width: 10),
                  Expanded(child: TextField(controller: unitCtrl, decoration: const InputDecoration(labelText: "Unit (e.g. PCS)", border: OutlineInputBorder()))),
                ],
              ),
            ],
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text("Cancel")),
          ElevatedButton(
            onPressed: () async {
              if (nameCtrl.text.isNotEmpty) {
                final db = Provider.of<DatabaseService>(context, listen: false);
                double sales = double.tryParse(salesCtrl.text) ?? 0;
                double purchase = double.tryParse(purchaseCtrl.text) ?? 0;
                double stock = double.tryParse(stockCtrl.text) ?? 0;

                if (item == null) {
                  // Add New
                  await db.addItem(
                      name: nameCtrl.text,
                      salesPrice: sales,
                      purchasePrice: purchase,
                      stock: stock,
                      unit: unitCtrl.text
                  );
                } else {
                  // Edit Existing
                  await db.updateItem(item.id, {
                    'name': nameCtrl.text,
                    'salesPrice': sales,
                    'purchasePrice': purchase,
                    'stockQuantity': stock,
                    'unit': unitCtrl.text
                  });
                }
                if (mounted) Navigator.pop(ctx);
              }
            },
            child: const Text("Save"),
          )
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final dbService = Provider.of<DatabaseService>(context, listen: false);

    return Scaffold(
      backgroundColor: Colors.grey[100],
      appBar: AppBar(
        title: const Text("Items Inventory"),
        backgroundColor: Colors.blue[900],
        foregroundColor: Colors.white,
      ),
      body: StreamBuilder<List<ItemModel>>(
        stream: dbService.getItems(),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) return const Center(child: CircularProgressIndicator());
          if (!snapshot.hasData || snapshot.data!.isEmpty) return const Center(child: Text("No items found. Add one!"));

          final items = snapshot.data!;

          return ListView.builder(
            padding: const EdgeInsets.all(12),
            itemCount: items.length,
            itemBuilder: (context, index) {
              final item = items[index];
              return Card(
                elevation: 2,
                margin: const EdgeInsets.only(bottom: 12),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Row(
                    children: [
                      // Avatar
                      Container(
                        width: 50, height: 50,
                        decoration: BoxDecoration(color: Colors.blue[50], borderRadius: BorderRadius.circular(8)),
                        child: Center(child: Text(item.name.isNotEmpty ? item.name[0].toUpperCase() : "?", style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: Colors.blue[900]))),
                      ),
                      const SizedBox(width: 12),

                      // Details
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(item.name, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                            const SizedBox(height: 6),
                            Row(
                              children: [
                                Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                                  const Text("Sales Price", style: TextStyle(fontSize: 10, color: Colors.grey)),
                                  Text("₹ ${item.salesPrice.toStringAsFixed(0)}", style: const TextStyle(fontWeight: FontWeight.bold)),
                                ]),
                                const SizedBox(width: 20),
                                Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                                  const Text("Purchase Price", style: TextStyle(fontSize: 10, color: Colors.grey)),
                                  Text("₹ ${item.purchasePrice.toStringAsFixed(0)}", style: const TextStyle(fontWeight: FontWeight.bold)),
                                ]),
                              ],
                            )
                          ],
                        ),
                      ),

                      // Stock
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          Text(item.stockQuantity.toString(), style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18, color: Colors.blue[900])),
                          Text(item.unit, style: const TextStyle(fontSize: 10, color: Colors.grey)),
                          IconButton(
                            icon: const Icon(Icons.edit, size: 18, color: Colors.grey),
                            onPressed: () => _showAddItemDialog(context, item),
                          )
                        ],
                      )
                    ],
                  ),
                ),
              );
            },
          );
        },
      ),
      floatingActionButtonLocation: FloatingActionButtonLocation.centerFloat,
      floatingActionButton: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        width: double.infinity,
        child: ElevatedButton.icon(
          style: ElevatedButton.styleFrom(
            backgroundColor: Colors.blue[900],
            padding: const EdgeInsets.symmetric(vertical: 16),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(30)),
          ),
          onPressed: () => _showAddItemDialog(context),
          icon: const Icon(Icons.add, color: Colors.white),
          label: const Text("Create New Item", style: TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.bold)),
        ),
      ),
    );
  }
}