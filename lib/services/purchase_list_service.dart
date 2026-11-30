import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:uuid/uuid.dart';
import '../models/purchase_list.dart';

class PurchaseListService {
  final _db = FirebaseFirestore.instance;
  final _uuid = const Uuid();

  String get _uid => FirebaseAuth.instance.currentUser?.uid ?? 'local';

  CollectionReference<Map<String, dynamic>> get _lists =>
      _db.collection('users').doc(_uid).collection('purchase_lists');

  Stream<List<PurchaseList>> watchPurchaseLists() {
    return _lists
        .orderBy('updatedAt', descending: true)
        .snapshots()
        .map((snap) => snap.docs.map((d) => PurchaseList.fromMap(d.id, d.data())).toList());
  }

  Future<String> addPurchaseList(PurchaseList list) async {
    final id = list.id.isNotEmpty ? list.id : _uuid.v4();
    final newList = PurchaseList(
      id: id,
      title: list.title,
      type: list.type,
      items: list.items,
      createdAt: DateTime.now(),
      updatedAt: DateTime.now(),
    );

    await _lists.doc(id).set(newList.toMap());
    return id;
  }

  Future<void> updatePurchaseList(PurchaseList list) async {
    await _lists.doc(list.id).update({
      'title': list.title,
      'type': list.type,
      'items': list.items.map((i) => i.toMap()).toList(),
      'updatedAt': Timestamp.fromDate(DateTime.now()),
    });
  }

  Future<void> deletePurchaseList(String id) async {
    await _lists.doc(id).delete();
  }
}
