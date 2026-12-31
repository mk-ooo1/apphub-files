import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/timezone.dart' as tz;
import 'package:timezone/data/latest_all.dart' as tzdata;
import 'package:permission_handler/permission_handler.dart';
import '../models/ledger_transaction.dart';
import '../models/scheduled_push_notification.dart';

class NotificationService {
  static final NotificationService _instance = NotificationService._internal();
  factory NotificationService() => _instance;
  NotificationService._internal();

  final _plugin = FlutterLocalNotificationsPlugin();
  Completer<void>? _initCompleter;

  static const int adminInstantNotifId = 888888;
  static const int adminDailyNotifStartId = 888880;
  static const int adminDailyNotifEndId = 888899;

  Future<void> init({String timeZoneName = 'Asia/Kolkata'}) async {
    if (_initCompleter != null) return _initCompleter!.future;
    _initCompleter = Completer<void>();

    try {
      tzdata.initializeTimeZones();
      tz.setLocalLocation(tz.getLocation(timeZoneName));

      const androidInit = AndroidInitializationSettings('ic_notification');
      const iosInit = DarwinInitializationSettings(
        requestAlertPermission: true,
        requestBadgePermission: true,
        requestSoundPermission: true,
      );
      const settings = InitializationSettings(android: androidInit, iOS: iosInit);

      await _plugin.initialize(
        settings,
        onDidReceiveNotificationResponse: (details) {
          debugPrint('Notification clicked: ${details.payload}');
        },
      );

      if (defaultTargetPlatform == TargetPlatform.android) {
        final androidPlugin = _plugin.resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();
        await androidPlugin?.requestNotificationsPermission();

        // Delete legacy channels from old test versions to kill any ghost alarms!
        try {
          await androidPlugin?.deleteNotificationChannel('money_manage_admin_announcements_v1');
          await androidPlugin?.deleteNotificationChannel('money_manage_daily_announcements_v1');
        } catch (_) {}
      }
      
      _initCompleter!.complete();
    } catch (e) {
      debugPrint('Notification init error: $e');
      _initCompleter!.complete();
    }
  }

  Future<bool> canScheduleExactAlarms() async {
    if (defaultTargetPlatform == TargetPlatform.android) {
      return await Permission.scheduleExactAlarm.isGranted;
    }
    return true;
  }

  Future<void> cancelAdminAnnouncementNotifications() async {
    await init();
    await _plugin.cancel(adminInstantNotifId);
    for (int id = adminDailyNotifStartId; id <= adminDailyNotifEndId; id++) {
      await _plugin.cancel(id);
    }
  }

  Future<void> cancelAllNotifications() async {
    await init();
    await _plugin.cancelAll();
  }

  Future<void> showAdminAnnouncementNotification({
    required String title,
    required String body,
  }) async {
    await init();

    await _plugin.show(
      adminInstantNotifId,
      title,
      body,
      const NotificationDetails(
        android: AndroidNotificationDetails(
          'money_manage_admin_announcements_v5',
          'Admin Announcements',
          channelDescription: 'Notifications for broadcast admin announcements & alerts',
          importance: Importance.max,
          priority: Priority.high,
          enableVibration: true,
          playSound: true,
          icon: 'ic_notification',
        ),
        iOS: DarwinNotificationDetails(
          presentAlert: true,
          presentBadge: true,
          presentSound: true,
        ),
      ),
      payload: 'broadcast_announcement',
    );
  }

  Future<void> scheduleDailyAdminAnnouncementNotification({
    required String title,
    required String body,
    required int hour,
    required int minute,
  }) async {
    await init();

    for (int id = adminDailyNotifStartId; id <= adminDailyNotifEndId; id++) {
      await _plugin.cancel(id);
    }

    final now = DateTime.now();
    var scheduledDate = DateTime(now.year, now.month, now.day, hour, minute);
    if (scheduledDate.isBefore(now)) {
      scheduledDate = scheduledDate.add(const Duration(days: 1));
    }

    bool useExact = true;
    if (defaultTargetPlatform == TargetPlatform.android) {
      final status = await Permission.scheduleExactAlarm.status;
      if (status.isDenied || status.isPermanentlyDenied) {
        final result = await Permission.scheduleExactAlarm.request();
        useExact = result.isGranted;
      } else {
        useExact = status.isGranted;
      }
    }

    final scheduleMode = useExact
        ? AndroidScheduleMode.exactAllowWhileIdle
        : AndroidScheduleMode.inexactAllowWhileIdle;

    await _plugin.zonedSchedule(
      adminDailyNotifStartId,
      title,
      body,
      tz.TZDateTime.from(scheduledDate, tz.local),
      const NotificationDetails(
        android: AndroidNotificationDetails(
          'money_manage_daily_announcements_v5',
          'Daily Admin Announcements',
          channelDescription: 'Daily scheduled admin notifications & alerts',
          importance: Importance.max,
          priority: Priority.high,
          enableVibration: true,
          playSound: true,
          icon: 'ic_notification',
        ),
        iOS: DarwinNotificationDetails(
          presentAlert: true,
          presentBadge: true,
          presentSound: true,
        ),
      ),
      androidScheduleMode: scheduleMode,
      uiLocalNotificationDateInterpretation: UILocalNotificationDateInterpretation.absoluteTime,
      matchDateTimeComponents: DateTimeComponents.time,
      payload: 'daily_broadcast_announcement',
    );
  }

  Future<void> scheduleMultipleDailyAdminNotifications(List<ScheduledPushNotification> notifications) async {
    await init();

    for (int id = adminDailyNotifStartId; id <= adminDailyNotifEndId; id++) {
      await _plugin.cancel(id);
    }

    int slotIdx = 0;
    for (final notif in notifications) {
      if (!notif.isEnabled || notif.body.trim().isEmpty) continue;

      final parts = notif.dailyTime.split(':');
      if (parts.length != 2) continue;

      final h = int.tryParse(parts[0]) ?? 9;
      final m = int.tryParse(parts[1]) ?? 0;

      final now = DateTime.now();
      var scheduledDate = DateTime(now.year, now.month, now.day, h, m);
      if (scheduledDate.isBefore(now)) {
        scheduledDate = scheduledDate.add(const Duration(days: 1));
      }

      bool useExact = true;
      if (defaultTargetPlatform == TargetPlatform.android) {
        final status = await Permission.scheduleExactAlarm.status;
        if (status.isDenied || status.isPermanentlyDenied) {
          final result = await Permission.scheduleExactAlarm.request();
          useExact = result.isGranted;
        } else {
          useExact = status.isGranted;
        }
      }

      final scheduleMode = useExact
          ? AndroidScheduleMode.exactAllowWhileIdle
          : AndroidScheduleMode.inexactAllowWhileIdle;

      final int notifId = adminDailyNotifStartId + slotIdx;
      slotIdx++;

      if (notifId > adminDailyNotifEndId) break;

      await _plugin.zonedSchedule(
        notifId,
        notif.title.trim().isEmpty ? '📢 App Notification' : notif.title.trim(),
        notif.body.trim(),
        tz.TZDateTime.from(scheduledDate, tz.local),
        const NotificationDetails(
          android: AndroidNotificationDetails(
            'money_manage_daily_announcements_v5',
            'Daily Admin Announcements',
            channelDescription: 'Daily scheduled admin notifications & alerts',
            importance: Importance.max,
            priority: Priority.high,
            enableVibration: true,
            playSound: true,
            icon: 'ic_notification',
          ),
          iOS: DarwinNotificationDetails(
            presentAlert: true,
            presentBadge: true,
            presentSound: true,
          ),
        ),
        androidScheduleMode: scheduleMode,
        uiLocalNotificationDateInterpretation: UILocalNotificationDateInterpretation.absoluteTime,
        matchDateTimeComponents: DateTimeComponents.time,
        payload: 'daily_broadcast_announcement',
      );
    }
  }

  Future<void> scheduleTransactionReminder({
    required String txnId,
    required String contactName,
    required double amount,
    required TxnDirection direction,
    required DateTime dateTime,
    ReminderRepeat repeat = ReminderRepeat.none,
  }) async {
    await init();
    
    bool useExact = true;
    if (defaultTargetPlatform == TargetPlatform.android) {
      final status = await Permission.scheduleExactAlarm.status;
      if (status.isDenied || status.isPermanentlyDenied) {
        final result = await Permission.scheduleExactAlarm.request();
        useExact = result.isGranted;
      } else {
        useExact = status.isGranted;
      }
    }

    final scheduleMode = useExact 
        ? AndroidScheduleMode.exactAllowWhileIdle 
        : AndroidScheduleMode.inexactAllowWhileIdle;

    final int id = (txnId.hashCode).abs();
    
    final verb = direction == TxnDirection.gave ? 'collect from' : 'pay';
    final title = 'Payment Reminder: $contactName';
    final body = 'Time to $verb $contactName: ₹${amount.toStringAsFixed(2)}';

    DateTime scheduledDate = dateTime;
    final now = DateTime.now();

    if (scheduledDate.isBefore(now)) {
      if (scheduledDate.isAfter(now.subtract(const Duration(seconds: 10)))) {
        scheduledDate = now.add(const Duration(seconds: 5));
      } else if (repeat == ReminderRepeat.none) {
        return;
      }
      
      if (repeat != ReminderRepeat.none) {
        while (scheduledDate.isBefore(now)) {
          if (repeat == ReminderRepeat.daily) scheduledDate = scheduledDate.add(const Duration(days: 1));
          if (repeat == ReminderRepeat.weekly) scheduledDate = scheduledDate.add(const Duration(days: 7));
          if (repeat == ReminderRepeat.monthly) {
            scheduledDate = DateTime(scheduledDate.year, scheduledDate.month + 1, scheduledDate.day, scheduledDate.hour, scheduledDate.minute);
          }
        }
      }
    }

    DateTimeComponents? matchComponents;
    if (repeat == ReminderRepeat.daily) matchComponents = DateTimeComponents.time;
    if (repeat == ReminderRepeat.weekly) matchComponents = DateTimeComponents.dayOfWeekAndTime;
    
    await _plugin.zonedSchedule(
      id,
      title,
      body,
      tz.TZDateTime.from(scheduledDate, tz.local),
      _details(),
      androidScheduleMode: scheduleMode,
      uiLocalNotificationDateInterpretation: UILocalNotificationDateInterpretation.absoluteTime,
      matchDateTimeComponents: matchComponents,
      payload: txnId,
    );

    await _plugin.show(
      id + 1000000,
      'Reminder Set Successfully',
      'Alert scheduled for: $contactName',
      _details(),
      payload: 'verified',
    );

    if (repeat == ReminderRepeat.none) {
      final advanceTime = scheduledDate.subtract(const Duration(minutes: 30));
      if (advanceTime.isAfter(now)) {
        await _plugin.zonedSchedule(
          id + 2000000,
          'Upcoming: $title',
          'In 30 minutes: $body',
          tz.TZDateTime.from(advanceTime, tz.local),
          _details(),
          androidScheduleMode: scheduleMode,
          uiLocalNotificationDateInterpretation: UILocalNotificationDateInterpretation.absoluteTime,
        );
      }
    }
  }

  NotificationDetails _details() {
    return const NotificationDetails(
      android: AndroidNotificationDetails(
        'money_manage_reminders_final_v6',
        'Money Reminders',
        channelDescription: 'Reminders for money to give or collect',
        importance: Importance.max,
        priority: Priority.max,
        enableVibration: true,
        playSound: true,
        sound: RawResourceAndroidNotificationSound('reminder'),
        icon: 'ic_notification',
      ),
      iOS: DarwinNotificationDetails(
        sound: 'reminder.wav',
        presentAlert: true,
        presentBadge: true,
        presentSound: true,
      ),
    );
  }

  Future<void> cancelReminder(int id) async {
    await init();
    final safeId = id.abs();
    await _plugin.cancel(safeId);
    await _plugin.cancel(safeId + 1000000);
    await _plugin.cancel(safeId + 2000000);
  }
}
