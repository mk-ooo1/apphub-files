import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import '../models/subscription_plan.dart';
import '../models/custom_admin_theme.dart';
import '../models/scheduled_push_notification.dart';

class AdminConfig {
  final bool isForceUpdateEnabled;
  final String targetVersion; // e.g. "1.0.0" or "2.1.0"
  final String updateMessage;
  final String updateUrl;
  final String adminEmail; // Configurable Admin Email
  final String adminPassword;
  final String upiId;
  final String adminWhatsApp;

  // 1. In-App Banner Announcement Settings
  final String broadcastMessage;
  final String broadcastSeverity; // 'info', 'warning', 'critical'
  final DateTime? broadcastStart;
  final DateTime? broadcastEnd;

  // 2. Push Notification Campaign Settings (Multi-Message & Multi-Time Schedule!)
  final bool isPushNotificationEnabled;
  final String notificationTitle;
  final String notificationMessage;
  final String notificationScheduleType; // 'immediate', 'daily_time'
  final String notificationDailyTime; // e.g. "09:00"
  final List<ScheduledPushNotification> scheduledPushNotifications;

  final List<SubscriptionPlan> plans;
  final List<CustomAdminTheme> customThemes;

  AdminConfig({
    this.isForceUpdateEnabled = false,
    this.targetVersion = '1.0.0',
    required this.updateMessage,
    required this.updateUrl,
    this.adminEmail = 'bg00998835@gmail.com',
    required this.adminPassword,
    required this.upiId,
    required this.adminWhatsApp,
    this.broadcastMessage = '',
    this.broadcastSeverity = 'info',
    this.broadcastStart,
    this.broadcastEnd,
    this.isPushNotificationEnabled = false,
    this.notificationTitle = '📢 App Notification',
    this.notificationMessage = '',
    this.notificationScheduleType = 'immediate',
    this.notificationDailyTime = '09:00',
    this.scheduledPushNotifications = const [],
    required this.plans,
    this.customThemes = const [],
  });

  bool get isBroadcastActive {
    if (broadcastMessage.trim().isEmpty) return false;
    final now = DateTime.now();
    if (broadcastStart != null && now.isBefore(broadcastStart!)) return false;
    if (broadcastEnd != null && now.isAfter(broadcastEnd!)) return false;
    return true;
  }

  bool get isPushNotificationActive {
    return isPushNotificationEnabled &&
        (notificationMessage.trim().isNotEmpty || scheduledPushNotifications.any((n) => n.isEnabled && n.body.trim().isNotEmpty));
  }

  factory AdminConfig.fromMap(Map<String, dynamic> map) {
    return AdminConfig(
      isForceUpdateEnabled: map['isForceUpdateEnabled'] == true,
      targetVersion: map['targetVersion'] ?? '1.0.0',
      updateMessage: map['updateMessage'] ?? 'New version available! Update now for best experience.',
      updateUrl: map['updateUrl'] ?? 'https://github.com/mk-ooo1/apphub-files/raw/main/money-manage/money-manage-latest.apk',
      adminEmail: map['adminEmail'] ?? 'bg00998835@gmail.com',
      adminPassword: map['adminPassword'] ?? 'admin123',
      upiId: map['upiId'] ?? 'your_upi_id@ybl',
      adminWhatsApp: map['adminWhatsApp'] ?? '919876543210',
      broadcastMessage: map['broadcastMessage'] ?? '',
      broadcastSeverity: map['broadcastSeverity'] ?? 'info',
      broadcastStart: (map['broadcastStart'] as Timestamp?)?.toDate(),
      broadcastEnd: (map['broadcastEnd'] as Timestamp?)?.toDate(),
      isPushNotificationEnabled: map['isPushNotificationEnabled'] == true,
      notificationTitle: map['notificationTitle'] ?? '📢 App Notification',
      notificationMessage: map['notificationMessage'] ?? '',
      notificationScheduleType: map['notificationScheduleType'] ?? 'immediate',
      notificationDailyTime: map['notificationDailyTime'] ?? '09:00',
      scheduledPushNotifications: map['scheduledPushNotifications'] != null
          ? (map['scheduledPushNotifications'] as List).map((n) => ScheduledPushNotification.fromMap(n)).toList()
          : [],
      plans: map['plans'] != null
          ? (map['plans'] as List).map((p) => SubscriptionPlan.fromMap(p)).toList()
          : [
              SubscriptionPlan(name: 'Monthly', days: 30, price: 99),
              SubscriptionPlan(name: 'Yearly', days: 365, price: 999),
            ],
      customThemes: map['customThemes'] != null
          ? (map['customThemes'] as List).map((t) => CustomAdminTheme.fromMap(t)).toList()
          : [],
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'isForceUpdateEnabled': isForceUpdateEnabled,
      'targetVersion': targetVersion,
      'updateMessage': updateMessage,
      'updateUrl': updateUrl,
      'adminEmail': adminEmail,
      'adminPassword': adminPassword,
      'upiId': upiId,
      'adminWhatsApp': adminWhatsApp,
      'broadcastMessage': broadcastMessage,
      'broadcastSeverity': broadcastSeverity,
      'broadcastStart': broadcastStart != null ? Timestamp.fromDate(broadcastStart!) : null,
      'broadcastEnd': broadcastEnd != null ? Timestamp.fromDate(broadcastEnd!) : null,
      'isPushNotificationEnabled': isPushNotificationEnabled,
      'notificationTitle': notificationTitle,
      'notificationMessage': notificationMessage,
      'notificationScheduleType': notificationScheduleType,
      'notificationDailyTime': notificationDailyTime,
      'scheduledPushNotifications': scheduledPushNotifications.map((n) => n.toMap()).toList(),
      'plans': plans.map((p) => p.toMap()).toList(),
      'customThemes': customThemes.map((t) => t.toMap()).toList(),
    };
  }
}

class AdminService {
  static final AdminService _instance = AdminService._internal();
  factory AdminService() => _instance;
  AdminService._internal();

  final _db = FirebaseFirestore.instance;

  DocumentReference<Map<String, dynamic>> get _configDoc =>
      _db.collection('admin').doc('config');

  Stream<AdminConfig> watchConfig() {
    return _configDoc.snapshots().map((snap) {
      if (!snap.exists || snap.data() == null) {
        return AdminConfig(
          isForceUpdateEnabled: false,
          targetVersion: '1.0.0',
          updateMessage: 'New version available! Update now for best experience.',
          updateUrl: 'https://github.com/mk-ooo1/apphub-files/raw/main/money-manage/money-manage-latest.apk',
          adminEmail: 'bg00998835@gmail.com',
          adminPassword: 'admin123',
          upiId: 'your_upi_id@ybl',
          adminWhatsApp: '919876543210',
          plans: [
            SubscriptionPlan(name: 'Monthly', days: 30, price: 99),
            SubscriptionPlan(name: 'Yearly', days: 365, price: 999),
          ],
          customThemes: [],
        );
      }
      return AdminConfig.fromMap(snap.data()!);
    });
  }

  Future<AdminConfig> getConfig() async {
    try {
      final snap = await _configDoc.get();
      if (!snap.exists || snap.data() == null) {
        return AdminConfig(
          isForceUpdateEnabled: false,
          targetVersion: '1.0.0',
          updateMessage: 'New version available! Update now for best experience.',
          updateUrl: 'https://github.com/mk-ooo1/apphub-files/raw/main/money-manage/money-manage-latest.apk',
          adminEmail: 'bg00998835@gmail.com',
          adminPassword: 'admin123',
          upiId: 'your_upi_id@ybl',
          adminWhatsApp: '919876543210',
          plans: [
            SubscriptionPlan(name: 'Monthly', days: 30, price: 99),
            SubscriptionPlan(name: 'Yearly', days: 365, price: 999),
          ],
          customThemes: [],
        );
      }
      return AdminConfig.fromMap(snap.data()!);
    } catch (e) {
      debugPrint('Error getting admin config: $e');
      return AdminConfig(
        isForceUpdateEnabled: false,
        targetVersion: '1.0.0',
        updateMessage: 'New version available! Update now for best experience.',
        updateUrl: 'https://github.com/mk-ooo1/apphub-files/raw/main/money-manage/money-manage-latest.apk',
        adminEmail: 'bg00998835@gmail.com',
        adminPassword: 'admin123',
        upiId: 'your_upi_id@ybl',
        adminWhatsApp: '919876543210',
        plans: [
          SubscriptionPlan(name: 'Monthly', days: 30, price: 99),
          SubscriptionPlan(name: 'Yearly', days: 365, price: 999),
        ],
        customThemes: [],
      );
    }
  }

  Future<void> updateConfig(AdminConfig config) async {
    try {
      await _configDoc.set(config.toMap(), SetOptions(merge: true));
    } catch (e) {
      debugPrint('Error updating admin config: $e');
      rethrow;
    }
  }

  /// Admin Inspection: Fetch document item counts for a specific user
  Future<Map<String, int>> getUserDataCounts(String targetUid) async {
    final userDoc = _db.collection('users').doc(targetUid);
    final stats = <String, int>{};

    try {
      final contacts = await userDoc.collection('contacts').get();
      stats['contacts'] = contacts.docs.length;

      final products = await userDoc.collection('products').get();
      stats['products'] = products.docs.length;

      final lists = await userDoc.collection('purchase_lists').get();
      stats['purchase_lists'] = lists.docs.length;

      final fds = await userDoc.collection('fixed_deposits').get();
      stats['fixed_deposits'] = fds.docs.length;
    } catch (e) {
      debugPrint('Error inspecting user data counts: $e');
    }

    return stats;
  }

  /// Admin Action: Wipe all data subcollections for a target user
  Future<void> adminWipeUserData(String targetUid) async {
    final userDoc = _db.collection('users').doc(targetUid);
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
}
