import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:uuid/uuid.dart';
import '../models/purchase_list.dart';
import '../services/purchase_list_service.dart';
import '../utils/theme.dart';

class PurchaseListDetailScreen extends StatefulWidget {
  final PurchaseList list;

  const PurchaseListDetailScreen({super.key, required this.list});

  @override
  State<PurchaseListDetailScreen> createState() => _PurchaseListDetailScreenState();
}

class _PurchaseListDetailScreenState extends State<PurchaseListDetailScreen> {
  final _service = PurchaseListService();
  final _uuid = const Uuid();
  final _currency = NumberFormat.currency(locale: 'en_IN', symbol: '₹');

  late PurchaseList _currentList;

  @override
  void initState() {
    super.initState();
    _currentList = widget.list;
  }

  Future<void> _saveChanges() async {
    await _service.updatePurchaseList(_currentList);
  }

  void _toggleItem(int index) {
    final item = _currentList.items[index];

    if (!item.isDone) {
      final priceCtrl = TextEditingController(
        text: (item.actualAmount != null && item.actualAmount! > 0)
            ? item.actualAmount!.toStringAsFixed(2)
            : (item.amount > 0 ? item.amount.toStringAsFixed(2) : ''),
      );
      final qtyCtrl = TextEditingController(
        text: (item.actualQuantity != null && item.actualQuantity! > 0)
            ? (item.actualQuantity! % 1 == 0 ? item.actualQuantity!.toInt().toString() : item.actualQuantity!.toStringAsFixed(1))
            : (item.quantity % 1 == 0 ? item.quantity.toInt().toString() : item.quantity.toStringAsFixed(1)),
      );

      showDialog(
        context: context,
        builder: (ctx) => AlertDialog(
          title: Row(
            children: [
              const Icon(Icons.shopping_cart_checkout, color: AppColors.primary),
              const SizedBox(width: 8),
              Expanded(child: Text('Purchase Details: ${item.name}', style: const TextStyle(fontSize: 16))),
            ],
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Estimated: ${item.quantity % 1 == 0 ? item.quantity.toInt() : item.quantity} ${item.unit} | '
                '${item.amount > 0 ? _currency.format(item.estimatedTotalPrice) : "Price not set"}',
                style: const TextStyle(fontSize: 12, color: Colors.grey),
              ),
              const SizedBox(height: 14),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: priceCtrl,
                      autofocus: true,
                      keyboardType: const TextInputType.numberWithOptions(decimal: true),
                      decoration: const InputDecoration(
                        labelText: 'Paid Price (₹)',
                        prefixText: '₹ ',
                        border: OutlineInputBorder(),
                        isDense: true,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: TextField(
                      controller: qtyCtrl,
                      keyboardType: const TextInputType.numberWithOptions(decimal: true),
                      decoration: InputDecoration(
                        labelText: 'Purchased Qty',
                        suffixText: item.unit,
                        border: const OutlineInputBorder(),
                        isDense: true,
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () {
                Navigator.pop(ctx);
                _applyToggle(index, item.amount, item.quantity);
              },
              child: const Text('Use Estimated'),
            ),
            FilledButton(
              style: FilledButton.styleFrom(backgroundColor: AppColors.primary),
              onPressed: () {
                final actualPrice = double.tryParse(priceCtrl.text.trim()) ?? item.amount;
                final actualQty = double.tryParse(qtyCtrl.text.trim()) ?? item.quantity;
                Navigator.pop(ctx);
                _applyToggle(index, actualPrice, actualQty);
              },
              child: const Text('Confirm & Mark Paid'),
            ),
          ],
        ),
      );
    } else {
      _applyToggle(index, null, null, setDone: false);
    }
  }

  void _applyToggle(int index, double? actualAmount, double? actualQuantity, {bool setDone = true}) {
    setState(() {
      final updatedItems = List<PurchaseListItem>.from(_currentList.items);
      final item = updatedItems[index];
      updatedItems[index] = item.copyWith(
        isDone: setDone,
        actualAmount: setDone ? actualAmount : item.actualAmount,
        actualQuantity: setDone ? actualQuantity : item.actualQuantity,
      );
      _currentList = PurchaseList(
        id: _currentList.id,
        title: _currentList.title,
        type: _currentList.type,
        items: updatedItems,
        createdAt: _currentList.createdAt,
        updatedAt: DateTime.now(),
      );
    });
    _saveChanges();
  }

  void _addItemDialog() {
    final nameCtrl = TextEditingController();
    final amountCtrl = TextEditingController();
    final qtyCtrl = TextEditingController(text: '1');
    String selectedUnit = 'Pcs';

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Add Item to List'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: nameCtrl,
                autofocus: true,
                decoration: const InputDecoration(
                  labelText: 'Item / Bill Name *',
                  hintText: 'e.g. Milk 2L, Rent, Internet Bill',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: amountCtrl,
                      keyboardType: const TextInputType.numberWithOptions(decimal: true),
                      decoration: const InputDecoration(
                        labelText: 'Amount (₹)',
                        prefixText: '₹ ',
                        border: OutlineInputBorder(),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: TextField(
                      controller: qtyCtrl,
                      keyboardType: const TextInputType.numberWithOptions(decimal: true),
                      decoration: const InputDecoration(
                        labelText: 'Qty',
                        border: OutlineInputBorder(),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              DropdownButtonFormField<String>(
                initialValue: selectedUnit,
                decoration: const InputDecoration(
                  labelText: 'Unit',
                  border: OutlineInputBorder(),
                ),
                items: ['Pcs', 'Kg', 'Ltr', 'Box', 'Month', 'Pkt']
                    .map((u) => DropdownMenuItem(value: u, child: Text(u)))
                    .toList(),
                onChanged: (val) {
                  if (val != null) selectedUnit = val;
                },
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: AppColors.primary),
            onPressed: () {
              final name = nameCtrl.text.trim();
              if (name.isEmpty) return;

              final amount = double.tryParse(amountCtrl.text.trim()) ?? 0.0;
              final qty = double.tryParse(qtyCtrl.text.trim()) ?? 1.0;

              final newItem = PurchaseListItem(
                id: _uuid.v4(),
                name: name,
                amount: amount,
                quantity: qty,
                unit: selectedUnit,
                isDone: false,
              );

              setState(() {
                final updatedItems = List<PurchaseListItem>.from(_currentList.items)..add(newItem);
                _currentList = PurchaseList(
                  id: _currentList.id,
                  title: _currentList.title,
                  type: _currentList.type,
                  items: updatedItems,
                  createdAt: _currentList.createdAt,
                  updatedAt: DateTime.now(),
                );
              });

              _saveChanges();
              Navigator.pop(ctx);
            },
            child: const Text('Add Item'),
          ),
        ],
      ),
    );
  }

  void _deleteItem(int index) {
    setState(() {
      final updatedItems = List<PurchaseListItem>.from(_currentList.items)..removeAt(index);
      _currentList = PurchaseList(
        id: _currentList.id,
        title: _currentList.title,
        type: _currentList.type,
        items: updatedItems,
        createdAt: _currentList.createdAt,
        updatedAt: DateTime.now(),
      );
    });
    _saveChanges();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    final totalItems = _currentList.totalItems;
    final completedItems = _currentList.completedItems;
    final progress = _currentList.progressPercentage;

    return Scaffold(
      appBar: AppBar(
        title: Text(_currentList.title),
        backgroundColor: AppColors.primary,
        actions: [
          IconButton(
            icon: const Icon(Icons.add),
            tooltip: 'Add Item',
            onPressed: _addItemDialog,
          ),
        ],
      ),
      body: Column(
        children: [
          // Summary Header Card
          Container(
            margin: const EdgeInsets.all(12),
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: isDark ? Colors.grey.shade800 : Colors.white,
              borderRadius: BorderRadius.circular(16),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.05),
                  blurRadius: 10,
                  spreadRadius: 2,
                ),
              ],
            ),
            child: Column(
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'Completed: $completedItems of $totalItems',
                      style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
                    ),
                    Text(
                      '${(progress * 100).toInt()}%',
                      style: const TextStyle(fontWeight: FontWeight.bold, color: AppColors.primary, fontSize: 16),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                ClipRRect(
                  borderRadius: BorderRadius.circular(6),
                  child: LinearProgressIndicator(
                    value: progress,
                    minHeight: 8,
                    backgroundColor: Colors.grey.shade200,
                    valueColor: const AlwaysStoppedAnimation<Color>(AppColors.primary),
                  ),
                ),
                const Divider(height: 20),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text('Estimated Cost', style: TextStyle(fontSize: 11, color: Colors.grey)),
                        Text(_currency.format(_currentList.totalEstimatedCost),
                            style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
                      ],
                    ),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        const Text('Spent / Paid', style: TextStyle(fontSize: 11, color: Colors.grey)),
                        Text(
                          _currency.format(_currentList.totalSpentCost),
                          style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14, color: AppColors.got),
                        ),
                      ],
                    ),
                  ],
                ),
              ],
            ),
          ),

          // Items Checklist
          Expanded(
            child: _currentList.items.isEmpty
                ? Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(Icons.checklist, size: 60, color: Colors.grey.shade400),
                        const SizedBox(height: 12),
                        const Text('No items added to this list yet.', style: TextStyle(color: Colors.grey)),
                        const SizedBox(height: 12),
                        ElevatedButton.icon(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: AppColors.primary,
                            foregroundColor: Colors.white,
                          ),
                          icon: const Icon(Icons.add),
                          label: const Text('Add First Item'),
                          onPressed: _addItemDialog,
                        ),
                      ],
                    ),
                  )
                : ListView.builder(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                    itemCount: _currentList.items.length,
                    itemBuilder: (context, idx) {
                      final item = _currentList.items[idx];
                      return Card(
                        margin: const EdgeInsets.only(bottom: 8),
                        child: CheckboxListTile(
                          value: item.isDone,
                          activeColor: AppColors.primary,
                          onChanged: (_) => _toggleItem(idx),
                          title: Text(
                            item.name,
                            style: TextStyle(
                              fontWeight: FontWeight.bold,
                              decoration: item.isDone ? TextDecoration.lineThrough : null,
                              color: item.isDone ? Colors.grey : null,
                            ),
                          ),
                          subtitle: Text(
                            'Qty: ${item.effectiveQuantity % 1 == 0 ? item.effectiveQuantity.toInt() : item.effectiveQuantity} ${item.unit}'
                            '${item.isDone && item.actualQuantity != null && item.actualQuantity != item.quantity ? " (Est: ${item.quantity % 1 == 0 ? item.quantity.toInt() : item.quantity})" : ""} | '
                            '${item.isDone ? "Paid: ${_currency.format(item.totalPrice)}" : "Est: ${_currency.format(item.estimatedTotalPrice)}"}',
                            style: TextStyle(
                              fontSize: 12,
                              color: item.isDone ? AppColors.got : null,
                              fontWeight: item.isDone ? FontWeight.bold : FontWeight.normal,
                            ),
                          ),
                          secondary: IconButton(
                            icon: const Icon(Icons.delete_outline, color: Colors.red, size: 20),
                            onPressed: () => _deleteItem(idx),
                          ),
                        ),
                      );
                    },
                  ),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton(
        backgroundColor: AppColors.primary,
        onPressed: _addItemDialog,
        child: const Icon(Icons.add, color: Colors.white),
      ),
    );
  }
}
