import 'package:cloud_firestore/cloud_firestore.dart';

class UserProfile {
  final String uid;
  final String email;
  final String name;
  final String phone;
  final DateTime? premiumUntil;
  final String? pendingRequestPlan;
  final bool isLifetimePremium;

  UserProfile({
    required this.uid,
    required this.email,
    required this.name,
    this.phone = '',
    this.premiumUntil,
    this.pendingRequestPlan,
    this.isLifetimePremium = false,
  });

  bool get isPremiumActive => isLifetimePremium || (premiumUntil != null && premiumUntil!.isAfter(DateTime.now()));

  int get remainingDays {
    if (isLifetimePremium) return -1;
    if (premiumUntil == null) return 0;
    return premiumUntil!.difference(DateTime.now()).inDays.clamp(0, 99999);
  }

  String get premiumStatusText {
    if (isLifetimePremium) return 'Lifetime Unlimited Access';
    if (isPremiumActive) return '$remainingDays Days Remaining';
    return 'Free Account';
  }

  Map<String, dynamic> toMap() {
    return {
      'uid': uid,
      'email': email,
      'name': name,
      'phone': phone,
      'premiumUntil': premiumUntil != null ? Timestamp.fromDate(premiumUntil!) : null,
      'pendingRequestPlan': pendingRequestPlan,
      'isLifetimePremium': isLifetimePremium,
    };
  }

  factory UserProfile.fromMap(String id, Map<String, dynamic> map) {
    DateTime? exp;
    if (map['premiumUntil'] != null) {
      exp = (map['premiumUntil'] as Timestamp).toDate();
    } else if (map['isPremium'] == true) {
      exp = DateTime.now().add(const Duration(days: 365)); // Legacy fallback
    }

    return UserProfile(
      uid: id,
      email: map['email'] ?? '',
      name: map['name'] ?? 'User',
      phone: map['phone'] ?? '',
      premiumUntil: exp,
      pendingRequestPlan: map['pendingRequestPlan'],
      isLifetimePremium: map['isLifetimePremium'] == true,
    );
  }
}
