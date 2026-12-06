import 'package:cloud_firestore/cloud_firestore.dart';

enum CashflowType { income, expense }
enum PaymentMethod { cash, online }

class CashflowEntry {
  final String id;
  final String title;
  final double amount;
  final CashflowType type;
  final PaymentMethod method;
  final String category;
  final DateTime date;
  final String? note;

  CashflowEntry({
    required this.id,
    required this.title,
    required this.amount,
    required this.type,
    required this.method,
    this.category = 'Sales',
    required this.date,
    this.note,
  });

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'title': title,
      'amount': amount,
      'type': type.name,
      'method': method.name,
      'category': category,
      'date': Timestamp.fromDate(date),
      'note': note,
    };
  }

  factory CashflowEntry.fromMap(String id, Map<String, dynamic> map) {
    return CashflowEntry(
      id: id,
      title: map['title'] ?? '',
      amount: (map['amount'] ?? 0.0).toDouble(),
      type: map['type'] == 'expense' ? CashflowType.expense : CashflowType.income,
      method: map['method'] == 'online' ? PaymentMethod.online : PaymentMethod.cash,
      category: map['category'] ?? 'General',
      date: (map['date'] as Timestamp?)?.toDate() ?? DateTime.now(),
      note: map['note'],
    );
  }
}

class DailyDaybook {
  final String id; // Format: YYYY-MM-DD
  final DateTime date;
  final double openingCash;
  final double cashIn;
  final double cashOut;
  final double onlineIn;
  final double onlineOut;
  final double? actualClosingCash;
  final bool isClosed;
  final String? notes;

  DailyDaybook({
    required this.id,
    required this.date,
    this.openingCash = 0.0,
    this.cashIn = 0.0,
    this.cashOut = 0.0,
    this.onlineIn = 0.0,
    this.onlineOut = 0.0,
    this.actualClosingCash,
    this.isClosed = false,
    this.notes,
  });

  double get expectedClosingCash => openingCash + cashIn - cashOut;
  double get cashVariance => (actualClosingCash ?? expectedClosingCash) - expectedClosingCash;
  double get totalIncome => cashIn + onlineIn;
  double get totalExpenses => cashOut + onlineOut;
  double get netDailyProfit => totalIncome - totalExpenses;

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'date': Timestamp.fromDate(date),
      'openingCash': openingCash,
      'cashIn': cashIn,
      'cashOut': cashOut,
      'onlineIn': onlineIn,
      'onlineOut': onlineOut,
      'actualClosingCash': actualClosingCash,
      'isClosed': isClosed,
      'notes': notes,
    };
  }

  factory DailyDaybook.fromMap(String id, Map<String, dynamic> map) {
    return DailyDaybook(
      id: id,
      date: (map['date'] as Timestamp?)?.toDate() ?? DateTime.now(),
      openingCash: (map['openingCash'] ?? 0.0).toDouble(),
      cashIn: (map['cashIn'] ?? 0.0).toDouble(),
      cashOut: (map['cashOut'] ?? 0.0).toDouble(),
      onlineIn: (map['onlineIn'] ?? 0.0).toDouble(),
      onlineOut: (map['onlineOut'] ?? 0.0).toDouble(),
      actualClosingCash: map['actualClosingCash'] != null ? (map['actualClosingCash'] as num).toDouble() : null,
      isClosed: map['isClosed'] == true,
      notes: map['notes'],
    );
  }
}
