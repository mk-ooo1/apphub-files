import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:uuid/uuid.dart';
import '../models/purchase_list.dart';
import '../services/purchase_list_service.dart';
import '../utils/theme.dart';
import '../widgets/feature_tutorial_dialog.dart';
import 'purchase_list_detail_screen.dart';

class PurchaseListsScreen extends StatefulWidget {
  const PurchaseListsScreen({super.key});

  @override
  State<PurchaseListsScreen> createState() => _PurchaseListsScreenState();
}

class _PurchaseListsScreenState extends State<PurchaseListsScreen> {
  final _service = PurchaseListService();
  final _uuid = const Uuid();
  final _currency = NumberFormat.currency(locale: 'en_IN', symbol: '₹');

  String _filterType = 'All'; // 'All', 'Home', 'Bills', 'Purchase', 'Other'

  void _createNewListDialog() {
    final titleCtrl = TextEditingController();
    String selectedType = 'Home';

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Create New List'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            TextField(
              controller: titleCtrl,
              autofocus: true,
              decoration: const InputDecoration(
                labelText: 'List Title *',
                hintText: 'e.g. Home Groceries, Electricity & Rent Bills, Shop Restock',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 14),
            DropdownButtonFormField<String>(
              initialValue: selectedType,
              decoration: const InputDecoration(
                labelText: 'List Category / Type',
                border: OutlineInputBorder(),
              ),
              items: ['Home', 'Bills', 'Purchase', 'Other']
                  .map((t) => DropdownMenuItem(value: t, child: Text(t)))
                  .toList(),
              onChanged: (val) {
                if (val != null) selectedType = val;
              },
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: AppColors.primary),
            onPressed: () async {
              final title = titleCtrl.text.trim();
              if (title.isEmpty) return;

              final newList = PurchaseList(
                id: _uuid.v4(),
                title: title,
                type: selectedType,
                items: [],
                createdAt: DateTime.now(),
                updatedAt: DateTime.now(),
              );

              final id = await _service.addPurchaseList(newList);
              if (mounted) {
                Navigator.pop(ctx);
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => PurchaseListDetailScreen(
                      list: PurchaseList(
                        id: id,
                        title: newList.title,
                        type: newList.type,
                        items: [],
                        createdAt: newList.createdAt,
                        updatedAt: newList.updatedAt,
                      ),
                    ),
                  ),
                );
              }
            },
            child: const Text('Create List'),
          ),
        ],
      ),
    );
  }

  void _deleteListConfirm(PurchaseList list) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete List?'),
        content: Text('Are you sure you want to delete "${list.title}"?'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          TextButton(
            onPressed: () async {
              Navigator.pop(ctx);
              await _service.deletePurchaseList(list.id);
              if (mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(content: Text('Deleted list "${list.title}"')),
                );
              }
            },
            child: const Text('Delete', style: TextStyle(color: Colors.red)),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Bills & Purchase Lists'),
        actions: [
          IconButton(
            icon: const Icon(Icons.help_outline),
            tooltip: 'How to Use Purchase Lists',
            onPressed: () {
              FeatureTutorialDialog.show(
                context,
                title: 'Bills & Purchase Lists',
                icon: Icons.checklist_outlined,
                color: AppColors.primary,
                steps: [
                  'Create grocery, shop restock, or utility bill checklists with estimated prices.',
                  'Tap any list to add items and check them off as you buy or pay them.',
                  'Confirm actual purchase price and quantity on-time when checking off items.',
                  'Optionally auto-add checked purchase items directly into your Inventory stock!',
                ],
                tip: 'Categorize lists (Home, Bills, Purchase) to filter your restock and utility bills easily.',
              );
            },
          ),
          IconButton(
            icon: const Icon(Icons.playlist_add),
            tooltip: 'Create New List',
            onPressed: _createNewListDialog,
          ),
        ],
      ),
      body: StreamBuilder<List<PurchaseList>>(
        stream: _service.watchPurchaseLists(),
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return Center(child: Text('Error loading lists: ${snapshot.error}'));
          }
          if (!snapshot.hasData) {
            return const Center(child: CircularProgressIndicator());
          }

          final allLists = snapshot.data!;

          final filteredLists = allLists.where((l) {
            if (_filterType == 'All') return true;
            return l.type.toLowerCase() == _filterType.toLowerCase();
          }).toList();

          return Column(
            children: [
              // Filter Category Chips
              Padding(
                padding: const EdgeInsets.all(12.0),
                child: SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: ['All', 'Home', 'Bills', 'Purchase', 'Other'].map((cat) {
                      final isSelected = _filterType == cat;
                      return Padding(
                        padding: const EdgeInsets.only(right: 6),
                        child: ChoiceChip(
                          label: Text(cat),
                          selected: isSelected,
                          selectedColor: AppColors.primary.withValues(alpha: 0.15),
                          labelStyle: TextStyle(
                            color: isSelected ? AppColors.primary : Colors.grey.shade700,
                            fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
                          ),
                          onSelected: (selected) {
                            if (selected) setState(() => _filterType = cat);
                          },
                        ),
                      );
                    }).toList(),
                  ),
                ),
              ),

              // Lists Grid/ListView
              Expanded(
                child: filteredLists.isEmpty
                    ? Center(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(Icons.format_list_bulleted_outlined, size: 60, color: Colors.grey.shade400),
                            const SizedBox(height: 12),
                            Text(
                              _filterType != 'All'
                                  ? 'No $_filterType lists found.'
                                  : 'No purchase or bill lists created yet.',
                              style: const TextStyle(color: Colors.grey, fontSize: 15),
                            ),
                            const SizedBox(height: 12),
                            if (allLists.isEmpty)
                              ElevatedButton.icon(
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: AppColors.primary,
                                  foregroundColor: Colors.white,
                                ),
                                icon: const Icon(Icons.add),
                                label: const Text('Create First List'),
                                onPressed: _createNewListDialog,
                              ),
                          ],
                        ),
                      )
                    : ListView.builder(
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                        itemCount: filteredLists.length,
                        itemBuilder: (context, idx) {
                          final list = filteredLists[idx];
                          final progress = list.progressPercentage;

                          Color categoryColor = AppColors.primary;
                          if (list.type == 'Bills') categoryColor = Colors.orange.shade800;
                          if (list.type == 'Home') categoryColor = Colors.teal;
                          if (list.type == 'Purchase') categoryColor = Colors.indigo;

                          return Card(
                            elevation: 1.5,
                            margin: const EdgeInsets.only(bottom: 12),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                            child: InkWell(
                              onTap: () => Navigator.push(
                                context,
                                MaterialPageRoute(
                                  builder: (_) => PurchaseListDetailScreen(list: list),
                                ),
                              ),
                              borderRadius: BorderRadius.circular(16),
                              child: Padding(
                                padding: const EdgeInsets.all(16.0),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(
                                      children: [
                                        Container(
                                          padding: const EdgeInsets.all(8),
                                          decoration: BoxDecoration(
                                            color: categoryColor.withValues(alpha: 0.1),
                                            shape: BoxShape.circle,
                                          ),
                                          child: Icon(
                                            list.type == 'Bills'
                                                ? Icons.receipt_long
                                                : (list.type == 'Home' ? Icons.home : Icons.shopping_bag_outlined),
                                            color: categoryColor,
                                            size: 20,
                                          ),
                                        ),
                                        const SizedBox(width: 10),
                                        Expanded(
                                          child: Column(
                                            crossAxisAlignment: CrossAxisAlignment.start,
                                            children: [
                                              Text(
                                                list.title,
                                                style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                                              ),
                                              const SizedBox(height: 2),
                                              Container(
                                                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                                decoration: BoxDecoration(
                                                  color: categoryColor.withValues(alpha: 0.15),
                                                  borderRadius: BorderRadius.circular(4),
                                                ),
                                                child: Text(
                                                  list.type,
                                                  style: TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: categoryColor),
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                        PopupMenuButton<String>(
                                          icon: const Icon(Icons.more_vert, size: 20),
                                          onSelected: (action) {
                                            if (action == 'delete') {
                                              _deleteListConfirm(list);
                                            }
                                          },
                                          itemBuilder: (_) => const [
                                            PopupMenuItem(value: 'delete', child: Text('Delete List', style: TextStyle(color: Colors.red))),
                                          ],
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: 12),
                                    Row(
                                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                      children: [
                                        Text('Progress (${list.completedItems}/${list.totalItems})', style: const TextStyle(fontSize: 12, color: Colors.grey)),
                                        Text('${(progress * 100).toInt()}%', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: categoryColor)),
                                      ],
                                    ),
                                    const SizedBox(height: 4),
                                    ClipRRect(
                                      borderRadius: BorderRadius.circular(4),
                                      child: LinearProgressIndicator(
                                        value: progress,
                                        minHeight: 6,
                                        backgroundColor: Colors.grey.shade200,
                                        valueColor: AlwaysStoppedAnimation<Color>(categoryColor),
                                      ),
                                    ),
                                    const SizedBox(height: 12),
                                    Row(
                                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                      children: [
                                        Text(
                                          'Estimated: ${_currency.format(list.totalEstimatedCost)}',
                                          style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
                                        ),
                                        Text(
                                          'Spent: ${_currency.format(list.totalSpentCost)}',
                                          style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: AppColors.got),
                                        ),
                                      ],
                                    ),
                                  ],
                                ),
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
        backgroundColor: AppColors.primary,
        onPressed: _createNewListDialog,
        icon: const Icon(Icons.playlist_add, color: Colors.white),
        label: const Text('Create New List', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
      ),
    );
  }
}
