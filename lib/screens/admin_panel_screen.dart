import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:intl/intl.dart';
import 'package:uuid/uuid.dart';
import '../models/custom_admin_theme.dart';
import '../models/scheduled_push_notification.dart';
import '../services/admin_service.dart';
import '../services/ledger_service.dart';
import '../models/user_profile.dart';
import '../models/subscription_plan.dart';
import '../utils/theme.dart';
import 'admin_theme_designer_screen.dart';

class AdminPanelScreen extends StatefulWidget {
  final AdminConfig currentConfig;
  const AdminPanelScreen({super.key, required this.currentConfig});

  @override
  State<AdminPanelScreen> createState() => _AdminPanelScreenState();
}

class _AdminPanelScreenState extends State<AdminPanelScreen> {
  final _formKey = GlobalKey<FormState>();
  late TextEditingController _msgCtrl;
  late TextEditingController _urlCtrl;
  late TextEditingController _versionCtrl;
  late TextEditingController _adminEmailCtrl;
  late TextEditingController _pwdCtrl;
  late TextEditingController _upiCtrl;
  late TextEditingController _waCtrl;
  late TextEditingController _broadcastMsgCtrl;
  late TextEditingController _notifTitleCtrl;
  late TextEditingController _notifMsgCtrl;
  late List<SubscriptionPlan> _plans;
  late List<CustomAdminTheme> _customThemes;
  late List<ScheduledPushNotification> _scheduledNotifs;

  late bool _isForceUpdateEnabled = widget.currentConfig.isForceUpdateEnabled;
  String _broadcastSeverity = 'info';
  DateTime? _broadcastStart;
  DateTime? _broadcastEnd;

  late bool _isPushNotificationEnabled = widget.currentConfig.isPushNotificationEnabled;
  String _notificationScheduleType = 'immediate';
  String _notificationDailyTime = '09:00';

  String _userSearchQuery = '';
  String _userFilter = 'All'; // 'All', 'Premium', 'Lifetime', 'Pending'

  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _isForceUpdateEnabled = widget.currentConfig.isForceUpdateEnabled;
    _msgCtrl = TextEditingController(text: widget.currentConfig.updateMessage);
    _urlCtrl = TextEditingController(text: widget.currentConfig.updateUrl);
    _versionCtrl = TextEditingController(text: widget.currentConfig.targetVersion);
    _adminEmailCtrl = TextEditingController(text: widget.currentConfig.adminEmail);
    _pwdCtrl = TextEditingController(text: widget.currentConfig.adminPassword);
    _upiCtrl = TextEditingController(text: widget.currentConfig.upiId);
    _waCtrl = TextEditingController(text: widget.currentConfig.adminWhatsApp);
    _broadcastMsgCtrl = TextEditingController(text: widget.currentConfig.broadcastMessage);
    _broadcastSeverity = widget.currentConfig.broadcastSeverity;
    _broadcastStart = widget.currentConfig.broadcastStart;
    _broadcastEnd = widget.currentConfig.broadcastEnd;

    _isPushNotificationEnabled = widget.currentConfig.isPushNotificationEnabled;
    _notifTitleCtrl = TextEditingController(text: widget.currentConfig.notificationTitle);
    _notifMsgCtrl = TextEditingController(text: widget.currentConfig.notificationMessage);
    _notificationScheduleType = widget.currentConfig.notificationScheduleType;
    _notificationDailyTime = widget.currentConfig.notificationDailyTime;

    _plans = List.from(widget.currentConfig.plans);
    _customThemes = List.from(widget.currentConfig.customThemes);
    _scheduledNotifs = List.from(widget.currentConfig.scheduledPushNotifications);
  }

  @override
  void dispose() {
    _msgCtrl.dispose();
    _urlCtrl.dispose();
    _versionCtrl.dispose();
    _adminEmailCtrl.dispose();
    _pwdCtrl.dispose();
    _upiCtrl.dispose();
    _waCtrl.dispose();
    _broadcastMsgCtrl.dispose();
    _notifTitleCtrl.dispose();
    _notifMsgCtrl.dispose();
    super.dispose();
  }

  Future<void> _saveConfig() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() => _saving = true);
    try {
      final newConfig = AdminConfig(
        isForceUpdateEnabled: _isForceUpdateEnabled,
        targetVersion: _versionCtrl.text.trim().isEmpty ? '1.0.0' : _versionCtrl.text.trim(),
        updateMessage: _msgCtrl.text.trim(),
        updateUrl: _urlCtrl.text.trim(),
        adminEmail: _adminEmailCtrl.text.trim().isEmpty ? 'bg00998835@gmail.com' : _adminEmailCtrl.text.trim(),
        adminPassword: _pwdCtrl.text.trim(),
        upiId: _upiCtrl.text.trim(),
        adminWhatsApp: _waCtrl.text.trim(),
        broadcastMessage: _broadcastMsgCtrl.text.trim(),
        broadcastSeverity: _broadcastSeverity,
        broadcastStart: _broadcastStart,
        broadcastEnd: _broadcastEnd,
        isPushNotificationEnabled: _isPushNotificationEnabled,
        notificationTitle: _notifTitleCtrl.text.trim().isEmpty ? '📢 App Notification' : _notifTitleCtrl.text.trim(),
        notificationMessage: _notifMsgCtrl.text.trim(),
        notificationScheduleType: _notificationScheduleType,
        notificationDailyTime: _notificationDailyTime,
        scheduledPushNotifications: _scheduledNotifs,
        plans: _plans,
        customThemes: _customThemes,
      );
      await AdminService().updateConfig(newConfig);

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('App configuration updated globally.')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to update config: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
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
                    id: const Uuid().v4(),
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

  void _addPlan() {
    showDialog(
      context: context,
      builder: (ctx) {
        final nameCtrl = TextEditingController();
        final daysCtrl = TextEditingController();
        final priceCtrl = TextEditingController();
        return AlertDialog(
          title: const Text('Add Plan'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(controller: nameCtrl, decoration: const InputDecoration(labelText: 'Plan Name (e.g. Monthly)')),
              TextField(controller: daysCtrl, decoration: const InputDecoration(labelText: 'Days (e.g. 30)'), keyboardType: TextInputType.number),
              TextField(controller: priceCtrl, decoration: const InputDecoration(labelText: 'Price (₹)'), keyboardType: TextInputType.number),
            ],
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
            FilledButton(
              style: FilledButton.styleFrom(backgroundColor: AppColors.primary),
              onPressed: () {
                final days = int.tryParse(daysCtrl.text) ?? 30;
                final price = double.tryParse(priceCtrl.text) ?? 99;
                if (nameCtrl.text.trim().isEmpty) return;

                setState(() {
                  _plans.add(SubscriptionPlan(name: nameCtrl.text.trim(), days: days, price: price));
                });
                Navigator.pop(ctx);
              },
              child: const Text('Add Plan'),
            ),
          ],
        );
      },
    );
  }

  void _addCustomThemeDialog() {
    final nameCtrl = TextEditingController();
    final hexCtrl = TextEditingController(text: 'E11D48');
    int selectedHex = 0xFFE11D48;

    final presetColors = [
      0xFFE11D48, // Crimson Red
      0xFF0284C7, // Electric Cyan
      0xFF7C3AED, // Deep Violet
      0xFFEA580C, // Fire Orange
      0xFF059669, // Emerald Green
      0xFFDB2777, // Hot Pink
      0xFF4F46E5, // Indigo
      0xFFD97706, // Amber Gold
      0xFF0284C7, // Sky Blue
      0xFF10B981, // Mint
      0xFF8B5CF6, // Purple
      0xFFDC2626, // Scarlet
    ];

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) {
          final currentColor = Color(selectedHex);

          return AlertDialog(
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
            title: const Row(
              children: [
                Icon(Icons.palette, color: AppColors.primary),
                SizedBox(width: 8),
                Text('Admin Theme Creation Tool'),
              ],
            ),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  TextField(
                    controller: nameCtrl,
                    autofocus: true,
                    decoration: const InputDecoration(
                      labelText: 'Theme Name *',
                      hintText: 'e.g. Festive Crimson, Royal Cyan',
                      border: OutlineInputBorder(),
                      isDense: true,
                    ),
                  ),
                  const SizedBox(height: 14),

                  // Custom Hex Code Input + Color Preview
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: hexCtrl,
                          decoration: const InputDecoration(
                            labelText: 'Custom Hex Color (#)',
                            prefixText: '#',
                            hintText: 'E11D48',
                            border: OutlineInputBorder(),
                            isDense: true,
                          ),
                          onChanged: (val) {
                            final cleanHex = val.replaceAll('#', '').trim();
                            if (cleanHex.length == 6) {
                              final parsedInt = int.tryParse('0xFF$cleanHex');
                              if (parsedInt != null) {
                                setModalState(() => selectedHex = parsedInt);
                              }
                            }
                          },
                        ),
                      ),
                      const SizedBox(width: 10),
                      CircleAvatar(
                        backgroundColor: currentColor,
                        radius: 20,
                        child: const Icon(Icons.palette, color: Colors.white, size: 18),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),

                  const Text('Or Select Preset Color Swatch:', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Colors.grey)),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: presetColors.map((hex) {
                      final isSel = selectedHex == hex;
                      return GestureDetector(
                        onTap: () {
                          setModalState(() {
                            selectedHex = hex;
                            hexCtrl.text = hex.toRadixString(16).substring(2).toUpperCase();
                          });
                        },
                        child: CircleAvatar(
                          backgroundColor: Color(hex),
                          radius: 18,
                          child: isSel ? const Icon(Icons.check, color: Colors.white, size: 18) : null,
                        ),
                      );
                    }).toList(),
                  ),
                  const SizedBox(height: 16),

                  // Live Mockup App Preview Card
                  const Text('Live App Interface Preview:', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Colors.grey)),
                  const SizedBox(height: 8),
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: Colors.grey.shade100,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: Colors.grey.shade300),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        // Mini AppBar
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                          decoration: BoxDecoration(
                            color: currentColor,
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: const Row(
                            children: [
                              Icon(Icons.account_balance_wallet, color: Colors.white, size: 16),
                              SizedBox(width: 8),
                              Text('Money Manage App', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 12)),
                              Spacer(),
                              Icon(Icons.stars, color: Colors.amber, size: 16),
                            ],
                          ),
                        ),
                        const SizedBox(height: 8),
                        Row(
                          children: [
                            Expanded(
                              child: Container(
                                padding: const EdgeInsets.all(8),
                                decoration: BoxDecoration(
                                  color: currentColor.withValues(alpha: 0.15),
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: Text('Net Profit: ₹12,500', style: TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: currentColor)),
                              ),
                            ),
                            const SizedBox(width: 8),
                            ElevatedButton(
                              style: ElevatedButton.styleFrom(backgroundColor: currentColor, foregroundColor: Colors.white, padding: const EdgeInsets.symmetric(horizontal: 8)),
                              onPressed: null,
                              child: const Text('Button', style: TextStyle(fontSize: 10, color: Colors.white)),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
              FilledButton.icon(
                style: FilledButton.styleFrom(backgroundColor: currentColor),
                icon: const Icon(Icons.publish, size: 16),
                label: const Text('Publish Theme'),
                onPressed: () async {
                  final name = nameCtrl.text.trim();
                  if (name.isEmpty) return;

                  final newTheme = CustomAdminTheme(
                    id: const Uuid().v4(),
                    name: name,
                    primaryColorHex: selectedHex,
                  );

                  setState(() {
                    _customThemes.add(newTheme);
                  });

                  Navigator.pop(ctx);

                  // Save & broadcast new theme to all users via Firestore instantly!
                  try {
                    final updatedConfig = AdminConfig(
                      isForceUpdateEnabled: _isForceUpdateEnabled,
                      targetVersion: _versionCtrl.text.trim(),
                      updateMessage: _msgCtrl.text.trim(),
                      updateUrl: _urlCtrl.text.trim(),
                      adminEmail: _adminEmailCtrl.text.trim(),
                      adminPassword: _pwdCtrl.text.trim(),
                      upiId: _upiCtrl.text.trim(),
                      adminWhatsApp: _waCtrl.text.trim(),
                      broadcastMessage: _broadcastMsgCtrl.text.trim(),
                      broadcastSeverity: _broadcastSeverity,
                      broadcastStart: _broadcastStart,
                      broadcastEnd: _broadcastEnd,
                      plans: _plans,
                      customThemes: _customThemes,
                    );
                    await AdminService().updateConfig(updatedConfig);
                    if (mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(content: Text('Theme "$name" published globally to all users!')),
                      );
                    }
                  } catch (e) {
                    debugPrint('Error publishing theme: $e');
                  }
                },
              ),
            ],
          );
        },
      ),
    );
  }

  void _showUserDetailsModal(BuildContext context, UserProfile user) {
    final daysCtrl = TextEditingController();
    final dateFmt = DateFormat('d MMM yyyy, h:mm a');

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => StatefulBuilder(
        builder: (context, setModalState) {
          final isActive = user.isPremiumActive;
          bool isLifetime = user.isLifetimePremium;

          return Container(
            height: MediaQuery.of(context).size.height * 0.8,
            decoration: BoxDecoration(
              color: Theme.of(context).scaffoldBackgroundColor,
              borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
            ),
            padding: const EdgeInsets.all(20),
            child: SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Center(
                    child: Container(
                      width: 40,
                      height: 4,
                      decoration: BoxDecoration(
                        color: Colors.grey.shade400,
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),

                  // Header info
                  Row(
                    children: [
                      CircleAvatar(
                        backgroundColor: isActive ? Colors.amber.shade100 : Colors.grey.shade200,
                        radius: 24,
                        child: Icon(isActive ? Icons.star : Icons.person, color: isActive ? Colors.amber.shade900 : Colors.grey),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(user.name.isEmpty ? 'User Account' : user.name, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 18)),
                            Text(user.email.isEmpty ? 'No email provided' : user.email, style: const TextStyle(fontSize: 12, color: Colors.grey)),
                            Text('UID: ${user.uid}', style: const TextStyle(fontSize: 10, color: Colors.grey)),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const Divider(height: 24),

                  // Feature usage counters
                  FutureBuilder<Map<String, int>>(
                    future: AdminService().getUserDataCounts(user.uid),
                    builder: (context, snapshot) {
                      final stats = snapshot.data ?? {};
                      return Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: AppColors.primary.withValues(alpha: 0.08),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceAround,
                          children: [
                            _buildStatItem('Contacts', '${stats['contacts'] ?? 0}'),
                            _buildStatItem('Products', '${stats['products'] ?? 0}'),
                            _buildStatItem('Lists', '${stats['purchase_lists'] ?? 0}'),
                            _buildStatItem('FDs', '${stats['fixed_deposits'] ?? 0}'),
                          ],
                        ),
                      );
                    },
                  ),
                  const SizedBox(height: 16),

                  // Lifetime Premium Toggle Switch
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: isLifetime ? Colors.amber.shade50 : Colors.grey.shade100,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: isLifetime ? Colors.amber : Colors.grey.shade300),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Row(
                          children: [
                            Icon(Icons.stars, color: Colors.amber),
                            SizedBox(width: 8),
                            Text('Lifetime Premium Status', style: TextStyle(fontWeight: FontWeight.bold)),
                          ],
                        ),
                        Switch(
                          value: isLifetime,
                          activeThumbColor: Colors.amber.shade800,
                          onChanged: (val) async {
                            setModalState(() => isLifetime = val);
                            await LedgerService().setLifetimePremium(user.uid, val);
                            if (context.mounted) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(content: Text(val ? 'Lifetime Premium Enabled' : 'Lifetime Premium Revoked')),
                              );
                              Navigator.pop(ctx);
                            }
                          },
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),

                  // Premium Duration Controls
                  if (!isLifetime) ...[
                    Text('Status: ${isActive ? "ACTIVE PREMIUM" : "FREE ACCOUNT"}',
                        style: TextStyle(fontWeight: FontWeight.bold, color: isActive ? Colors.green : Colors.grey)),
                    if (user.premiumUntil != null)
                      Text('Expires: ${dateFmt.format(user.premiumUntil!)}', style: const TextStyle(fontSize: 12)),
                    if (user.pendingRequestPlan != null) ...[
                      const SizedBox(height: 6),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                        decoration: BoxDecoration(color: Colors.deepOrange.shade50, borderRadius: BorderRadius.circular(6)),
                        child: Text('Pending Request: ${user.pendingRequestPlan}', style: const TextStyle(color: Colors.deepOrange, fontWeight: FontWeight.bold, fontSize: 12)),
                      ),
                    ],
                    const SizedBox(height: 14),
                    Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: daysCtrl,
                            keyboardType: const TextInputType.numberWithOptions(signed: true),
                            decoration: const InputDecoration(
                              labelText: 'Adjust Days (+ / -)',
                              hintText: 'e.g. 30 or -10',
                              border: OutlineInputBorder(),
                              isDense: true,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        FilledButton(
                          style: FilledButton.styleFrom(backgroundColor: AppColors.primary),
                          onPressed: () async {
                            final days = int.tryParse(daysCtrl.text.trim());
                            if (days != null) {
                              Navigator.pop(ctx);
                              await LedgerService().grantPremiumDays(user.uid, days);
                              if (context.mounted) {
                                ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Granted $days days to user.')));
                              }
                            }
                          },
                          child: const Text('Apply Days'),
                        ),
                      ],
                    ),
                  ],

                  const Divider(height: 32),

                  // Admin Danger Zone: Wipe User Data
                  SizedBox(
                    width: double.infinity,
                    child: OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(
                        foregroundColor: Colors.red,
                        side: const BorderSide(color: Colors.red),
                      ),
                      icon: const Icon(Icons.delete_forever),
                      label: const Text('Admin Wipe User Data'),
                      onPressed: () {
                        showDialog(
                          context: context,
                          builder: (confirmCtx) => AlertDialog(
                            title: const Text('Wipe All Data for User?'),
                            content: Text('Are you sure you want to permanently erase all contacts, transactions, stock, and lists for "${user.name}"?'),
                            actions: [
                              TextButton(onPressed: () => Navigator.pop(confirmCtx), child: const Text('Cancel')),
                              TextButton(
                                onPressed: () async {
                                  Navigator.pop(confirmCtx);
                                  Navigator.pop(ctx);
                                  await AdminService().adminWipeUserData(user.uid);
                                  if (context.mounted) {
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      SnackBar(content: Text('Data wiped for ${user.name}')),
                                    );
                                  }
                                },
                                child: const Text('Wipe Data', style: TextStyle(color: Colors.red, fontWeight: FontWeight.bold)),
                              ),
                            ],
                          ),
                        );
                      },
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildStatItem(String label, String val) {
    return Column(
      children: [
        Text(val, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16, color: AppColors.primary)),
        Text(label, style: const TextStyle(fontSize: 10, color: Colors.grey)),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final user = FirebaseAuth.instance.currentUser;
    final email = (user?.email ?? '').toLowerCase().trim();
    final allowedEmail = widget.currentConfig.adminEmail.toLowerCase().trim();

    if (user == null || (email != allowedEmail && email != 'bg00998835@gmail.com')) {
      return Scaffold(
        appBar: AppBar(title: const Text('Access Denied'), backgroundColor: Colors.red.shade900),
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24.0),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Icon(Icons.block, color: Colors.red, size: 60),
                const SizedBox(height: 16),
                const Text('Access Denied', style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
                const SizedBox(height: 8),
                Text(
                  'Only the authorized Administrator email account ($allowedEmail) can access this Admin Panel.',
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: Colors.grey),
                ),
              ],
            ),
          ),
        ),
      );
    }

    return DefaultTabController(
      length: 3,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Master Admin Control Panel'),
          backgroundColor: Colors.red.shade900,
          bottom: const TabBar(
            indicatorColor: Colors.white,
            labelColor: Colors.white,
            unselectedLabelColor: Colors.white70,
            tabs: [
              Tab(icon: Icon(Icons.dashboard_outlined), text: 'Overview'),
              Tab(icon: Icon(Icons.people_outline), text: 'Users'),
              Tab(icon: Icon(Icons.settings_suggest_outlined), text: 'Config & Alert'),
            ],
          ),
        ),
        body: TabBarView(
          children: [
            _buildOverviewTab(),
            _buildUsersTab(),
            _buildConfigTab(),
          ],
        ),
      ),
    );
  }

  Widget _buildOverviewTab() {
    return StreamBuilder<List<UserProfile>>(
      stream: LedgerService().watchAllUserProfiles(),
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return Center(child: Text('Error loading profiles: ${snapshot.error}'));
        }
        if (!snapshot.hasData) return const Center(child: CircularProgressIndicator());

        final users = snapshot.data!;
        final totalUsers = users.length;
        final lifetimeUsers = users.where((u) => u.isLifetimePremium).length;
        final activePremiumUsers = users.where((u) => u.isPremiumActive).length;
        final pendingRequests = users.where((u) => u.pendingRequestPlan != null).toList();

        return ListView(
          padding: const EdgeInsets.all(16),
          children: [
            // Master Metrics Cards
            Row(
              children: [
                Expanded(
                  child: _buildMetricCard(
                    title: 'Total Users',
                    value: '$totalUsers',
                    icon: Icons.people,
                    color: Colors.blue.shade700,
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: _buildMetricCard(
                    title: 'Active Premium',
                    value: '$activePremiumUsers',
                    icon: Icons.star,
                    color: Colors.amber.shade900,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: _buildMetricCard(
                    title: 'Lifetime Members',
                    value: '$lifetimeUsers',
                    icon: Icons.stars,
                    color: Colors.purple.shade700,
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: _buildMetricCard(
                    title: 'Pending Approvals',
                    value: '${pendingRequests.length}',
                    icon: Icons.pending_actions,
                    color: Colors.deepOrange,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 20),

            // Pending Approval Requests Action Banner
            if (pendingRequests.isNotEmpty) ...[
              const Text('Pending Premium Requests:', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16, color: Colors.deepOrange)),
              const SizedBox(height: 8),
              ...pendingRequests.map((u) => Card(
                    color: Colors.deepOrange.shade50,
                    margin: const EdgeInsets.only(bottom: 8),
                    child: ListTile(
                      title: Text(u.name, style: const TextStyle(fontWeight: FontWeight.bold)),
                      subtitle: Text('Requested: ${u.pendingRequestPlan} | Email: ${u.email}'),
                      trailing: ElevatedButton(
                        style: ElevatedButton.styleFrom(backgroundColor: AppColors.primary, foregroundColor: Colors.white),
                        onPressed: () => _showUserDetailsModal(context, u),
                        child: const Text('Review & Approve'),
                      ),
                    ),
                  )),
              const SizedBox(height: 16),
            ],

            // Active Global Announcement Preview
            if (_broadcastMsgCtrl.text.isNotEmpty) ...[
              const Text('Active Global Announcement:', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15)),
              const SizedBox(height: 8),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Colors.blue.shade50,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: Colors.blue.shade300),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.campaign, color: Colors.blue),
                    const SizedBox(width: 10),
                    Expanded(child: Text(_broadcastMsgCtrl.text, style: const TextStyle(fontWeight: FontWeight.w600))),
                  ],
                ),
              ),
            ],
          ],
        );
      },
    );
  }

  Widget _buildMetricCard({required String title, required String value, required IconData icon, required Color color}) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: color.withValues(alpha: 0.3)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(title, style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Colors.grey.shade700)),
              Icon(icon, color: color, size: 20),
            ],
          ),
          const SizedBox(height: 6),
          Text(value, style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold, color: color)),
        ],
      ),
    );
  }

  Widget _buildUsersTab() {
    final dateFmt = DateFormat('d MMM yy');

    return StreamBuilder<List<UserProfile>>(
      stream: LedgerService().watchAllUserProfiles(),
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return Center(child: Text('Error: Ensure Firebase Rules allow admin access.\n${snapshot.error}', textAlign: TextAlign.center));
        }
        if (!snapshot.hasData) return const Center(child: CircularProgressIndicator());

        final allUsers = snapshot.data!;

        // Filter and Search
        final filteredUsers = allUsers.where((u) {
          final matchesQuery = _userSearchQuery.isEmpty ||
              u.name.toLowerCase().contains(_userSearchQuery.toLowerCase()) ||
              u.email.toLowerCase().contains(_userSearchQuery.toLowerCase()) ||
              u.uid.toLowerCase().contains(_userSearchQuery.toLowerCase());

          if (!matchesQuery) return false;

          if (_userFilter == 'Premium' && !u.isPremiumActive) return false;
          if (_userFilter == 'Lifetime' && !u.isLifetimePremium) return false;
          if (_userFilter == 'Pending' && u.pendingRequestPlan == null) return false;

          return true;
        }).toList();

        return Column(
          children: [
            // Search & Filter Bar
            Padding(
              padding: const EdgeInsets.all(12.0),
              child: Column(
                children: [
                  TextField(
                    decoration: const InputDecoration(
                      labelText: 'Search Users by Name, Email, or UID',
                      prefixIcon: Icon(Icons.search),
                      border: OutlineInputBorder(),
                      isDense: true,
                    ),
                    onChanged: (val) => setState(() => _userSearchQuery = val),
                  ),
                  const SizedBox(height: 8),
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: ['All', 'Premium', 'Lifetime', 'Pending'].map((filter) {
                        final isSel = _userFilter == filter;
                        return Padding(
                          padding: const EdgeInsets.only(right: 6),
                          child: ChoiceChip(
                            label: Text(filter),
                            selected: isSel,
                            selectedColor: Colors.red.shade100,
                            labelStyle: TextStyle(color: isSel ? Colors.red.shade900 : Colors.grey.shade700, fontWeight: isSel ? FontWeight.bold : FontWeight.normal),
                            onSelected: (selected) {
                              if (selected) setState(() => _userFilter = filter);
                            },
                          ),
                        );
                      }).toList(),
                    ),
                  ),
                ],
              ),
            ),

            // User List
            Expanded(
              child: filteredUsers.isEmpty
                  ? const Center(child: Text('No users match search query.'))
                  : ListView.builder(
                      itemCount: filteredUsers.length,
                      itemBuilder: (context, index) {
                        final user = filteredUsers[index];
                        final isActive = user.isPremiumActive;
                        final isPending = user.pendingRequestPlan != null;

                        return Card(
                          margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                          child: ListTile(
                            onTap: () => _showUserDetailsModal(context, user),
                            leading: CircleAvatar(
                              backgroundColor: isActive ? Colors.amber.shade100 : Colors.grey.shade200,
                              child: Icon(isActive ? Icons.star : Icons.person, color: isActive ? Colors.amber.shade900 : Colors.grey),
                            ),
                            title: Row(
                              children: [
                                Expanded(child: Text(user.name.isEmpty ? 'User Account' : user.name, style: const TextStyle(fontWeight: FontWeight.bold))),
                                if (isPending)
                                  Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                    decoration: BoxDecoration(color: Colors.red.shade100, borderRadius: BorderRadius.circular(4)),
                                    child: const Text('Requested', style: TextStyle(fontSize: 10, color: Colors.red, fontWeight: FontWeight.bold)),
                                  ),
                              ],
                            ),
                            subtitle: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(user.email, style: const TextStyle(fontSize: 12)),
                                if (isPending)
                                  Text('Requested: ${user.pendingRequestPlan}', style: const TextStyle(fontSize: 11, color: Colors.deepOrange, fontWeight: FontWeight.bold))
                                else if (user.isLifetimePremium)
                                  const Text('Lifetime Premium', style: TextStyle(fontSize: 11, color: Colors.amber, fontWeight: FontWeight.bold))
                                else if (user.premiumUntil != null)
                                  Text(
                                    isActive ? 'Active till: ${dateFmt.format(user.premiumUntil!)}' : 'Expired on: ${dateFmt.format(user.premiumUntil!)}',
                                    style: TextStyle(fontSize: 11, color: isActive ? Colors.green : Colors.red, fontWeight: FontWeight.bold),
                                  ),
                              ],
                            ),
                            trailing: IconButton(
                              icon: const Icon(Icons.tune, color: AppColors.primary),
                              tooltip: 'Manage User',
                              onPressed: () => _showUserDetailsModal(context, user),
                            ),
                          ),
                        );
                      },
                    ),
            ),
          ],
        );
      },
    );
  }

  Widget _buildConfigTab() {
    return Form(
      key: _formKey,
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          // Master Theme Designer Studio Banner
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [Colors.purple.shade900, Colors.indigo.shade800],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: BorderRadius.circular(16),
            ),
            child: Row(
              children: [
                const Icon(Icons.palette_outlined, color: Colors.amber, size: 28),
                const SizedBox(width: 12),
                const Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Master Theme Designer Studio', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 14)),
                      Text('Design custom themes & live preview before publishing', style: TextStyle(color: Colors.white70, fontSize: 11)),
                    ],
                  ),
                ),
                FilledButton.icon(
                  style: FilledButton.styleFrom(backgroundColor: Colors.amber.shade800, foregroundColor: Colors.white),
                  icon: const Icon(Icons.open_in_new, size: 16),
                  label: const Text('Open Studio'),
                  onPressed: () => Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => AdminThemeDesignerScreen(currentConfig: widget.currentConfig),
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),

          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text('1. 📢 In-App Banner Announcement', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: Colors.grey)),
              TextButton.icon(
                icon: const Icon(Icons.restart_alt, size: 16, color: Colors.orange),
                label: const Text('Reset Banner', style: TextStyle(color: Colors.orange, fontSize: 12, fontWeight: FontWeight.bold)),
                onPressed: () {
                  setState(() {
                    _broadcastMsgCtrl.clear();
                    _broadcastStart = null;
                    _broadcastEnd = null;
                    _broadcastSeverity = 'info';
                  });
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('Banner message & dates reset. Tap "Save & Broadcast" below to apply.')),
                  );
                },
              ),
            ],
          ),
          const SizedBox(height: 12),
          TextFormField(
            controller: _broadcastMsgCtrl,
            decoration: const InputDecoration(
              labelText: 'In-App Banner Message (shown inside app header)',
              hintText: 'e.g. System Maintenance tonight at 11 PM',
              border: OutlineInputBorder(),
            ),
            maxLines: 2,
          ),
          const SizedBox(height: 12),
          DropdownButtonFormField<String>(
            initialValue: _broadcastSeverity,
            decoration: const InputDecoration(
              labelText: 'Banner Severity Color',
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
          const SizedBox(height: 12),
          const Text('In-App Banner Schedule & Expiry:', style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold)),
          const SizedBox(height: 6),
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  icon: const Icon(Icons.play_circle_outline, size: 16),
                  label: Text(_broadcastStart == null ? 'Start: Immediate' : 'Start: ${DateFormat("dd MMM, hh:mm a").format(_broadcastStart!)}', style: const TextStyle(fontSize: 11)),
                  onPressed: () async {
                    final date = await showDatePicker(
                      context: context,
                      initialDate: _broadcastStart ?? DateTime.now(),
                      firstDate: DateTime(2020),
                      lastDate: DateTime(2030),
                    );
                    if (date != null && mounted) {
                      final time = await showTimePicker(
                        context: context,
                        initialTime: TimeOfDay.fromDateTime(_broadcastStart ?? DateTime.now()),
                      );
                      if (time != null) {
                        setState(() {
                          _broadcastStart = DateTime(date.year, date.month, date.day, time.hour, time.minute);
                        });
                      }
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
                    final date = await showDatePicker(
                      context: context,
                      initialDate: _broadcastEnd ?? DateTime.now().add(const Duration(days: 1)),
                      firstDate: DateTime(2020),
                      lastDate: DateTime(2030),
                    );
                    if (date != null) {
                      final time = await showTimePicker(
                        context: context,
                        initialTime: TimeOfDay.fromDateTime(_broadcastEnd ?? DateTime.now()),
                      );
                      if (time != null) {
                        setState(() {
                          _broadcastEnd = DateTime(date.year, date.month, date.day, time.hour, time.minute);
                        });
                      }
                    }
                  },
                ),
              ),
            ],
          ),
          const Divider(height: 32),

          // 2. Mobile Push Notification Campaign Section
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text('2. 🔔 Mobile Push Notification Campaign', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: Colors.grey)),
              TextButton.icon(
                icon: const Icon(Icons.notifications_off_outlined, size: 16, color: Colors.red),
                label: const Text('Reset Push Alert', style: TextStyle(color: Colors.red, fontSize: 12, fontWeight: FontWeight.bold)),
                onPressed: () {
                  setState(() {
                    _isPushNotificationEnabled = false;
                    _notifTitleCtrl.clear();
                    _notifMsgCtrl.clear();
                    _notificationScheduleType = 'immediate';
                    _notificationDailyTime = '09:00';
                  });
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('Push notifications disabled & reset. Tap "Save & Broadcast" below to apply.')),
                  );
                },
              ),
            ],
          ),
          const SizedBox(height: 8),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Enable Mobile Push Notification Alert', style: TextStyle(fontWeight: FontWeight.bold)),
            subtitle: const Text('Pushes alerts directly to user phone status bar', style: TextStyle(fontSize: 12)),
            value: _isPushNotificationEnabled,
            onChanged: (val) => setState(() => _isPushNotificationEnabled = val),
          ),
          if (_isPushNotificationEnabled) ...[
            const SizedBox(height: 10),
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
            const SizedBox(height: 12),
            const Text('Delivery Mode:', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
            const SizedBox(height: 6),
            SegmentedButton<String>(
              segments: const [
                ButtonSegment(value: 'immediate', label: Text('⚡ Immediate Alert'), icon: Icon(Icons.flash_on)),
                ButtonSegment(value: 'daily_time', label: Text('⏰ Daily Alarm Time'), icon: Icon(Icons.access_time)),
              ],
              selected: {_notificationScheduleType},
              onSelectionChanged: (set) => setState(() => _notificationScheduleType = set.first),
            ),
            if (_notificationScheduleType == 'daily_time') ...[
              const SizedBox(height: 10),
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
              const SizedBox(height: 12),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text('Multi-Time Daily Alarm Slots:', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                  TextButton.icon(
                    onPressed: _addScheduledNotifDialog,
                    icon: const Icon(Icons.add_alarm, size: 18),
                    label: const Text('Add Time Slot', style: TextStyle(fontSize: 12)),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              if (_scheduledNotifs.isEmpty)
                const Text('No additional time slots. (e.g. Add 09:00 AM Morning & 07:00 PM Evening messages)', style: TextStyle(fontSize: 11, color: Colors.grey)),

              ..._scheduledNotifs.map((n) => Card(
                    margin: const EdgeInsets.only(bottom: 6),
                    child: ListTile(
                      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 2),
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
          const Divider(height: 32),
          const SizedBox(height: 6),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                const Text('Quick Expiry: ', style: TextStyle(fontSize: 11, color: Colors.grey)),
                ActionChip(
                  label: const Text('+1 Day', style: TextStyle(fontSize: 11)),
                  onPressed: () => setState(() => _broadcastEnd = DateTime.now().add(const Duration(days: 1))),
                ),
                const SizedBox(width: 6),
                ActionChip(
                  label: const Text('+3 Days', style: TextStyle(fontSize: 11)),
                  onPressed: () => setState(() => _broadcastEnd = DateTime.now().add(const Duration(days: 3))),
                ),
                const SizedBox(width: 6),
                ActionChip(
                  label: const Text('+7 Days', style: TextStyle(fontSize: 11)),
                  onPressed: () => setState(() => _broadcastEnd = DateTime.now().add(const Duration(days: 7))),
                ),
                const SizedBox(width: 6),
                ActionChip(
                  label: const Text('Clear Limits', style: TextStyle(fontSize: 11)),
                  onPressed: () => setState(() {
                    _broadcastStart = null;
                    _broadcastEnd = null;
                  }),
                ),
              ],
            ),
          ),
          const Divider(height: 32),

          const Text('App Update & APK Links', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: Colors.grey)),
          const SizedBox(height: 8),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Enable Force Update Popup', style: TextStyle(fontWeight: FontWeight.bold)),
            subtitle: const Text('When enabled (ON), shows update popup to all users when opening app', style: TextStyle(fontSize: 12)),
            value: _isForceUpdateEnabled,
            onChanged: (val) => setState(() => _isForceUpdateEnabled = val),
          ),
          const SizedBox(height: 12),
          TextFormField(
            controller: _versionCtrl,
            decoration: const InputDecoration(
              labelText: 'Target App Version (e.g. 1.0.0 or 2.1.0)',
              hintText: '1.0.0',
              border: OutlineInputBorder(),
              isDense: true,
            ),
          ),
          const SizedBox(height: 12),
          TextFormField(
            controller: _msgCtrl,
            decoration: const InputDecoration(
              labelText: 'Update Popup Message',
              border: OutlineInputBorder(),
            ),
            maxLines: 2,
            validator: (v) => v == null || v.isEmpty ? 'Cannot be empty' : null,
          ),
          const SizedBox(height: 12),
          TextFormField(
            controller: _urlCtrl,
            decoration: const InputDecoration(
              labelText: 'APK Download URL',
              border: OutlineInputBorder(),
            ),
            validator: (v) {
              if (v == null || v.isEmpty) return 'Cannot be empty';
              if (!v.startsWith('http')) return 'Must be a valid URL';
              return null;
            },
          ),
          const Divider(height: 32),

          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text('Admin Published Custom Themes', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: Colors.grey)),
              TextButton.icon(onPressed: _addCustomThemeDialog, icon: const Icon(Icons.add), label: const Text('Add Theme')),
            ],
          ),
          const SizedBox(height: 8),
          if (_customThemes.isEmpty)
            const Text('No admin custom themes created yet.', style: TextStyle(fontSize: 12, color: Colors.grey)),
          ..._customThemes.map((t) => ListTile(
                contentPadding: EdgeInsets.zero,
                leading: CircleAvatar(backgroundColor: t.primaryColor, radius: 14),
                title: Text(t.name, style: const TextStyle(fontWeight: FontWeight.bold)),
                subtitle: Text('Hex: #${t.primaryColorHex.toRadixString(16).toUpperCase()}'),
                trailing: IconButton(
                  icon: const Icon(Icons.delete, color: Colors.red),
                  onPressed: () => setState(() => _customThemes.remove(t)),
                ),
              )),
          const Divider(height: 32),

          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text('UPI & Subscription Plans', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: Colors.grey)),
              TextButton.icon(onPressed: _addPlan, icon: const Icon(Icons.add), label: const Text('Add Plan')),
            ],
          ),
          const SizedBox(height: 12),
          TextFormField(
            controller: _upiCtrl,
            decoration: const InputDecoration(
              labelText: 'Admin Receiving UPI ID',
              border: OutlineInputBorder(),
            ),
            validator: (v) => v == null || v.isEmpty ? 'Cannot be empty' : null,
          ),
          const SizedBox(height: 12),
          TextFormField(
            controller: _waCtrl,
            decoration: const InputDecoration(
              labelText: 'Admin WhatsApp Support Number',
              border: OutlineInputBorder(),
            ),
            validator: (v) => v == null || v.isEmpty ? 'Cannot be empty' : null,
          ),
          const SizedBox(height: 12),
          ..._plans.map((p) => ListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(p.name, style: const TextStyle(fontWeight: FontWeight.bold)),
                subtitle: Text('${p.days} Days - ₹${p.price}'),
                trailing: IconButton(
                  icon: const Icon(Icons.delete, color: Colors.red),
                  onPressed: () => setState(() => _plans.remove(p)),
                ),
              )),
          const Divider(height: 32),

          const Text('Admin Security & Access', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: Colors.grey)),
          const SizedBox(height: 12),
          TextFormField(
            controller: _adminEmailCtrl,
            decoration: const InputDecoration(
              labelText: 'Authorized Admin Email Account',
              border: OutlineInputBorder(),
              helperText: 'Only this email account can access the Master Admin Control Panel',
            ),
            validator: (v) => v == null || v.isEmpty ? 'Cannot be empty' : null,
          ),
          const SizedBox(height: 12),
          TextFormField(
            controller: _pwdCtrl,
            decoration: const InputDecoration(
              labelText: 'Admin Panel Access Password',
              border: OutlineInputBorder(),
            ),
            validator: (v) {
              if (v == null || v.isEmpty) return 'Cannot be empty';
              if (v.length < 4) return 'Password must be at least 4 characters';
              return null;
            },
          ),
          const SizedBox(height: 24),

          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: Colors.red.shade900,
              minimumSize: const Size.fromHeight(50),
            ),
            onPressed: _saving ? null : _saveConfig,
            child: _saving
                ? const SizedBox(height: 20, width: 20, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2))
                : const Text('Save & Broadcast Config Globally', style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold)),
          ),
        ],
      ),
    );
  }
}
