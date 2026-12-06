import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:uuid/uuid.dart';
import '../models/business_cashflow.dart';

class BusinessAnalyticsService {
  final _db = FirebaseFirestore.instance;
  final _uuid = const Uuid();

  String get _uid => FirebaseAuth.instance.currentUser?.uid ?? 'local';

  CollectionReference<Map<String, dynamic>> get _cashflow =>
      _db.collection('users').doc(_uid).collection('business_cashflow');

  CollectionReference<Map<String, dynamic>> get _daybooks =>
      _db.collection('users').doc(_uid).collection('daily_daybooks');

  // ---------- Cashflow Entries Stream ----------

  Stream<List<CashflowEntry>> watchCashflowEntries() {
    return _cashflow
        .orderBy('date', descending: true)
        .snapshots()
        .map((snap) => snap.docs.map((d) => CashflowEntry.fromMap(d.id, d.data())).toList());
  }

  Future<String> addCashflowEntry(CashflowEntry entry) async {
    final id = entry.id.isNotEmpty ? entry.id : _uuid.v4();
    final newEntry = CashflowEntry(
      id: id,
      title: entry.title,
      amount: entry.amount,
      type: entry.type,
      method: entry.method,
      category: entry.category,
      date: entry.date,
      note: entry.note,
    );

    await _cashflow.doc(id).set(newEntry.toMap());
    return id;
  }

  Future<void> deleteCashflowEntry(String id) async {
    await _cashflow.doc(id).delete();
  }

  // ---------- Daily Daybooks ----------

  Stream<List<DailyDaybook>> watchDaybooks() {
    return _daybooks
        .orderBy('date', descending: true)
        .snapshots()
        .map((snap) => snap.docs.map((d) => DailyDaybook.fromMap(d.id, d.data())).toList());
  }

  Future<void> saveDaybook(DailyDaybook daybook) async {
    await _daybooks.doc(daybook.id).set(daybook.toMap(), SetOptions(merge: true));
  }

  Future<void> deleteDaybook(String id) async {
    await _daybooks.doc(id).delete();
  }

  Future<void> clearAllDaybooks() async {
    final snap = await _daybooks.get();
    final batch = _db.batch();
    for (final doc in snap.docs) {
      batch.delete(doc.reference);
    }
    await batch.commit();
  }
}
