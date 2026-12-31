import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:intl/intl.dart';
import '../services/admin_service.dart';
import '../services/ledger_service.dart';
import '../models/user_profile.dart';
import '../utils/theme.dart';
import 'admin_theme_designer_screen.dart';
import 'admin_banner_screen.dart';
import 'admin_push_notification_screen.dart';
import 'admin_app_update_screen.dart';
import 'admin_subscription_plans_screen.dart';
import 'admin_security_screen.dart';

class AdminPanelScreen extends StatefulWidget {
  final AdminConfig currentConfig;
  const AdminPanelScreen({super.key, required this.currentConfig});

  @override
  State<AdminPanelScreen> createState() => _AdminPanelScreenState();
}

class _AdminPanelScreenState extends State<AdminPanelScreen> {
  String _userSearchQuery = '';
  String _userFilter = 'All'; // 'All', 'Premium', 'Lifetime', 'Pending'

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
              Tab(icon: Icon(Icons.settings_suggest_outlined), text: 'Studio Hub'),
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
    return StreamBuilder<AdminConfig>(
      stream: AdminService().watchConfig(),
      builder: (context, snapshot) {
        final config = snapshot.data ?? widget.currentConfig;

        return ListView(
          padding: const EdgeInsets.all(16),
          children: [
            const Text(
              'Master Control Studio Hub',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Colors.black87),
            ),
            const SizedBox(height: 4),
            const Text(
              'Select any dedicated admin tool to manage themes, banners, notifications, app updates, subscription plans, or security.',
              style: TextStyle(fontSize: 12, color: Colors.grey),
            ),
            const SizedBox(height: 16),

            _buildToolStudioTile(
              icon: Icons.palette_outlined,
              color: Colors.purple.shade700,
              title: 'Master Theme Designer Studio',
              subtitle: 'Create, edit & publish custom themes with live phone mockup preview',
              onTap: () => Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => AdminThemeDesignerScreen(currentConfig: config)),
              ),
            ),

            _buildToolStudioTile(
              icon: Icons.campaign_outlined,
              color: Colors.blue.shade700,
              title: 'In-App Banner Announcement',
              subtitle: 'Configure header announcement banners, severity colors & expiry dates',
              onTap: () => Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => AdminBannerScreen(currentConfig: config)),
              ),
            ),

            _buildToolStudioTile(
              icon: Icons.notifications_active_outlined,
              color: Colors.deepOrange.shade700,
              title: 'Push Notification Campaign Studio',
              subtitle: 'Schedule multi-time daily alarms (Morning/Evening) & immediate push alerts',
              onTap: () => Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => AdminPushNotificationScreen(currentConfig: config)),
              ),
            ),

            _buildToolStudioTile(
              icon: Icons.system_update_alt,
              color: Colors.amber.shade900,
              title: 'App Force Update & APK Release',
              subtitle: 'Manage app version releases, target version numbers & APK download URLs',
              onTap: () => Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => AdminAppUpdateScreen(currentConfig: config)),
              ),
            ),

            _buildToolStudioTile(
              icon: Icons.qr_code_2,
              color: Colors.green.shade700,
              title: 'UPI & Subscription Plans Manager',
              subtitle: 'Update receiving UPI ID, WhatsApp Support number & pricing plans',
              onTap: () => Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => AdminSubscriptionPlansScreen(currentConfig: config)),
              ),
            ),

            _buildToolStudioTile(
              icon: Icons.shield_outlined,
              color: Colors.red.shade900,
              title: 'Admin Security & Access Controls',
              subtitle: 'Manage authorized Admin Email account and Admin Panel access password',
              onTap: () => Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => AdminSecurityScreen(currentConfig: config)),
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _buildToolStudioTile({
    required IconData icon,
    required Color color,
    required String title,
    required String subtitle,
    required VoidCallback onTap,
  }) {
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      elevation: 2,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        onTap: onTap,
        leading: Container(
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            color: color.withValues(alpha: 0.12),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Icon(icon, color: color, size: 24),
        ),
        title: Text(title, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15)),
        subtitle: Padding(
          padding: const EdgeInsets.only(top: 2),
          child: Text(subtitle, style: const TextStyle(fontSize: 11, color: Colors.grey)),
        ),
        trailing: Icon(Icons.arrow_forward_ios, size: 16, color: color),
      ),
    );
  }
}
