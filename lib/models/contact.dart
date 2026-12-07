import 'package:cloud_firestore/cloud_firestore.dart';

enum ContactMode { personal, business, bank }

class LedgerContact {
  final String id;
  final String name;
  final String phone;
  final ContactMode mode;
  final String? category; // e.g. "Supplier", "Friend", "Customer"
  final double openingBalance; // +ve = they owe you, -ve = you owe them
  final DateTime createdAt;
  final String? photoUrl;
  final String? linkedUid; // Target registered user UID for 2-way live sync
  final bool enableSync; // Whether 2-way live sync is enabled
  final String syncPermission; // 'both' (both edit) or 'creator_only' (owner edit only)
  final String? creatorUid; // UID of account owner/creator who created first

  LedgerContact({
    required this.id,
    required this.name,
    required this.phone,
    required this.mode,
    this.category,
    this.openingBalance = 0,
    required this.createdAt,
    this.photoUrl,
    this.linkedUid,
    this.enableSync = true,
    this.syncPermission = 'both',
    this.creatorUid,
  });

  bool get isLinked => linkedUid != null && linkedUid!.isNotEmpty;

  bool isReadOnlyFor(String currentUid) {
    if (!isLinked || !enableSync) return false;
    if (syncPermission == 'creator_only' && creatorUid != null && creatorUid != currentUid) {
      return true;
    }
    return false;
  }

  bool isPermissionEditableBy(String currentUid) {
    if (!isLinked) return true;
    if (creatorUid == null || creatorUid == currentUid) return true;
    return false;
  }

  Map<String, dynamic> toMap() => {
        'name': name,
        'phone': phone,
        'mode': mode.name,
        'category': category,
        'openingBalance': openingBalance,
        'createdAt': Timestamp.fromDate(createdAt),
        'photoUrl': photoUrl,
        'linkedUid': linkedUid,
        'enableSync': enableSync,
        'syncPermission': syncPermission,
        'creatorUid': creatorUid,
      };

  factory LedgerContact.fromMap(String id, Map<String, dynamic> map) {
    return LedgerContact(
      id: id,
      name: map['name'] ?? '',
      phone: map['phone'] ?? '',
      mode: ContactMode.values.firstWhere(
        (e) => e.name == (map['mode'] ?? 'personal'),
        orElse: () => ContactMode.personal,
      ),
      category: map['category'],
      openingBalance: (map['openingBalance'] ?? 0).toDouble(),
      createdAt: (map['createdAt'] as Timestamp?)?.toDate() ?? DateTime.now(),
      photoUrl: map['photoUrl'],
      linkedUid: map['linkedUid'],
      enableSync: map['enableSync'] ?? true,
      syncPermission: map['syncPermission'] ?? 'both',
      creatorUid: map['creatorUid'],
    );
  }
}
