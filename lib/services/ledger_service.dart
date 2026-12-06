import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:uuid/uuid.dart';
import '../models/contact.dart';
import '../models/ledger_transaction.dart';
import '../models/user_profile.dart';

/// Central data access layer. All data is scoped under the signed-in user's
/// uid so multiple people can use the same Firebase project safely.
class LedgerService {
  final _db = FirebaseFirestore.instance;
  final _uuid = const Uuid();

  String get _uid => FirebaseAuth.instance.currentUser?.uid ?? 'local';

  CollectionReference<Map<String, dynamic>> get _contacts =>
      _db.collection('users').doc(_uid).collection('contacts');

  CollectionReference<Map<String, dynamic>> get _txns =>
      _db.collection('users').doc(_uid).collection('transactions');

  // ---------- User Profiles (Premium) ----------

  Future<void> createUserProfile(User user) async {
    final docRef = _db.collection('users').doc(user.uid);
    final doc = await docRef.get();
    if (!doc.exists || !doc.data()!.containsKey('premiumUntil')) {
      await docRef.set({
        'email': user.email ?? '',
        'name': user.displayName ?? 'User',
      }, SetOptions(merge: true));
    } else {
      // Just update name/email
      await docRef.update({
        'email': user.email ?? '',
        'name': user.displayName ?? 'User',
      });
    }
  }

  Stream<UserProfile?> watchCurrentUserProfile() {
    return _db.collection('users').doc(_uid).snapshots().map((snap) {
      if (!snap.exists || snap.data() == null) return null;
      return UserProfile.fromMap(snap.id, snap.data()!);
    });
  }

  Stream<List<UserProfile>> watchAllUserProfiles() {
    return _db.collection('users').snapshots().map((snap) {
      final List<UserProfile> profiles = [];
      for (final doc in snap.docs) {
        // Only attempt to parse if the document has actual data fields,
        // otherwise it's just a structural shell for subcollections.
        if (doc.exists && doc.data().isNotEmpty) {
          profiles.add(UserProfile.fromMap(doc.id, doc.data()));
        }
      }
      return profiles;
    });
  }

  Future<void> requestActivation(String planName) async {
    await _db.collection('users').doc(_uid).update({
      'pendingRequestPlan': planName,
    });
  }

  Future<void> setLifetimePremium(String uid, bool isLifetime) async {
    await _db.collection('users').doc(uid).update({
      'isLifetimePremium': isLifetime,
      'pendingRequestPlan': FieldValue.delete(), // Clear any pending requests
    });
  }

  Future<void> grantPremiumDays(String uid, int days) async {
    final docRef = _db.collection('users').doc(uid);
    final doc = await docRef.get();
    
    DateTime currentExp = DateTime.now();
    if (doc.exists && doc.data() != null) {
      final data = doc.data()!;
      if (data['premiumUntil'] != null) {
        final existingExp = (data['premiumUntil'] as Timestamp).toDate();
        if (existingExp.isAfter(currentExp)) {
          currentExp = existingExp;
        }
      } else if (data['isPremium'] == true) {
        // Legacy fallback
        currentExp = DateTime.now().add(const Duration(days: 365));
      }
    }
    
    final newExp = currentExp.add(Duration(days: days));
    await docRef.update({
      'premiumUntil': Timestamp.fromDate(newExp),
      'isPremium': FieldValue.delete(), // Clean up old field if exists
      'pendingRequestPlan': FieldValue.delete(), // Clear request on approval
    });
  }

  Future<void> revokePremium(String uid) async {
    await _db.collection('users').doc(uid).update({
      'premiumUntil': null,
      'isPremium': FieldValue.delete(),
      'pendingRequestPlan': FieldValue.delete(),
    });
  }

  Future<void> updateUserProfilePhone(String phone) async {
    final clean = phone.trim();
    await _db.collection('users').doc(_uid).set({
      'phone': clean,
    }, SetOptions(merge: true));
  }

  // ---------- Contacts ----------

  Future<String> addContact(LedgerContact c) async {
    final id = c.id.isNotEmpty ? c.id : _uuid.v4();

    // Check if phone/email matches any registered UserProfile
    String? matchedUid;
    if (c.phone.trim().isNotEmpty) {
      final cleanInput = c.phone.replaceAll(' ', '').replaceAll('-', '').toLowerCase();
      final usersSnap = await _db.collection('users').get();
      for (final doc in usersSnap.docs) {
        if (doc.id == _uid) continue;
        final data = doc.data();
        final userPhone = (data['phone'] as String? ?? '').replaceAll(' ', '').replaceAll('-', '').toLowerCase();
        final userEmail = (data['email'] as String? ?? '').toLowerCase();
        final userName = (data['name'] as String? ?? '').toLowerCase();

        if ((userPhone.isNotEmpty && userPhone == cleanInput) ||
            (userEmail.isNotEmpty && userEmail == cleanInput) ||
            (userName.isNotEmpty && userName == cleanInput)) {
          matchedUid = doc.id;
          break;
        }
      }
    }

    final newContact = LedgerContact(
      id: id,
      name: c.name,
      phone: c.phone,
      mode: c.mode,
      category: c.category,
      openingBalance: c.openingBalance,
      createdAt: c.createdAt,
      photoUrl: c.photoUrl,
      linkedUid: matchedUid ?? c.linkedUid,
      enableSync: c.enableSync,
      syncPermission: c.syncPermission,
      creatorUid: c.creatorUid ?? _uid,
    );

    await _contacts.doc(id).set(newContact.toMap());

    // If linked & sync enabled, also ensure a mirror contact exists on the other user's app!
    if (newContact.linkedUid != null && newContact.enableSync) {
      final currentUserDoc = await _db.collection('users').doc(_uid).get();
      final currentName = currentUserDoc.data()?['name'] ?? 'User';
      final currentPhone = (currentUserDoc.data()?['phone'] as String? ?? '').isNotEmpty
          ? currentUserDoc.data()!['phone']
          : (currentUserDoc.data()?['email'] ?? '');

      final mirrorContactDoc = _db.collection('users').doc(newContact.linkedUid).collection('contacts').doc(_uid);
      final mirrorContact = LedgerContact(
        id: _uid,
        name: currentName,
        phone: currentPhone,
        mode: c.mode,
        category: 'Synced Account',
        openingBalance: -c.openingBalance,
        createdAt: DateTime.now(),
        linkedUid: _uid,
        enableSync: newContact.enableSync,
        syncPermission: newContact.syncPermission,
        creatorUid: newContact.creatorUid,
      );
      await mirrorContactDoc.set(mirrorContact.toMap(), SetOptions(merge: true));
    }

    return id;
  }

  Future<void> updateContact(LedgerContact c) async {
    String? matchedUid = c.linkedUid;

    // Check if phone/email matches any registered UserProfile
    if (c.phone.trim().isNotEmpty) {
      final cleanInput = c.phone.replaceAll(' ', '').replaceAll('-', '').toLowerCase();
      final usersSnap = await _db.collection('users').get();
      for (final doc in usersSnap.docs) {
        if (doc.id == _uid) continue;
        final data = doc.data();
        final userPhone = (data['phone'] as String? ?? '').replaceAll(' ', '').replaceAll('-', '').toLowerCase();
        final userEmail = (data['email'] as String? ?? '').toLowerCase();
        final userName = (data['name'] as String? ?? '').toLowerCase();

        if ((userPhone.isNotEmpty && userPhone == cleanInput) ||
            (userEmail.isNotEmpty && userEmail == cleanInput) ||
            (userName.isNotEmpty && userName == cleanInput)) {
          matchedUid = doc.id;
          break;
        }
      }
    }

    final updatedContact = LedgerContact(
      id: c.id,
      name: c.name,
      phone: c.phone,
      mode: c.mode,
      category: c.category,
      openingBalance: c.openingBalance,
      createdAt: c.createdAt,
      photoUrl: c.photoUrl,
      linkedUid: matchedUid,
      enableSync: c.enableSync,
      syncPermission: c.syncPermission,
      creatorUid: c.creatorUid ?? _uid,
    );

    await _contacts.doc(c.id).set(updatedContact.toMap(), SetOptions(merge: true));

    // If linked & sync enabled, also update/create mirror contact on target user's app!
    if (updatedContact.linkedUid != null && updatedContact.enableSync) {
      try {
        final currentUserDoc = await _db.collection('users').doc(_uid).get();
        final currentName = currentUserDoc.data()?['name'] ?? 'User';
        final currentPhone = (currentUserDoc.data()?['phone'] as String? ?? '').isNotEmpty
            ? currentUserDoc.data()!['phone']
            : (currentUserDoc.data()?['email'] ?? '');

        final mirrorContactDoc = _db.collection('users').doc(updatedContact.linkedUid).collection('contacts').doc(_uid);
        final mirrorContact = LedgerContact(
          id: _uid,
          name: currentName,
          phone: currentPhone,
          mode: c.mode,
          category: 'Synced Account',
          openingBalance: -c.openingBalance,
          createdAt: DateTime.now(),
          linkedUid: _uid,
          enableSync: updatedContact.enableSync,
          syncPermission: updatedContact.syncPermission,
          creatorUid: updatedContact.creatorUid,
        );
        await mirrorContactDoc.set(mirrorContact.toMap(), SetOptions(merge: true));
      } catch (e) {
        debugPrint('Error updating 2-way mirror contact: $e');
      }
    }
  }

  Future<void> deleteContact(String contactId) async {
    final batch = _db.batch();
    batch.delete(_contacts.doc(contactId));
    final txns = await _txns.where('contactId', isEqualTo: contactId).get();
    for (final doc in txns.docs) {
      batch.delete(doc.reference);
    }
    await batch.commit();
  }

  Stream<List<LedgerContact>> watchContacts() {
    return _contacts.orderBy('createdAt', descending: true).snapshots().map(
          (snap) => snap.docs.map((d) => LedgerContact.fromMap(d.id, d.data())).toList(),
        );
  }

  // ---------- Transactions ----------

  Future<String> addTransaction(LedgerTransaction t) async {
    final contactDoc = await _contacts.doc(t.contactId).get();
    if (contactDoc.exists && contactDoc.data() != null) {
      final contact = LedgerContact.fromMap(contactDoc.id, contactDoc.data()!);
      if (contact.isReadOnlyFor(_uid)) {
        throw Exception('ReadOnly: Only the account owner can add entries to this account.');
      }
    }

    final id = t.id.isNotEmpty ? t.id : _uuid.v4();
    await _txns.doc(id).set(t.toMap());

    // 2-Way Live Sync: If contact is linked AND sync is enabled
    try {
      if (contactDoc.exists && contactDoc.data() != null) {
        final contact = LedgerContact.fromMap(contactDoc.id, contactDoc.data()!);
        if (contact.isLinked && contact.enableSync) {
          final invertedDirection = t.direction == TxnDirection.gave ? TxnDirection.got : TxnDirection.gave;
          final mirrorTxn = LedgerTransaction(
            id: id,
            contactId: _uid,
            amount: t.amount,
            direction: invertedDirection,
            type: t.type,
            date: t.date,
            note: t.note != null ? '${t.note} (Synced)' : 'Synced Entry',
            reminderAt: t.reminderAt,
            reminderRepeat: t.reminderRepeat,
            isLocked: t.isLocked,
          );

          await _db
              .collection('users')
              .doc(contact.linkedUid)
              .collection('contacts')
              .doc(_uid)
              .collection('transactions')
              .doc(id)
              .set(mirrorTxn.toMap());
        }
      }
    } catch (e) {
      debugPrint('Error syncing 2-way transaction: $e');
    }

    return id;
  }

  Future<void> updateTransaction(LedgerTransaction t) async {
    final contactDoc = await _contacts.doc(t.contactId).get();
    if (contactDoc.exists && contactDoc.data() != null) {
      final contact = LedgerContact.fromMap(contactDoc.id, contactDoc.data()!);
      if (contact.isReadOnlyFor(_uid)) {
        throw Exception('ReadOnly: Only the account owner can edit entries in this account.');
      }
    }

    await _txns.doc(t.id).update(t.toMap());

    try {
      if (contactDoc.exists && contactDoc.data() != null) {
        final contact = LedgerContact.fromMap(contactDoc.id, contactDoc.data()!);
        if (contact.isLinked && contact.enableSync) {
          final invertedDirection = t.direction == TxnDirection.gave ? TxnDirection.got : TxnDirection.gave;
          final mirrorTxn = LedgerTransaction(
            id: t.id,
            contactId: _uid,
            amount: t.amount,
            direction: invertedDirection,
            type: t.type,
            date: t.date,
            note: t.note != null ? '${t.note} (Synced)' : 'Synced Entry',
            reminderAt: t.reminderAt,
            reminderRepeat: t.reminderRepeat,
            isLocked: t.isLocked,
          );

          await _db
              .collection('users')
              .doc(contact.linkedUid)
              .collection('contacts')
              .doc(_uid)
              .collection('transactions')
              .doc(t.id)
              .set(mirrorTxn.toMap(), SetOptions(merge: true));
        }
      }
    } catch (e) {
      debugPrint('Error updating 2-way synced transaction: $e');
    }
  }

  Future<void> deleteTransaction(String id) async {
    try {
      final txnDoc = await _txns.doc(id).get();
      if (txnDoc.exists && txnDoc.data() != null) {
        final txn = LedgerTransaction.fromMap(txnDoc.id, txnDoc.data()!);
        final contactDoc = await _contacts.doc(txn.contactId).get();
        if (contactDoc.exists && contactDoc.data() != null) {
          final contact = LedgerContact.fromMap(contactDoc.id, contactDoc.data()!);
          if (contact.isReadOnlyFor(_uid)) {
            throw Exception('ReadOnly: Only the account owner can delete entries in this account.');
          }

          if (contact.isLinked && contact.enableSync) {
            await _db
                .collection('users')
                .doc(contact.linkedUid)
                .collection('contacts')
                .doc(_uid)
                .collection('transactions')
                .doc(id)
                .delete();
          }
        }
      }
    } catch (e) {
      debugPrint('Error deleting 2-way synced transaction: $e');
    }

    await _txns.doc(id).delete();
  }

  Future<void> deleteAllUserData() async {
    final userDoc = _db.collection('users').doc(_uid);
    final collections = ['contacts', 'products', 'stock_logs', 'purchase_lists', 'fixed_deposits'];

    for (final collName in collections) {
      final snap = await userDoc.collection(collName).get();
      final batch = _db.batch();
      for (final doc in snap.docs) {
        if (collName == 'contacts') {
          final txns = await doc.reference.collection('transactions').get();
          for (final tDoc in txns.docs) {
            batch.delete(tDoc.reference);
          }
        }
        batch.delete(doc.reference);
      }
      await batch.commit();
    }
  }

  Stream<List<LedgerTransaction>> watchTransactionsForContact(String contactId) {
    return _txns.where('contactId', isEqualTo: contactId).snapshots().map((snap) {
      final list = snap.docs.map((d) => LedgerTransaction.fromMap(d.id, d.data())).toList();
      list.sort((a, b) => b.date.compareTo(a.date));
      return list;
    });
  }

  Stream<List<LedgerTransaction>> watchAllTransactions() {
    return _txns
        .orderBy('date', descending: true)
        .snapshots()
        .map((snap) => snap.docs.map((d) => LedgerTransaction.fromMap(d.id, d.data())).toList());
  }

  Stream<List<LedgerTransaction>> watchPendingReminders() {
    // Show reminders that are either in the future OR are set to repeat
    return _txns
        .where('reminderAt', isNull: false)
        .snapshots()
        .map((snap) {
          final list = snap.docs.map((d) => LedgerTransaction.fromMap(d.id, d.data())).toList();
          
          // Filter client-side: keep if in future OR if it's recurring (since it's effectively always pending)
          final filtered = list.where((t) {
            if (t.reminderAt == null) return false;
            if (t.reminderRepeat != ReminderRepeat.none) return true;
            return t.reminderAt!.isAfter(DateTime.now());
          }).toList();

          filtered.sort((a, b) => a.reminderAt!.compareTo(b.reminderAt!));
          return filtered;
        });
  }

  // ---------- Balance / profit-loss math ----------

  /// Balance for one contact: opening balance + sum of transaction amounts.
  static double contactBalance(LedgerContact contact, List<LedgerTransaction> txns) {
    return getContactBreakdown(contact, txns).netBalance;
  }

  /// Detailed breakdown of principal vs interest for a contact.
  static ContactBreakdown getContactBreakdown(LedgerContact contact, List<LedgerTransaction> txns) {
    double principal = contact.openingBalance;
    double interest = 0;
    double cumulativeLocked = 0;
    final isBank = contact.mode == ContactMode.bank;

    for (final t in txns) {
      if (t.isLocked) {
        cumulativeLocked += t.amount;
      }

      if (t.type == TransactionType.interest) {
        // Interest: Got (Earned) is +, Gave (Paid) is -
        interest += (t.direction == TxnDirection.got ? t.amount : -t.amount);
      } else {
        if (isBank) {
          // Bank: Got (Deposit) is +, Gave (Withdraw) is -
          principal += (t.direction == TxnDirection.got ? t.amount : -t.amount);
        } else {
          // Contact: Gave (Receivable) is +, Got (Paid back) is -
          principal += t.signedAmount;
        }
      }
    }

    return ContactBreakdown(
      principalBalance: principal,
      interestTotal: interest,
      cumulativeLocked: cumulativeLocked,
    );
  }

  /// Overall dashboard totals across all contacts.
  static DashboardTotals dashboardTotals(
    List<LedgerContact> contacts,
    Map<String, List<LedgerTransaction>> txnsByContact,
  ) {
    double toReceive = 0;
    double toPay = 0;
    for (final c in contacts) {
      final bal = contactBalance(c, txnsByContact[c.id] ?? []);
      if (bal > 0) {
        toReceive += bal;
      } else {
        toPay += -bal;
      }
    }
    return DashboardTotals(toReceive: toReceive, toPay: toPay);
  }

  /// Breakdown of net balances by category.
  static Map<String, double> categoryBreakdown(
    List<LedgerContact> contacts,
    Map<String, List<LedgerTransaction>> txnsByContact,
  ) {
    final breakdown = <String, double>{};
    for (final c in contacts) {
      final cat = c.category?.trim().isNotEmpty == true 
          ? c.category! 
          : (c.mode == ContactMode.business ? 'Business' : 'Personal');
      
      final bal = contactBalance(c, txnsByContact[c.id] ?? []);
      breakdown[cat] = (breakdown[cat] ?? 0) + bal;
    }
    return breakdown;
  }

  /// Breakdown of net balances by contact name.
  static Map<String, double> contactBreakdown(
    List<LedgerContact> contacts,
    Map<String, List<LedgerTransaction>> txnsByContact,
  ) {
    final breakdown = <String, double>{};
    for (final c in contacts) {
      final bal = contactBalance(c, txnsByContact[c.id] ?? []);
      if (bal != 0) {
        breakdown[c.name] = bal;
      }
    }
    return breakdown;
  }

  /// Calculates the live total bank balance across all "Bank" mode contacts.
  static double calculateLiveBankBalance(List<LedgerContact> allContacts, Map<String, List<LedgerTransaction>> txnsByContact) {
    double total = 0;
    final banks = allContacts.where((c) => c.mode == ContactMode.bank).toList();
    for (final b in banks) {
      total += contactBalance(b, txnsByContact[b.id] ?? []);
    }
    return total;
  }
}

class ContactBreakdown {
  final double principalBalance;
  final double interestTotal;
  final double cumulativeLocked;

  ContactBreakdown({
    required this.principalBalance,
    required this.interestTotal,
    required this.cumulativeLocked,
  });

  double get netBalance {
    if (cumulativeLocked > 0) return cumulativeLocked;
    return principalBalance + interestTotal;
  }
}

class DashboardTotals {
  final double toReceive;
  final double toPay;
  DashboardTotals({required this.toReceive, required this.toPay});

  /// Net position: positive = overall profit/receivable, negative = overall loss/payable.
  double get net => toReceive - toPay;
}
