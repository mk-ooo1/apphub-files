import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:uuid/uuid.dart';
import '../models/fixed_deposit.dart';

class FixedDepositService {
  final _db = FirebaseFirestore.instance;
  final _uuid = const Uuid();

  String get _uid => FirebaseAuth.instance.currentUser?.uid ?? 'local';

  CollectionReference<Map<String, dynamic>> get _fds =>
      _db.collection('users').doc(_uid).collection('fixed_deposits');

  Stream<List<FixedDeposit>> watchFixedDeposits() {
    return _fds
        .orderBy('startDate', descending: true)
        .snapshots()
        .map((snap) => snap.docs.map((d) => FixedDeposit.fromMap(d.id, d.data())).toList());
  }

  Future<String> addFixedDeposit(FixedDeposit fd) async {
    final id = fd.id.isNotEmpty ? fd.id : _uuid.v4();
    final newFd = FixedDeposit(
      id: id,
      title: fd.title,
      bankName: fd.bankName,
      principal: fd.principal,
      interestRate: fd.interestRate,
      compounding: fd.compounding,
      startDate: fd.startDate,
      tenureValue: fd.tenureValue,
      tenureUnit: fd.tenureUnit,
    );

    await _fds.doc(id).set(newFd.toMap());
    return id;
  }

  Future<void> updateFixedDeposit(FixedDeposit fd) async {
    await _fds.doc(fd.id).update(fd.toMap());
  }

  Future<void> deleteFixedDeposit(String id) async {
    await _fds.doc(id).delete();
  }
}
