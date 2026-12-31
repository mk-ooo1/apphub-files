import 'package:flutter/material.dart';
import '../services/admin_service.dart';

class AdminAppUpdateScreen extends StatefulWidget {
  final AdminConfig currentConfig;
  const AdminAppUpdateScreen({super.key, required this.currentConfig});

  @override
  State<AdminAppUpdateScreen> createState() => _AdminAppUpdateScreenState();
}

class _AdminAppUpdateScreenState extends State<AdminAppUpdateScreen> {
  final _service = AdminService();
  final _formKey = GlobalKey<FormState>();

  late TextEditingController _versionCtrl;
  late TextEditingController _msgCtrl;
  late TextEditingController _urlCtrl;
  late bool _isForceUpdateEnabled;

  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _isForceUpdateEnabled = widget.currentConfig.isForceUpdateEnabled;
    _versionCtrl = TextEditingController(text: widget.currentConfig.targetVersion);
    _msgCtrl = TextEditingController(text: widget.currentConfig.updateMessage);
    _urlCtrl = TextEditingController(text: widget.currentConfig.updateUrl);
  }

  @override
  void dispose() {
    _versionCtrl.dispose();
    _msgCtrl.dispose();
    _urlCtrl.dispose();
    super.dispose();
  }

  Future<void> _saveUpdateConfig() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _saving = true);

    try {
      final updatedConfig = AdminConfig(
        isForceUpdateEnabled: _isForceUpdateEnabled,
        targetVersion: _versionCtrl.text.trim().isEmpty ? '1.0.0' : _versionCtrl.text.trim(),
        updateMessage: _msgCtrl.text.trim(),
        updateUrl: _urlCtrl.text.trim(),
        adminEmail: widget.currentConfig.adminEmail,
        adminPassword: widget.currentConfig.adminPassword,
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
          const SnackBar(content: Text('🚀 App Release & Update Settings saved globally!')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to save update config: $e')),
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
        title: const Text('App Updates & APK Release'),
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
                color: Colors.amber.shade50,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: Colors.amber.shade300),
              ),
              child: const Row(
                children: [
                  Icon(Icons.system_update, color: Colors.amber, size: 24),
                  SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      'Manage new app version releases, target version numbers, APK download URLs, and Force Update popups.',
                      style: TextStyle(fontSize: 12, fontWeight: FontWeight.w500),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),

            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Enable Force Update Popup', style: TextStyle(fontWeight: FontWeight.bold)),
              subtitle: const Text('Shows update popup to all users when opening app', style: TextStyle(fontSize: 12)),
              value: _isForceUpdateEnabled,
              onChanged: (val) => setState(() => _isForceUpdateEnabled = val),
            ),
            const SizedBox(height: 14),

            TextFormField(
              controller: _versionCtrl,
              decoration: const InputDecoration(
                labelText: 'Target App Version (e.g. 1.3.2)',
                hintText: '1.3.2',
                border: OutlineInputBorder(),
                prefixIcon: Icon(Icons.verified),
                isDense: true,
              ),
              validator: (v) => v == null || v.isEmpty ? 'Cannot be empty' : null,
            ),
            const SizedBox(height: 14),

            TextFormField(
              controller: _msgCtrl,
              decoration: const InputDecoration(
                labelText: 'Update Popup Message',
                hintText: 'New version available! Update now for best experience.',
                border: OutlineInputBorder(),
              ),
              maxLines: 3,
              validator: (v) => v == null || v.isEmpty ? 'Cannot be empty' : null,
            ),
            const SizedBox(height: 14),

            TextFormField(
              controller: _urlCtrl,
              decoration: const InputDecoration(
                labelText: 'APK Download / Play Store URL',
                hintText: 'https://...',
                border: OutlineInputBorder(),
                prefixIcon: Icon(Icons.link),
              ),
              validator: (v) {
                if (v == null || v.isEmpty) return 'Cannot be empty';
                if (!v.startsWith('http')) return 'Must be a valid URL';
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
                    : const Icon(Icons.save),
                label: Text(_saving ? 'Saving...' : 'Save App Update Settings', style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                onPressed: _saving ? null : _saveUpdateConfig,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
