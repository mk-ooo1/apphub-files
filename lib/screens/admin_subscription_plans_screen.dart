import 'package:flutter/material.dart';
import '../models/subscription_plan.dart';
import '../services/admin_service.dart';

class AdminSubscriptionPlansScreen extends StatefulWidget {
  final AdminConfig currentConfig;
  const AdminSubscriptionPlansScreen({super.key, required this.currentConfig});

  @override
  State<AdminSubscriptionPlansScreen> createState() => _AdminSubscriptionPlansScreenState();
}

class _AdminSubscriptionPlansScreenState extends State<AdminSubscriptionPlansScreen> {
  final _service = AdminService();
  final _formKey = GlobalKey<FormState>();

  late TextEditingController _upiCtrl;
  late TextEditingController _waCtrl;
  late List<SubscriptionPlan> _plans;

  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _upiCtrl = TextEditingController(text: widget.currentConfig.upiId);
    _waCtrl = TextEditingController(text: widget.currentConfig.adminWhatsApp);
    _plans = List.from(widget.currentConfig.plans);
  }

  @override
  void dispose() {
    _upiCtrl.dispose();
    _waCtrl.dispose();
    super.dispose();
  }

  void _addPlanDialog() {
    final nameCtrl = TextEditingController();
    final daysCtrl = TextEditingController();
    final priceCtrl = TextEditingController();

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Add Subscription Plan'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(controller: nameCtrl, autofocus: true, decoration: const InputDecoration(labelText: 'Plan Name (e.g. Monthly, Yearly)')),
            TextField(controller: daysCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Validity Days (e.g. 30, 365)')),
            TextField(controller: priceCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Price in INR (₹)')),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          FilledButton(
            onPressed: () {
              final name = nameCtrl.text.trim();
              final days = int.tryParse(daysCtrl.text.trim()) ?? 30;
              final price = double.tryParse(priceCtrl.text.trim()) ?? 99;
              if (name.isNotEmpty) {
                setState(() {
                  _plans.add(SubscriptionPlan(name: name, days: days, price: price));
                });
                Navigator.pop(ctx);
              }
            },
            child: const Text('Add Plan'),
          ),
        ],
      ),
    );
  }

  Future<void> _savePlansConfig() async {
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
        upiId: _upiCtrl.text.trim(),
        adminWhatsApp: _waCtrl.text.trim(),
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
        plans: _plans,
        customThemes: widget.currentConfig.customThemes,
      );

      await _service.updateConfig(updatedConfig);

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('💳 UPI ID & Subscription Plans saved globally!')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to save plans: $e')),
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
        title: const Text('UPI & Subscription Plans'),
        backgroundColor: Colors.red.shade900,
        actions: [
          IconButton(
            icon: const Icon(Icons.add),
            tooltip: 'Add Plan',
            onPressed: _addPlanDialog,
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
                color: Colors.green.shade50,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: Colors.green.shade300),
              ),
              child: const Row(
                children: [
                  Icon(Icons.qr_code, color: Colors.green, size: 24),
                  SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      'Manage your receiving UPI ID, WhatsApp Support number, and active subscription pricing plans.',
                      style: TextStyle(fontSize: 12, fontWeight: FontWeight.w500),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),

            TextFormField(
              controller: _upiCtrl,
              decoration: const InputDecoration(
                labelText: 'Admin Receiving UPI ID *',
                hintText: 'e.g. your_name@ybl',
                border: OutlineInputBorder(),
                prefixIcon: Icon(Icons.payment),
              ),
              validator: (v) => v == null || v.isEmpty ? 'Cannot be empty' : null,
            ),
            const SizedBox(height: 14),

            TextFormField(
              controller: _waCtrl,
              decoration: const InputDecoration(
                labelText: 'Admin WhatsApp Support Number *',
                hintText: 'e.g. 919876543210',
                border: OutlineInputBorder(),
                prefixIcon: Icon(Icons.chat),
              ),
              validator: (v) => v == null || v.isEmpty ? 'Cannot be empty' : null,
            ),
            const SizedBox(height: 20),

            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text('Active Subscription Plans:', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15, color: Colors.grey)),
                TextButton.icon(
                  onPressed: _addPlanDialog,
                  icon: const Icon(Icons.add, size: 18),
                  label: const Text('Add Plan'),
                ),
              ],
            ),
            const SizedBox(height: 8),

            ..._plans.map((p) => Card(
                  margin: const EdgeInsets.only(bottom: 8),
                  child: ListTile(
                    leading: const CircleAvatar(
                      backgroundColor: Colors.amber,
                      child: Icon(Icons.stars, color: Colors.white, size: 20),
                    ),
                    title: Text(p.name, style: const TextStyle(fontWeight: FontWeight.bold)),
                    subtitle: Text('Validity: ${p.days} Days | Price: ₹${p.price}'),
                    trailing: IconButton(
                      icon: const Icon(Icons.delete, color: Colors.red),
                      onPressed: () => setState(() => _plans.remove(p)),
                    ),
                  ),
                )),
            const SizedBox(height: 32),

            SizedBox(
              height: 50,
              child: FilledButton.icon(
                style: FilledButton.styleFrom(backgroundColor: Colors.red.shade900),
                icon: _saving
                    ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2))
                    : const Icon(Icons.save),
                label: Text(_saving ? 'Saving...' : 'Save UPI & Subscription Plans', style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                onPressed: _saving ? null : _savePlansConfig,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
