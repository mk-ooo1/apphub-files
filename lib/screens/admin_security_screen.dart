import 'package:flutter/material.dart';
import '../services/admin_service.dart';

class AdminSecurityScreen extends StatefulWidget {
  final AdminConfig currentConfig;
  const AdminSecurityScreen({super.key, required this.currentConfig});

  @override
  State<AdminSecurityScreen> createState() => _AdminSecurityScreenState();
}

class _AdminSecurityScreenState extends State<AdminSecurityScreen> {
  final _service = AdminService();
  final _formKey = GlobalKey<FormState>();

  late TextEditingController _adminEmailCtrl;
  late TextEditingController _pwdCtrl;

  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _adminEmailCtrl = TextEditingController(text: widget.currentConfig.adminEmail);
    _pwdCtrl = TextEditingController(text: widget.currentConfig.adminPassword);
  }

  @override
  void dispose() {
    _adminEmailCtrl.dispose();
    _pwdCtrl.dispose();
    super.dispose();
  }

  Future<void> _saveSecurityConfig() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _saving = true);

    try {
      final updatedConfig = AdminConfig(
        isForceUpdateEnabled: widget.currentConfig.isForceUpdateEnabled,
        targetVersion: widget.currentConfig.targetVersion,
        updateMessage: widget.currentConfig.updateMessage,
        updateUrl: widget.currentConfig.updateUrl,
        adminEmail: _adminEmailCtrl.text.trim().isEmpty ? 'bg00998835@gmail.com' : _adminEmailCtrl.text.trim(),
        adminPassword: _pwdCtrl.text.trim(),
        upiId: widget.currentConfig.upiId,
        adminWhatsApp: widget.currentConfig.adminWhatsApp,
        broadcastMessage: widget.currentConfig.broadcastMessage,
        broadcastSeverity: widget.currentConfig.broadcastSeverity,
        broadcastStart: widget.currentConfig.broadcastStart,
        broadcastEnd: widget.currentConfig.broadcastEnd,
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
          const SnackBar(content: Text('🔒 Admin Security & Access credentials saved!')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to save security config: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Admin Security & Access'),
        backgroundColor: Colors.red.shade900,
      ),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: Colors.red.shade50,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: Colors.red.shade200),
              ),
              child: const Row(
                children: [
                  Icon(Icons.security, color: Colors.red, size: 24),
                  SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      'Configure authorized Master Admin Email account and Admin Control Panel password.',
                      style: TextStyle(fontSize: 12, fontWeight: FontWeight.w500),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),

            TextFormField(
              controller: _adminEmailCtrl,
              decoration: const InputDecoration(
                labelText: 'Authorized Admin Email Account *',
                border: OutlineInputBorder(),
                prefixIcon: Icon(Icons.email),
                helperText: 'Only this email account can open the Master Admin Panel',
              ),
              validator: (v) => v == null || v.isEmpty ? 'Cannot be empty' : null,
            ),
            const SizedBox(height: 16),

            TextFormField(
              controller: _pwdCtrl,
              decoration: const InputDecoration(
                labelText: 'Admin Panel Access Password *',
                border: OutlineInputBorder(),
                prefixIcon: Icon(Icons.lock),
              ),
              validator: (v) {
                if (v == null || v.isEmpty) return 'Cannot be empty';
                if (v.length < 4) return 'Password must be at least 4 characters';
                return null;
              },
            ),
            const SizedBox(height: 32),

            SizedBox(
              height: 50,
              child: FilledButton.icon(
                style: FilledButton.styleFrom(backgroundColor: Colors.red.shade900),
                icon: _saving
                    ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2))
                    : const Icon(Icons.shield),
                label: Text(_saving ? 'Saving...' : 'Save Security Settings', style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                onPressed: _saving ? null : _saveSecurityConfig,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
