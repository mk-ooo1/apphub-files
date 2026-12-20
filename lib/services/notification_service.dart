import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/timezone.dart' as tz;
import 'package:timezone/data/latest_all.dart' as tzdata;
import 'package:permission_handler/permission_handler.dart';
import '../models/ledger_transaction.dart';

class NotificationService {
  static final NotificationService _instance = NotificationService._internal();
  factory NotificationService() => _instance;
  NotificationService._internal();

  final _plugin = FlutterLocalNotificationsPlugin();
  Completer<void>? _initCompleter;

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
        await _plugin
            .resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>()
            ?.requestNotificationsPermission();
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

  Future<void> showAdminAnnouncementNotification({
    required String title,
    required String body,
  }) async {
    await init();
    final int id = (body.hashCode).abs();

    await _plugin.show(
      id,
      title,
      body,
      const NotificationDetails(
        android: AndroidNotificationDetails(
          'money_manage_admin_announcements_v1',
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

    final safeId = (body.hashCode).abs();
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
      safeId,
      title,
      body,
      tz.TZDateTime.from(scheduledDate, tz.local),
      const NotificationDetails(
        android: AndroidNotificationDetails(
          'money_manage_daily_announcements_v1',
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
      matchDateTimeComponents: DateTimeComponents.time, // Daily recurring alarm!
      payload: 'daily_broadcast_announcement',
    );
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
