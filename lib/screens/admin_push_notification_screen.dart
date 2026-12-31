import 'package:flutter/material.dart';
import 'package:uuid/uuid.dart';
import '../models/scheduled_push_notification.dart';
import '../services/admin_service.dart';
import '../services/notification_service.dart';
import '../utils/theme.dart';

class AdminPushNotificationScreen extends StatefulWidget {
  final AdminConfig currentConfig;
  const AdminPushNotificationScreen({super.key, required this.currentConfig});

  @override
  State<AdminPushNotificationScreen> createState() => _AdminPushNotificationScreenState();
}

class _AdminPushNotificationScreenState extends State<AdminPushNotificationScreen> {
  final _service = AdminService();
  final _uuid = const Uuid();
  final _formKey = GlobalKey<FormState>();

  late TextEditingController _notifTitleCtrl;
  late TextEditingController _notifMsgCtrl;

  late bool _isPushNotificationEnabled;
  late String _notificationScheduleType;
  late String _notificationDailyTime;
  late List<ScheduledPushNotification> _scheduledNotifs;

  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _isPushNotificationEnabled = widget.currentConfig.isPushNotificationEnabled;
    _notifTitleCtrl = TextEditingController(text: widget.currentConfig.notificationTitle);
    _notifMsgCtrl = TextEditingController(text: widget.currentConfig.notificationMessage);
    _notificationScheduleType = widget.currentConfig.notificationScheduleType;
    _notificationDailyTime = widget.currentConfig.notificationDailyTime;
    _scheduledNotifs = List.from(widget.currentConfig.scheduledPushNotifications);
  }

  @override
  void dispose() {
    _notifTitleCtrl.dispose();
    _notifMsgCtrl.dispose();
    super.dispose();
  }

  void _addScheduledNotifDialog() {
    final titleCtrl = TextEditingController(text: '🌅 Morning Business Reminder');
    final bodyCtrl = TextEditingController(text: 'Good morning! Record today\'s opening stock and counter sales.');
    String selectedTime = '09:00';

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) => AlertDialog(
          title: const Row(
            children: [
              Icon(Icons.alarm_add, color: AppColors.primary),
              SizedBox(width: 8),
              Text('Add Push Notification Slot'),
            ],
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              TextField(
                controller: titleCtrl,
                autofocus: true,
                decoration: const InputDecoration(
                  labelText: 'Notification Title',
                  border: OutlineInputBorder(),
                  isDense: true,
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: bodyCtrl,
                maxLines: 2,
                decoration: const InputDecoration(
                  labelText: 'Notification Message Body *',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 12),
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.access_time, color: AppColors.primary),
                title: const Text('Daily Alarm Time'),
                subtitle: Text('Fires daily alarm at $selectedTime', style: const TextStyle(fontWeight: FontWeight.bold)),
                trailing: const Icon(Icons.edit_calendar),
                onTap: () async {
                  final time = await showTimePicker(
                    context: context,
                    initialTime: const TimeOfDay(hour: 9, minute: 0),
                  );
                  if (time != null) {
                    setModalState(() {
                      selectedTime = '${time.hour.toString().padLeft(2, '0')}:${time.minute.toString().padLeft(2, '0')}';
                    });
                  }
                },
              ),
            ],
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
            FilledButton(
              style: FilledButton.styleFrom(backgroundColor: AppColors.primary),
              onPressed: () {
                final title = titleCtrl.text.trim();
                final body = bodyCtrl.text.trim();
                if (body.isEmpty) return;

                setState(() {
                  _scheduledNotifs.add(ScheduledPushNotification(
                    id: _uuid.v4(),
                    title: title.isEmpty ? '📢 Notification' : title,
                    body: body,
                    dailyTime: selectedTime,
                    isEnabled: true,
                  ));
                });
                Navigator.pop(ctx);
              },
              child: const Text('Add Time Slot'),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _saveNotificationConfig() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _saving = true);

    try {
      final updatedConfig = AdminConfig(
        isForceUpdateEnabled: widget.currentConfig.isForceUpdateEnabled,
        targetVersion: widget.currentConfig.targetVersion,
        updateMessage: widget.currentConfig.updateMessage,
        updateUrl: widget.currentConfig.updateUrl,
        adminEmail: widget.currentConfig.adminEmail,
        adminPassword: widget.currentConfig.adminPassword,
        upiId: widget.currentConfig.upiId,
        adminWhatsApp: widget.currentConfig.adminWhatsApp,
        broadcastMessage: widget.currentConfig.broadcastMessage,
        broadcastSeverity: widget.currentConfig.broadcastSeverity,
        broadcastStart: widget.currentConfig.broadcastStart,
        broadcastEnd: widget.currentConfig.broadcastEnd,
        isPushNotificationEnabled: _isPushNotificationEnabled,
        notificationTitle: _notifTitleCtrl.text.trim().isEmpty ? '📢 App Notification' : _notifTitleCtrl.text.trim(),
        notificationMessage: _notifMsgCtrl.text.trim(),
        notificationScheduleType: _notificationScheduleType,
        notificationDailyTime: _notificationDailyTime,
        scheduledPushNotifications: _scheduledNotifs,
        plans: widget.currentConfig.plans,
        customThemes: widget.currentConfig.customThemes,
      );

      await _service.updateConfig(updatedConfig);

      if (!_isPushNotificationEnabled || _notifMsgCtrl.text.trim().isEmpty) {
        await NotificationService().cancelAdminAnnouncementNotifications();
      }

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('🔔 Push Notification Campaign updated globally!')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to save push config: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _resetPushNotifications() async {
    setState(() {
      _isPushNotificationEnabled = false;
      _notifTitleCtrl.clear();
      _notifMsgCtrl.clear();
      _notificationScheduleType = 'immediate';
      _notificationDailyTime = '09:00';
      _scheduledNotifs.clear();
    });

    await NotificationService().cancelAdminAnnouncementNotifications();
    await _saveNotificationConfig();

    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('🔕 All Push Notifications & OS Alarms Canceled & Cleared!')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Push Notification Campaign'),
        backgroundColor: Colors.red.shade900,
        actions: [
          IconButton(
            icon: const Icon(Icons.notifications_off_outlined, color: Colors.amber),
            tooltip: 'Cancel & Reset Push Alerts',
            onPressed: _resetPushNotifications,
          ),
        ],
      ),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: Colors.purple.shade50,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: Colors.purple.shade200),
              ),
              child: const Row(
                children: [
                  Icon(Icons.notifications_active, color: Colors.purple, size: 24),
                  SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      'Broadcast mobile push alerts directly to users\' phone status bars (Immediate or Daily Scheduled Alarms).',
                      style: TextStyle(fontSize: 12, fontWeight: FontWeight.w500),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),

            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Enable Mobile Push Notifications', style: TextStyle(fontWeight: FontWeight.bold)),
              subtitle: const Text('Pushes alerts directly to user status bar', style: TextStyle(fontSize: 12)),
              value: _isPushNotificationEnabled,
              onChanged: (val) => setState(() => _isPushNotificationEnabled = val),
            ),
            const SizedBox(height: 12),

            if (_isPushNotificationEnabled) ...[
              TextFormField(
                controller: _notifTitleCtrl,
                decoration: const InputDecoration(
                  labelText: 'Push Notification Title',
                  hintText: 'e.g. 📢 Daily Payment Reminder',
                  border: OutlineInputBorder(),
                  isDense: true,
                ),
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _notifMsgCtrl,
                decoration: const InputDecoration(
                  labelText: 'Push Notification Message Body',
                  hintText: 'e.g. Don\'t forget to record your daily sales and settle cash drawer today!',
                  border: OutlineInputBorder(),
                ),
                maxLines: 2,
              ),
              const SizedBox(height: 16),

              const Text('Delivery Mode:', style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold)),
              const SizedBox(height: 6),
              SegmentedButton<String>(
                segments: const [
                  ButtonSegment(value: 'immediate', label: Text('⚡ Immediate Alert'), icon: Icon(Icons.flash_on)),
                  ButtonSegment(value: 'daily_time', label: Text('⏰ Daily Alarm Time'), icon: Icon(Icons.access_time)),
                ],
                selected: {_notificationScheduleType},
                onSelectionChanged: (set) => setState(() => _notificationScheduleType = set.first),
              ),
              const SizedBox(height: 14),

              if (_notificationScheduleType == 'daily_time') ...[
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(Icons.alarm, color: AppColors.primary),
                  title: const Text('Primary Daily Push Notification Time'),
                  subtitle: Text('Fires daily alarm at $_notificationDailyTime on user\'s status bar', style: const TextStyle(fontWeight: FontWeight.bold)),
                  trailing: const Icon(Icons.edit_calendar),
                  onTap: () async {
                    final time = await showTimePicker(
                      context: context,
                      initialTime: const TimeOfDay(hour: 9, minute: 0),
                    );
                    if (time != null && mounted) {
                      setState(() {
                        _notificationDailyTime = '${time.hour.toString().padLeft(2, '0')}:${time.minute.toString().padLeft(2, '0')}';
                      });
                    }
                  },
                ),
                const SizedBox(height: 16),

                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text('Multi-Time Daily Alarm Slots:', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
                    TextButton.icon(
                      onPressed: _addScheduledNotifDialog,
                      icon: const Icon(Icons.add_alarm, size: 18),
                      label: const Text('Add Time Slot'),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                if (_scheduledNotifs.isEmpty)
                  const Text('No additional time slots. (e.g. Add 09:00 AM Morning & 07:00 PM Evening messages)', style: TextStyle(fontSize: 11, color: Colors.grey)),

                ..._scheduledNotifs.map((n) => Card(
                      margin: const EdgeInsets.only(bottom: 8),
                      child: ListTile(
                        leading: const Icon(Icons.alarm, color: AppColors.primary),
                        title: Text('${n.title} (${n.dailyTime})', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                        subtitle: Text(n.body, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 11)),
                        trailing: IconButton(
                          icon: const Icon(Icons.delete, color: Colors.red, size: 18),
                          onPressed: () => setState(() => _scheduledNotifs.remove(n)),
                        ),
                      ),
                    )),
              ],
            ],
            const SizedBox(height: 32),

            SizedBox(
              height: 50,
              child: FilledButton.icon(
                style: FilledButton.styleFrom(backgroundColor: Colors.red.shade900),
                icon: _saving
                    ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2))
                    : const Icon(Icons.notifications_active),
                label: Text(_saving ? 'Scheduling...' : 'Save & Schedule Push Alerts', style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                onPressed: _saving ? null : _saveNotificationConfig,
              ),
            ),
            const SizedBox(height: 10),

            OutlinedButton.icon(
              style: OutlinedButton.styleFrom(foregroundColor: Colors.red),
              icon: const Icon(Icons.notifications_off_outlined),
              label: const Text('Reset & Purge All Push Alerts'),
              onPressed: _resetPushNotifications,
            ),
          ],
        ),
      ),
    );
  }
}
