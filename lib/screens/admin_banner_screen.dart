import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../services/admin_service.dart';

class AdminBannerScreen extends StatefulWidget {
  final AdminConfig currentConfig;
  const AdminBannerScreen({super.key, required this.currentConfig});

  @override
  State<AdminBannerScreen> createState() => _AdminBannerScreenState();
}

class _AdminBannerScreenState extends State<AdminBannerScreen> {
  final _service = AdminService();
  final _formKey = GlobalKey<FormState>();

  late TextEditingController _broadcastMsgCtrl;
  late String _broadcastSeverity;
  DateTime? _broadcastStart;
  DateTime? _broadcastEnd;

  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _broadcastMsgCtrl = TextEditingController(text: widget.currentConfig.broadcastMessage);
    _broadcastSeverity = widget.currentConfig.broadcastSeverity;
    _broadcastStart = widget.currentConfig.broadcastStart;
    _broadcastEnd = widget.currentConfig.broadcastEnd;
  }

  @override
  void dispose() {
    _broadcastMsgCtrl.dispose();
    super.dispose();
  }

  Future<void> _saveBannerConfig() async {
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
        broadcastMessage: _broadcastMsgCtrl.text.trim(),
        broadcastSeverity: _broadcastSeverity,
        broadcastStart: _broadcastStart,
        broadcastEnd: _broadcastEnd,
        isPushNotificationEnabled: widget.currentConfig.isPushNotificationEnabled,
        notificationTitle: widget.currentConfig.notificationTitle,
        notificationMessage: widget.currentConfig.notificationMessage,
        notificationScheduleType: widget.currentConfig.notificationScheduleType,
        notificationDailyTime: widget.currentConfig.notificationDailyTime,
        scheduledPushNotifications: widget.currentConfig.scheduledPushNotifications,
        plans: widget.currentConfig.plans,
        customThemes: widget.currentConfig.customThemes,
      );

      await _service.updateConfig(updatedConfig);

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('📢 In-App Announcement Banner updated globally!')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to save banner: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _resetBanner() async {
    setState(() {
      _broadcastMsgCtrl.clear();
      _broadcastStart = null;
      _broadcastEnd = null;
      _broadcastSeverity = 'info';
    });

    await _saveBannerConfig();

    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('📢 In-App Banner cleared and reset!')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('In-App Banner Announcement'),
        backgroundColor: Colors.red.shade900,
        actions: [
          IconButton(
            icon: const Icon(Icons.restart_alt, color: Colors.amber),
            tooltip: 'Clear Banner',
            onPressed: _resetBanner,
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
                color: Colors.blue.shade50,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: Colors.blue.shade200),
              ),
              child: const Row(
                children: [
                  Icon(Icons.campaign, color: Colors.blue, size: 24),
                  SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      'Design and broadcast in-app announcement banners that show at the top of the main Dashboard.',
                      style: TextStyle(fontSize: 12, fontWeight: FontWeight.w500),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),

            const Text('Banner Alert Message:', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
            const SizedBox(height: 8),
            TextFormField(
              controller: _broadcastMsgCtrl,
              decoration: const InputDecoration(
                labelText: 'Announcement Message',
                hintText: 'e.g. System maintenance tonight at 11 PM',
                border: OutlineInputBorder(),
              ),
              maxLines: 3,
            ),
            const SizedBox(height: 16),

            const Text('Banner Severity Color:', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
            const SizedBox(height: 8),
            DropdownButtonFormField<String>(
              initialValue: _broadcastSeverity,
              decoration: const InputDecoration(
                border: OutlineInputBorder(),
                isDense: true,
              ),
              items: const [
                DropdownMenuItem(value: 'info', child: Text('Info (Blue Banner)')),
                DropdownMenuItem(value: 'warning', child: Text('Warning (Amber Banner)')),
                DropdownMenuItem(value: 'critical', child: Text('Critical (Red Banner)')),
              ],
              onChanged: (val) {
                if (val != null) setState(() => _broadcastSeverity = val);
              },
            ),
            const SizedBox(height: 20),

            const Text('Banner Schedule & Expiry:', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    icon: const Icon(Icons.play_circle_outline, size: 16),
                    label: Text(_broadcastStart == null ? 'Start: Immediate' : 'Start: ${DateFormat("dd MMM, hh:mm a").format(_broadcastStart!)}', style: const TextStyle(fontSize: 11)),
                    onPressed: () async {
                      final date = await showDatePicker(context: context, initialDate: _broadcastStart ?? DateTime.now(), firstDate: DateTime(2020), lastDate: DateTime(2030));
                      if (date != null && mounted) {
                        final time = await showTimePicker(context: context, initialTime: TimeOfDay.fromDateTime(_broadcastStart ?? DateTime.now()));
                        if (time != null) setState(() => _broadcastStart = DateTime(date.year, date.month, date.day, time.hour, time.minute));
                      }
                    },
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: OutlinedButton.icon(
                    icon: const Icon(Icons.timer_off_outlined, size: 16),
                    label: Text(_broadcastEnd == null ? 'Expiry: No Limit' : 'Expiry: ${DateFormat("dd MMM, hh:mm a").format(_broadcastEnd!)}', style: const TextStyle(fontSize: 11)),
                    onPressed: () async {
                      final date = await showDatePicker(context: context, initialDate: _broadcastEnd ?? DateTime.now().add(const Duration(days: 1)), firstDate: DateTime(2020), lastDate: DateTime(2030));
                      if (date != null && mounted) {
                        final time = await showTimePicker(context: context, initialTime: TimeOfDay.fromDateTime(_broadcastEnd ?? DateTime.now()));
                        if (time != null) setState(() => _broadcastEnd = DateTime(date.year, date.month, date.day, time.hour, time.minute));
                      }
                    },
                  ),
                ),
              ],
            ),
            const SizedBox(height: 32),

            SizedBox(
              height: 50,
              child: FilledButton.icon(
                style: FilledButton.styleFrom(backgroundColor: Colors.red.shade900),
                icon: _saving
                    ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2))
                    : const Icon(Icons.campaign),
                label: Text(_saving ? 'Broadcasting...' : 'Save & Broadcast Banner', style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                onPressed: _saving ? null : _saveBannerConfig,
              ),
            ),
            const SizedBox(height: 10),

            OutlinedButton.icon(
              style: OutlinedButton.styleFrom(foregroundColor: Colors.orange),
              icon: const Icon(Icons.restart_alt),
              label: const Text('Clear & Reset Banner'),
              onPressed: _resetBanner,
            ),
          ],
        ),
      ),
    );
  }
}
