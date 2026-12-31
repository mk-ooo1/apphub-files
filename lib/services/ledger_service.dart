import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:uuid/uuid.dart';
import '../models/contact.dart';
import '../models/ledger_transaction.dart';
import '../models/user_profile.dart';
import 'notification_service.dart';

/// Central data access layer with 2-Way Shared Live Ledger Synchronization.
class LedgerService {
  final _db = FirebaseFirestore.instance;
  final _uuid = const Uuid();

  String get _uid => FirebaseAuth.instance.currentUser?.uid ?? 'local';

  CollectionReference<Map<String, dynamic>> get _contacts =>
      _db.collection('users').doc(_uid).collection('contacts');

  CollectionReference<Map<String, dynamic>> get _txns =>
      _db.collection('users').doc(_uid).collection('transactions');

  // ---------- User Profile ----------

  Stream<UserProfile?> watchCurrentUserProfile() {
    return _db.collection('users').doc(_uid).snapshots().map((snap) {
      if (!snap.exists || snap.data() == null) return null;
      return UserProfile.fromMap(snap.id, snap.data()!);
    });
  }

  Future<void> createUserProfile(User user) async {
    final docRef = _db.collection('users').doc(user.uid);
    final snap = await docRef.get();
    if (!snap.exists) {
      await docRef.set({
        'uid': user.uid,
        'email': user.email ?? '',
        'name': user.displayName ?? 'User',
        'phone': user.phoneNumber ?? '',
        'createdAt': FieldValue.serverTimestamp(),
      });
    }
  }

  Stream<List<UserProfile>> watchAllUserProfiles() {
    return _db.collection('users').snapshots().map((snap) {
      final List<UserProfile> profiles = [];
      for (final doc in snap.docs) {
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
      'pendingRequestPlan': FieldValue.delete(),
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
      }
    }

    final newExp = currentExp.add(Duration(days: days));
    await docRef.update({
      'premiumUntil': Timestamp.fromDate(newExp),
      'isPremium': FieldValue.delete(),
      'pendingRequestPlan': FieldValue.delete(),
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
    final clean = phone.trim().replaceAll(' ', '').replaceAll('-', '');
    if (clean.isEmpty) {
      await _db.collection('users').doc(_uid).set({'phone': ''}, SetOptions(merge: true));
      return;
    }

    final usersSnap = await _db.collection('users').get();
    for (final doc in usersSnap.docs) {
      if (doc.id == _uid) continue;
      final data = doc.data();
      final existingPhone = (data['phone'] as String? ?? '').replaceAll(' ', '').replaceAll('-', '').trim();
      if (existingPhone.isNotEmpty && existingPhone.toLowerCase() == clean.toLowerCase()) {
        throw Exception('This mobile number ($phone) is already registered to another account.');
      }
    }

    await _db.collection('users').doc(_uid).set({
      'phone': clean,
    }, SetOptions(merge: true));
  }

  // ---------- Contacts ----------

  Future<String> addContact(LedgerContact c) async {
    final id = c.id.isNotEmpty ? c.id : _uuid.v4();
    final double initialOpeningBal = c.openingBalance;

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
      openingBalance: 0,
      createdAt: c.createdAt,
      photoUrl: c.photoUrl,
      linkedUid: matchedUid ?? c.linkedUid,
      enableSync: c.enableSync,
      syncPermission: c.syncPermission,
      creatorUid: c.creatorUid ?? _uid,
    );

    await _contacts.doc(id).set(newContact.toMap());

    // If opening balance was entered, create an actual editable/deletable transaction entry!
    if (initialOpeningBal != 0) {
      try {
        final openingTxn = LedgerTransaction(
          id: _uuid.v4(),
          contactId: id,
          amount: initialOpeningBal.abs(),
          direction: initialOpeningBal > 0 ? TxnDirection.gave : TxnDirection.got,
          type: TransactionType.principal,
          note: 'Opening Balance',
          date: c.createdAt,
          senderUid: _uid,
        );
        await addTransaction(openingTxn);
      } catch (e) {
        debugPrint('Error creating opening balance transaction: $e');
      }
    }

    if (newContact.linkedUid != null && newContact.enableSync) {
      try {
        final currentUserDoc = await _db.collection('users').doc(_uid).get();
        final currentName = currentUserDoc.data()?['name'] ?? 'User';
        final currentPhone = (currentUserDoc.data()?['phone'] as String? ?? '').isNotEmpty
            ? currentUserDoc.data()!['phone']
            : (currentUserDoc.data()?['email'] ?? '');

        await _db.collection('synced_ledgers').doc(id).set({
          'syncedId': id,
          'participantUids': [_uid, newContact.linkedUid],
          'userNames': { _uid: currentName, newContact.linkedUid: c.name },
          'userPhones': { _uid: currentPhone, newContact.linkedUid: c.phone },
          'enableSync': c.enableSync,
          'syncPermission': c.syncPermission,
          'creatorUid': _uid,
          'updatedAt': FieldValue.serverTimestamp(),
        }, SetOptions(merge: true));
      } catch (e) {
        debugPrint('Error writing shared synced ledger: $e');
      }
    }

    return id;
  }

  Future<void> updateContact(LedgerContact c) async {
    String? matchedUid = c.linkedUid;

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
      openingBalance: 0,
      createdAt: c.createdAt,
      photoUrl: c.photoUrl,
      linkedUid: matchedUid,
      enableSync: c.enableSync,
      syncPermission: c.syncPermission,
      creatorUid: c.creatorUid ?? _uid,
    );

    await _contacts.doc(c.id).set(updatedContact.toMap(), SetOptions(merge: true));

    if (updatedContact.linkedUid != null && updatedContact.enableSync) {
      try {
        final currentUserDoc = await _db.collection('users').doc(_uid).get();
        final currentName = currentUserDoc.data()?['name'] ?? 'User';
        final currentPhone = (currentUserDoc.data()?['phone'] as String? ?? '').isNotEmpty
            ? currentUserDoc.data()!['phone']
            : (currentUserDoc.data()?['email'] ?? '');

        final isCreator = updatedContact.creatorUid == _uid;

        final updateData = <String, dynamic>{
          'syncedId': c.id,
          'participantUids': [_uid, updatedContact.linkedUid],
          'userNames.$_uid': currentName,
          'userNames.${updatedContact.linkedUid}': c.name,
          'userPhones.$_uid': currentPhone,
          'userPhones.${updatedContact.linkedUid}': c.phone,
          'updatedAt': FieldValue.serverTimestamp(),
        };

        if (isCreator) {
          updateData['enableSync'] = c.enableSync;
          updateData['syncPermission'] = c.syncPermission;
          updateData['creatorUid'] = _uid;
        }

        await _db.collection('synced_ledgers').doc(c.id).set(updateData, SetOptions(merge: true));
      } catch (e) {
        debugPrint('Error updating 2-way shared ledger: $e');
      }
    }
  }

  Future<void> deleteContact(String contactId) async {
    final contactDoc = await _contacts.doc(contactId).get();
    bool is2WaySynced = false;
    String? creatorUid;

    if (contactDoc.exists && contactDoc.data() != null) {
      final contact = LedgerContact.fromMap(contactDoc.id, contactDoc.data()!);
      is2WaySynced = contact.isLinked && contact.enableSync;
      creatorUid = contact.creatorUid;

      if (contact.isReadOnlyFor(_uid)) {
        throw Exception('🔒 Action Blocked: This 2-way synced account is managed by the account owner. Only the owner can delete this account.');
      }
    }

    final batch = _db.batch();

    batch.delete(_contacts.doc(contactId));
    final txns = await _txns.where('contactId', isEqualTo: contactId).get();
    for (final doc in txns.docs) {
      try {
        await NotificationService().cancelReminder(doc.id.hashCode);
      } catch (_) {}
      batch.delete(doc.reference);
    }

    // ONLY query synced_ledgers if the contact IS actually 2-way synced!
    if (is2WaySynced) {
      try {
        final syncedDocRef = _db.collection('synced_ledgers').doc(contactId);
        final syncedSnap = await syncedDocRef.get();

        if (syncedSnap.exists && syncedSnap.data() != null) {
          final sData = syncedSnap.data()!;
          creatorUid ??= sData['creatorUid'];
          final List participants = sData['participantUids'] ?? [];

          final bool enableSync = sData['enableSync'] ?? true;
          final String syncPerm = sData['syncPermission'] ?? 'both';
          if (enableSync && syncPerm == 'creator_only' && creatorUid != null && creatorUid != _uid) {
            throw Exception('🔒 Action Blocked: This 2-way synced account is managed by the account owner. Only the owner can delete this account.');
          }

          final sharedTxns = await syncedDocRef.collection('transactions').get();
          for (final doc in sharedTxns.docs) {
            try {
              await NotificationService().cancelReminder(doc.id.hashCode);
            } catch (_) {}
            batch.delete(doc.reference);
          }

          batch.delete(syncedDocRef);

          for (final partUid in participants) {
            final pStr = partUid.toString();
            final partContactRef = _db.collection('users').doc(pStr).collection('contacts').doc(contactId);
            batch.delete(partContactRef);

            final partTxns = await _db.collection('users').doc(pStr).collection('transactions').where('contactId', isEqualTo: contactId).get();
            for (final tDoc in partTxns.docs) {
              batch.delete(tDoc.reference);
            }
          }
        }
      } catch (e) {
        if (e.toString().contains('Action Blocked')) rethrow;
        debugPrint('Error deleting shared 2-way ledger and participant copies: $e');
      }
    }

    await batch.commit();
  }

  /// Real-time combined stream listening LIVE to both local contacts AND shared synced ledgers!
  Stream<List<LedgerContact>> watchContacts() {
    final controller = StreamController<List<LedgerContact>>();

    List<LedgerContact> lastLocal = [];
    List<QueryDocumentSnapshot<Map<String, dynamic>>> lastSynced = [];

    void emitCombined() {
      final combinedMap = <String, LedgerContact>{};

      for (final c in lastLocal) {
        combinedMap[c.id] = c;
      }

      for (final doc in lastSynced) {
        final data = doc.data();
        final String syncedId = doc.id;
        final List participants = data['participantUids'] ?? [];
        final String otherUid = participants.firstWhere((id) => id != _uid, orElse: () => '');
        if (otherUid.isEmpty) continue;

        final Map userNames = data['userNames'] ?? {};
        final Map userPhones = data['userPhones'] ?? {};

        final existingKey = combinedMap.keys.firstWhere(
          (k) => k == syncedId || combinedMap[k]!.id == syncedId,
          orElse: () => '',
        );

        if (existingKey.isNotEmpty) {
          final existing = combinedMap[existingKey]!;
          combinedMap[existingKey] = LedgerContact(
            id: existing.id,
            name: existing.name,
            phone: existing.phone,
            mode: existing.mode,
            category: existing.category,
            openingBalance: existing.openingBalance,
            createdAt: existing.createdAt,
            photoUrl: existing.photoUrl,
            linkedUid: otherUid,
            enableSync: data['enableSync'] ?? true,
            syncPermission: data['syncPermission'] ?? 'both',
            creatorUid: data['creatorUid'],
          );
        } else {
          final otherName = userNames[otherUid] ?? 'Synced Contact';
          final otherPhone = userPhones[otherUid] ?? '';
          combinedMap[syncedId] = LedgerContact(
            id: syncedId,
            name: otherName,
            phone: otherPhone,
            mode: ContactMode.personal,
            category: '2-Way Synced Account',
            openingBalance: 0,
            createdAt: (data['updatedAt'] as Timestamp?)?.toDate() ?? DateTime.now(),
            linkedUid: otherUid,
            enableSync: data['enableSync'] ?? true,
            syncPermission: data['syncPermission'] ?? 'both',
            creatorUid: data['creatorUid'],
          );
        }
      }

      final list = combinedMap.values.toList();
      list.sort((a, b) => b.createdAt.compareTo(a.createdAt));
      if (!controller.isClosed) {
        controller.add(list);
      }
    }

    StreamSubscription? sub1;
    StreamSubscription? sub2;

    controller.onListen = () {
      sub1 = _contacts.snapshots().listen((snap) {
        lastLocal = snap.docs.map((d) => LedgerContact.fromMap(d.id, d.data())).toList();
        emitCombined();
      });

      sub2 = _db
          .collection('synced_ledgers')
          .where('participantUids', arrayContains: _uid)
          .snapshots()
          .listen((snap) {
        lastSynced = snap.docs;
        emitCombined();
      });
    };

    controller.onCancel = () {
      sub1?.cancel();
      sub2?.cancel();
      controller.close();
    };

    return controller.stream;
  }

  // ---------- Transactions ----------

  Future<String> addTransaction(LedgerTransaction t) async {
    final contactDoc = await _contacts.doc(t.contactId).get();
    LedgerContact? contact;
    if (contactDoc.exists && contactDoc.data() != null) {
      contact = LedgerContact.fromMap(contactDoc.id, contactDoc.data()!);
      if (contact.isReadOnlyFor(_uid)) {
        throw Exception('ReadOnly: Only the account owner can add entries to this account.');
      }
    }

    final id = t.id.isNotEmpty ? t.id : _uuid.v4();
    final txnWithSender = LedgerTransaction(
      id: id,
      contactId: t.contactId,
      amount: t.amount,
      direction: t.direction,
      type: t.type,
      note: t.note,
      date: t.date,
      reminderAt: t.reminderAt,
      reminderRepeat: t.reminderRepeat,
      reminderFired: t.reminderFired,
      photoUrl: t.photoUrl,
      isLocked: t.isLocked,
      senderUid: t.senderUid ?? _uid,
    );

    await _txns.doc(id).set(txnWithSender.toMap());

    try {
      final syncedId = t.contactId;
      await _db
          .collection('synced_ledgers')
          .doc(syncedId)
          .collection('transactions')
          .doc(id)
          .set({
        'id': id,
        'senderUid': _uid,
        'contactId': t.contactId,
        'amount': t.amount,
        'direction': t.direction.name,
        'type': t.type.name,
        'date': Timestamp.fromDate(t.date),
        'note': t.note,
        'isLocked': t.isLocked,
      }, SetOptions(merge: true));
    } catch (e) {
      debugPrint('Error writing to shared synced_ledgers transaction: $e');
    }

    return id;
  }

  Future<void> updateTransaction(LedgerTransaction t) async {
    final contactDoc = await _contacts.doc(t.contactId).get();
    LedgerContact? contact;
    if (contactDoc.exists && contactDoc.data() != null) {
      contact = LedgerContact.fromMap(contactDoc.id, contactDoc.data()!);
      if (contact.isReadOnlyFor(_uid)) {
        throw Exception('ReadOnly: Only the account owner can edit entries in this account.');
      }
    }

    if (t.reminderAt == null || t.reminderRepeat == ReminderRepeat.none) {
      try {
        await NotificationService().cancelReminder(t.id.hashCode);
      } catch (_) {}
    }

    await _txns.doc(t.id).update(t.toMap());

    try {
      final syncedId = t.contactId;
      await _db
          .collection('synced_ledgers')
          .doc(syncedId)
          .collection('transactions')
          .doc(t.id)
          .set({
        'id': t.id,
        'senderUid': _uid,
        'amount': t.amount,
        'direction': t.direction.name,
        'type': t.type.name,
        'date': Timestamp.fromDate(t.date),
        'note': t.note,
        'isLocked': t.isLocked,
      }, SetOptions(merge: true));
    } catch (e) {
      debugPrint('Error updating shared 2-way transaction: $e');
    }
  }

  Future<void> deleteTransaction(String id) async {
    try {
      await NotificationService().cancelReminder(id.hashCode);
    } catch (_) {}

    try {
      final txnDoc = await _txns.doc(id).get();
      if (txnDoc.exists && txnDoc.data() != null) {
        final txn = LedgerTransaction.fromMap(txnDoc.id, txnDoc.data()!);

        if (!txn.canDelete(_uid)) {
          throw Exception('🔒 Action Blocked: You can only delete transaction entries created by yourself.');
        }

        final contactDoc = await _contacts.doc(txn.contactId).get();
        if (contactDoc.exists && contactDoc.data() != null) {
          final contact = LedgerContact.fromMap(contactDoc.id, contactDoc.data()!);
          if (contact.isReadOnlyFor(_uid)) {
            throw Exception('ReadOnly: Only the account owner can delete entries in this account.');
          }

          final syncedId = txn.contactId;
          await _db
              .collection('synced_ledgers')
              .doc(syncedId)
              .collection('transactions')
              .doc(id)
              .delete();
        }
      }
    } catch (e) {
      if (e.toString().contains('Action Blocked') || e.toString().contains('ReadOnly')) {
        rethrow;
      }
      debugPrint('Error deleting shared 2-way transaction: $e');
    }

    await _txns.doc(id).delete();
  }

  Future<void> clearAllTransactionsForContact(String contactId) async {
    final contactDoc = await _contacts.doc(contactId).get();
    if (contactDoc.exists && contactDoc.data() != null) {
      final contact = LedgerContact.fromMap(contactDoc.id, contactDoc.data()!);
      if (contact.isReadOnlyFor(_uid)) {
        throw Exception('ReadOnly: Only the account owner can clear transactions in this account.');
      }
    }

    final batch = _db.batch();

    final txns = await _txns.where('contactId', isEqualTo: contactId).get();
    for (final doc in txns.docs) {
      try {
        await NotificationService().cancelReminder(doc.id.hashCode);
      } catch (_) {}
      batch.delete(doc.reference);
    }

    try {
      final sharedTxns = await _db.collection('synced_ledgers').doc(contactId).collection('transactions').get();
      for (final doc in sharedTxns.docs) {
        final data = doc.data();
        final String senderUid = data['senderUid'] ?? '';
        if (senderUid.isEmpty || senderUid == _uid) {
          try {
            await NotificationService().cancelReminder(doc.id.hashCode);
          } catch (_) {}
          batch.delete(doc.reference);
        }
      }
    } catch (e) {
      debugPrint('Error clearing shared 2-way transactions: $e');
    }

    await batch.commit();
  }

  Future<void> deleteAllUserData() async {
    final userDoc = _db.collection('users').doc(_uid);
    final collections = [
      'contacts',
      'transactions',
      'products',
      'stock_logs',
      'purchase_lists',
      'fixed_deposits',
      'cashflow',
      'daybooks',
    ];

    for (final collName in collections) {
      try {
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
      } catch (e) {
        debugPrint('Error purging $collName subcollection: $e');
      }
    }

    try {
      await NotificationService().cancelAllNotifications();
    } catch (e) {
      debugPrint('Error canceling all notifications on clear data: $e');
    }
  }

  Stream<List<LedgerTransaction>> watchTransactionsForContact(String contactId) {
    final controller = StreamController<List<LedgerTransaction>>();

    List<LedgerTransaction> lastLocal = [];
    List<QueryDocumentSnapshot<Map<String, dynamic>>> lastShared = [];

    final syncedId = contactId;

    void emitCombined() {
      final Map<String, LedgerTransaction> combined = {};

      for (final t in lastLocal) {
        combined[t.id] = t;
      }

      for (final doc in lastShared) {
        final data = doc.data();
        final String txnId = doc.id;
        final String senderUid = data['senderUid'] ?? '';
        final double amount = (data['amount'] ?? 0.0).toDouble();
        final String rawDir = data['direction'] ?? 'gave';
        final String rawType = data['type'] ?? 'principal';

        final isSender = senderUid == _uid;
        final TxnDirection dir = isSender
            ? (rawDir == 'got' ? TxnDirection.got : TxnDirection.gave)
            : (rawDir == 'got' ? TxnDirection.gave : TxnDirection.got);

        final txnDate = (data['date'] as Timestamp?)?.toDate() ?? DateTime.now();

        combined[txnId] = LedgerTransaction(
          id: txnId,
          contactId: contactId,
          amount: amount,
          direction: dir,
          type: rawType == 'interest' ? TransactionType.interest : TransactionType.principal,
          date: txnDate,
          note: data['note'],
          isLocked: data['isLocked'] == true,
          senderUid: senderUid,
        );
      }

      final list = combined.values.toList();
      list.sort((a, b) => b.date.compareTo(a.date));
      if (!controller.isClosed) {
        controller.add(list);
      }
    }

    StreamSubscription? sub1;
    StreamSubscription? sub2;

    controller.onListen = () {
      sub1 = _txns.where('contactId', isEqualTo: contactId).snapshots().listen((snap) {
        lastLocal = snap.docs.map((d) => LedgerTransaction.fromMap(d.id, d.data())).toList();
        emitCombined();
      });

      sub2 = _db
          .collection('synced_ledgers')
          .doc(syncedId)
          .collection('transactions')
          .snapshots()
          .listen((snap) {
        lastShared = snap.docs;
        emitCombined();
      });
    };

    controller.onCancel = () {
      sub1?.cancel();
      sub2?.cancel();
      controller.close();
    };

    return controller.stream;
  }

  /// Real-time combined stream listening LIVE to both local transactions AND shared synced transactions!
  Stream<List<LedgerTransaction>> watchAllTransactions() {
    final controller = StreamController<List<LedgerTransaction>>();

    List<LedgerTransaction> lastLocal = [];
    Map<String, List<LedgerTransaction>> lastSyncedByLedger = {};

    void emitCombined() {
      final Map<String, LedgerTransaction> combinedMap = {};

      for (final t in lastLocal) {
        combinedMap[t.id] = t;
      }

      for (final txnsList in lastSyncedByLedger.values) {
        for (final t in txnsList) {
          combinedMap[t.id] = t;
        }
      }

      final list = combinedMap.values.toList();
      list.sort((a, b) => b.date.compareTo(a.date));
      if (!controller.isClosed) {
        controller.add(list);
      }
    }

    StreamSubscription? sub1;
    StreamSubscription? sub2;

    controller.onListen = () {
      sub1 = _txns.snapshots().listen((snap) {
        lastLocal = snap.docs.map((d) => LedgerTransaction.fromMap(d.id, d.data())).toList();
        emitCombined();
      });

      sub2 = _db
          .collection('synced_ledgers')
          .where('participantUids', arrayContains: _uid)
          .snapshots()
          .listen((syncedLedgerSnap) {
        for (final doc in syncedLedgerSnap.docs) {
          final String syncedId = doc.id;
          doc.reference.collection('transactions').snapshots().listen((txnSnap) {
            final List<LedgerTransaction> list = [];
            for (final tDoc in txnSnap.docs) {
              final data = tDoc.data();
              final String txnId = tDoc.id;
              final String senderUid = data['senderUid'] ?? '';
              final double amount = (data['amount'] ?? 0.0).toDouble();
              final String rawDir = data['direction'] ?? 'gave';
              final String rawType = data['type'] ?? 'principal';

              final isSender = senderUid == _uid;
              final TxnDirection dir = isSender
                  ? (rawDir == 'got' ? TxnDirection.got : TxnDirection.gave)
                  : (rawDir == 'got' ? TxnDirection.gave : TxnDirection.got);

              final txnDate = (data['date'] as Timestamp?)?.toDate() ?? DateTime.now();

              list.add(LedgerTransaction(
                id: txnId,
                contactId: syncedId,
                amount: amount,
                direction: dir,
                type: rawType == 'interest' ? TransactionType.interest : TransactionType.principal,
                date: txnDate,
                note: data['note'],
                isLocked: data['isLocked'] == true,
                senderUid: senderUid,
              ));
            }
            lastSyncedByLedger[syncedId] = list;
            emitCombined();
          });
        }
      });
    };

    controller.onCancel = () {
      sub1?.cancel();
      sub2?.cancel();
      controller.close();
    };

    return controller.stream;
  }

  Stream<List<LedgerTransaction>> watchPendingReminders() {
    return watchAllTransactions().map((allTxns) {
      final filtered = allTxns.where((t) {
        if (t.reminderAt == null) return false;
        if (t.reminderRepeat != ReminderRepeat.none) return true;
        return t.reminderAt!.isAfter(DateTime.now().subtract(const Duration(days: 1)));
      }).toList();

      filtered.sort((a, b) => a.reminderAt!.compareTo(b.reminderAt!));
      return filtered;
    });
  }

  // ---------- Balance / profit-loss math ----------

  static double contactBalance(LedgerContact contact, List<LedgerTransaction> txns) {
    return getContactBreakdown(contact, txns).netBalance;
  }

  static ContactBreakdown getContactBreakdown(LedgerContact contact, List<LedgerTransaction> txns) {
    double p = contact.openingBalance;
    double i = 0;
    double cumulativeLocked = 0;

    for (final t in txns) {
      final double amt = t.signedAmount;
      if (t.type == TransactionType.interest) {
        i += (t.direction == TxnDirection.got ? t.amount : -t.amount);
      } else {
        if (contact.mode == ContactMode.bank) {
          p += (t.direction == TxnDirection.got ? t.amount : -t.amount);
        } else {
          p += amt;
        }
      }

      if (t.isLocked) {
        cumulativeLocked = p + i;
      }
    }

    return ContactBreakdown(
      principalBalance: p,
      interestTotal: i,
      cumulativeLocked: cumulativeLocked,
    );
  }

  static DashboardTotals dashboardTotals(
    List<LedgerContact> contacts,
    Map<String, List<LedgerTransaction>> txnsByContact,
  ) {
    double toReceive = 0;
    double toPay = 0;

    for (final c in contacts) {
      if (c.mode == ContactMode.bank) continue;

      final contactTxns = (txnsByContact[c.id] ?? []) + (c.linkedUid != null ? (txnsByContact[c.linkedUid!] ?? []) : []);
      final bal = contactBalance(c, contactTxns);
      if (bal > 0) {
        toReceive += bal;
      } else if (bal < 0) {
        toPay += bal.abs();
      }
    }

    return DashboardTotals(toReceive: toReceive, toPay: toPay);
  }

  static Map<String, double> contactBreakdown(
    List<LedgerContact> contacts,
    Map<String, List<LedgerTransaction>> txnsByContact,
  ) {
    final breakdown = <String, double>{};
    for (final c in contacts) {
      final contactTxns = (txnsByContact[c.id] ?? []) + (c.linkedUid != null ? (txnsByContact[c.linkedUid!] ?? []) : []);
      final bal = contactBalance(c, contactTxns);
      if (bal != 0) {
        breakdown[c.name] = bal;
      }
    }
    return breakdown;
  }

  static double calculateLiveBankBalance(List<LedgerContact> allContacts, Map<String, List<LedgerTransaction>> txnsByContact) {
    double total = 0;
    final banks = allContacts.where((c) => c.mode == ContactMode.bank).toList();
    for (final b in banks) {
      final contactTxns = (txnsByContact[b.id] ?? []) + (b.linkedUid != null ? (txnsByContact[b.linkedUid!] ?? []) : []);
      total += contactBalance(b, contactTxns);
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

  double get net => toReceive - toPay;
}
