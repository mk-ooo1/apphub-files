import 'package:cloud_firestore/cloud_firestore.dart';

class PurchaseListItem {
  final String id;
  final String name;
  final double amount; // Estimated / Initial Price
  final double? actualAmount; // Purchase Time / Paid Price
  final double quantity; // Estimated / Initial Quantity
  final double? actualQuantity; // Purchase Time / Actual Quantity
  final String unit;
  final bool isDone;
  final String? category;

  PurchaseListItem({
    required this.id,
    required this.name,
    this.amount = 0.0,
    this.actualAmount,
    this.quantity = 1.0,
    this.actualQuantity,
    this.unit = 'Pcs',
    this.isDone = false,
    this.category,
  });

  double get effectivePrice => (isDone && actualAmount != null && actualAmount! > 0) ? actualAmount! : amount;
  double get effectiveQuantity => (isDone && actualQuantity != null && actualQuantity! > 0) ? actualQuantity! : quantity;
  double get totalPrice => effectivePrice * effectiveQuantity;
  double get estimatedTotalPrice => amount * quantity;

  PurchaseListItem copyWith({
    String? id,
    String? name,
    double? amount,
    double? actualAmount,
    double? quantity,
    double? actualQuantity,
    String? unit,
    bool? isDone,
    String? category,
  }) {
    return PurchaseListItem(
      id: id ?? this.id,
      name: name ?? this.name,
      amount: amount ?? this.amount,
      actualAmount: actualAmount ?? this.actualAmount,
      quantity: quantity ?? this.quantity,
      actualQuantity: actualQuantity ?? this.actualQuantity,
      unit: unit ?? this.unit,
      isDone: isDone ?? this.isDone,
      category: category ?? this.category,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'name': name,
      'amount': amount,
      'actualAmount': actualAmount,
      'quantity': quantity,
      'actualQuantity': actualQuantity,
      'unit': unit,
      'isDone': isDone,
      'category': category,
    };
  }

  factory PurchaseListItem.fromMap(Map<String, dynamic> map) {
    return PurchaseListItem(
      id: map['id'] ?? '',
      name: map['name'] ?? '',
      amount: (map['amount'] ?? 0.0).toDouble(),
      actualAmount: map['actualAmount'] != null ? (map['actualAmount'] as num).toDouble() : null,
      quantity: (map['quantity'] ?? 1.0).toDouble(),
      actualQuantity: map['actualQuantity'] != null ? (map['actualQuantity'] as num).toDouble() : null,
      unit: map['unit'] ?? 'Pcs',
      isDone: map['isDone'] == true,
      category: map['category'],
    );
  }
}

class PurchaseList {
  final String id;
  final String title;
  final String type; // 'Home', 'Bills', 'Purchase', 'Other'
  final List<PurchaseListItem> items;
  final DateTime createdAt;
  final DateTime updatedAt;

  PurchaseList({
    required this.id,
    required this.title,
    this.type = 'Home',
    required this.items,
    required this.createdAt,
    required this.updatedAt,
  });

  int get totalItems => items.length;
  int get completedItems => items.where((i) => i.isDone).length;
  double get progressPercentage => totalItems == 0 ? 0.0 : completedItems / totalItems;
  double get totalEstimatedCost => items.fold(0.0, (sum, i) => sum + i.estimatedTotalPrice);
  double get totalSpentCost => items.where((i) => i.isDone).fold(0.0, (sum, i) => sum + i.totalPrice);

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'title': title,
      'type': type,
      'items': items.map((i) => i.toMap()).toList(),
      'createdAt': Timestamp.fromDate(createdAt),
      'updatedAt': Timestamp.fromDate(updatedAt),
    };
  }

  factory PurchaseList.fromMap(String id, Map<String, dynamic> map) {
    final rawItems = map['items'] as List<dynamic>? ?? [];
    return PurchaseList(
      id: id,
      title: map['title'] ?? '',
      type: map['type'] ?? 'Home',
      items: rawItems.map((e) => PurchaseListItem.fromMap(Map<String, dynamic>.from(e))).toList(),
      createdAt: (map['createdAt'] as Timestamp?)?.toDate() ?? DateTime.now(),
      updatedAt: (map['updatedAt'] as Timestamp?)?.toDate() ?? DateTime.now(),
    );
  }
}
