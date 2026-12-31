import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:intl/intl.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:money_manage_app/l10n/app_localizations.dart';
import '../models/contact.dart';
import '../models/ledger_transaction.dart';
import '../services/admin_service.dart';
import '../models/scheduled_push_notification.dart';
import '../services/ledger_service.dart';
import '../services/user_prefs_provider.dart';
import '../utils/theme.dart';
import '../utils/page_transitions.dart';
import '../widgets/interactive_card.dart';
import 'contact_detail_screen.dart';
import 'add_contact_screen.dart';
import 'help_screen.dart';
import 'pin_lock_screen.dart';
import 'split_bill_screen.dart';
import 'reminders_screen.dart';
import 'settings_screen.dart';
import 'inventory_screen.dart';
import 'purchase_lists_screen.dart';
import 'fixed_deposit_screen.dart';
import 'subscription_screen.dart';
import 'business_analytics_screen.dart';
import '../services/security_service.dart';
import '../services/notification_service.dart';
import '../models/user_profile.dart';
import '../widgets/calculator_sheet.dart';

final _currency = NumberFormat.currency(locale: 'en_IN', symbol: '₹');

class DashboardScreen extends StatefulWidget {
  const DashboardScreen({super.key});

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> {
  final _service = LedgerService();
  String? _filter; // null = all, 'synced', 'personal', 'business'
  String _search = '';
  bool _hasCheckedBroadcast = false;
  bool _dismissedBroadcastBanner = false;
  String? _lastNotifiedBroadcastMsg;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _checkAdminBroadcast();
      _checkAppForceUpdate();
    });
  }

  bool _isVersionUpToDate(String installedStr, String targetStr) {
    if (installedStr.trim().isEmpty || targetStr.trim().isEmpty) return true;
    if (installedStr.trim() == targetStr.trim()) return true;

    try {
      final installedParts = installedStr.trim().split('+')[0].split('.').map((e) => int.tryParse(e) ?? 0).toList();
      final targetParts = targetStr.trim().split('+')[0].split('.').map((e) => int.tryParse(e) ?? 0).toList();

      for (int i = 0; i < 3; i++) {
        final inst = i < installedParts.length ? installedParts[i] : 0;
        final targ = i < targetParts.length ? targetParts[i] : 0;
        if (inst > targ) return true;
        if (inst < targ) return false;
      }
      return true;
    } catch (_) {
      return installedStr.trim() == targetStr.trim();
    }
  }

  void _checkAppForceUpdate() async {
    final config = await AdminService().getConfig();
    if (!mounted) return;

    if (!config.isForceUpdateEnabled) return;

    final targetVersion = config.targetVersion.trim();
    final prefs = Provider.of<UserPrefsProvider>(context, listen: false);

    if (prefs.dismissedUpdateVersion == targetVersion) return;

    try {
      final pkgInfo = await PackageInfo.fromPlatform();
      final installedVersion = pkgInfo.version.trim();
      if (_isVersionUpToDate(installedVersion, targetVersion)) return;
    } catch (_) {}

    final msg = config.updateMessage.trim();
    final url = config.updateUrl.trim();

    if (msg.isNotEmpty && url.isNotEmpty) {
      showDialog(
        context: context,
        barrierDismissible: false,
        builder: (ctx) => AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
          title: const Row(
            children: [
              Icon(Icons.system_update, color: AppColors.primary, size: 28),
              SizedBox(width: 8),
              Text('App Update Available'),
            ],
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(msg, style: const TextStyle(fontSize: 14, height: 1.4)),
              const SizedBox(height: 12),
              const Text('If you have already installed the update, tap "I Have Updated" below.', style: TextStyle(fontSize: 12, color: Colors.grey)),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () {
                prefs.setDismissedUpdateVersion(targetVersion);
                Navigator.pop(ctx);
              },
              child: const Text('I Have Updated'),
            ),
            FilledButton.icon(
              style: FilledButton.styleFrom(backgroundColor: AppColors.primary),
              icon: const Icon(Icons.download),
              label: const Text('Download APK'),
              onPressed: () async {
                final uri = Uri.parse(url);
                if (await canLaunchUrl(uri)) {
                  await launchUrl(uri, mode: LaunchMode.externalApplication);
                }
              },
            ),
          ],
        ),
      );
    }
  }

  void _checkAdminBroadcast() async {
    if (_hasCheckedBroadcast) return;
    _hasCheckedBroadcast = true;

    final config = await AdminService().getConfig();
    if (!mounted) return;

    if (!config.isBroadcastActive) return;

    final broadcastMsg = config.broadcastMessage.trim();
    if (broadcastMsg.isEmpty) return;

    Color headerBg = Colors.blue.shade700;
    IconData headerIcon = Icons.campaign;
    String headerTitle = '📢 Admin Announcement';

    if (config.broadcastSeverity == 'warning') {
      headerBg = Colors.amber.shade900;
      headerIcon = Icons.warning_amber_rounded;
      headerTitle = '⚠️ Important Announcement';
    } else if (config.broadcastSeverity == 'critical') {
      headerBg = Colors.red.shade900;
      headerIcon = Icons.error_outline;
      headerTitle = '🚨 Critical Announcement';
    }

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        titlePadding: EdgeInsets.zero,
        title: Container(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
          decoration: BoxDecoration(
            color: headerBg,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
          ),
          child: Row(
            children: [
              Icon(headerIcon, color: Colors.white, size: 28),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  headerTitle,
                  style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 17),
                ),
              ),
            ],
          ),
        ),
        content: Padding(
          padding: const EdgeInsets.only(top: 8),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                broadcastMsg,
                style: const TextStyle(fontSize: 15, height: 1.4, fontWeight: FontWeight.w500),
              ),
            ],
          ),
        ),
        actions: [
          FilledButton.icon(
            style: FilledButton.styleFrom(
              backgroundColor: headerBg,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            ),
            icon: const Icon(Icons.check_circle_outline),
            label: const Text('Got It / Close', style: TextStyle(fontWeight: FontWeight.bold)),
            onPressed: () {
              Navigator.pop(ctx);
            },
          ),
        ],
      ),
    );
  }

  void _showFullBroadcastDialog(BuildContext context, AdminConfig config, String msg) {
    Color headerBg = Colors.blue.shade700;
    IconData headerIcon = Icons.campaign;
    String headerTitle = '📢 Admin Announcement';

    if (config.broadcastSeverity == 'warning') {
      headerBg = Colors.amber.shade900;
      headerIcon = Icons.warning_amber_rounded;
      headerTitle = '⚠️ Important Announcement';
    } else if (config.broadcastSeverity == 'critical') {
      headerBg = Colors.red.shade900;
      headerIcon = Icons.error_outline;
      headerTitle = '🚨 Critical Announcement';
    }

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        titlePadding: EdgeInsets.zero,
        title: Container(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
          decoration: BoxDecoration(
            color: headerBg,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
          ),
          child: Row(
            children: [
              Icon(headerIcon, color: Colors.white, size: 26),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  headerTitle,
                  style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 16),
                ),
              ),
            ],
          ),
        ),
        content: SingleChildScrollView(
          child: Text(
            msg,
            style: const TextStyle(fontSize: 14, height: 1.45, fontWeight: FontWeight.w500),
          ),
        ),
        actions: [
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: headerBg),
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Close'),
          ),
        ],
      ),
    );
  }

  void _showQuickToolsModal(BuildContext context, UserProfile? profile, AppLocalizations l10n) {
    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(width: 40, height: 4, decoration: BoxDecoration(color: Colors.grey.shade400, borderRadius: BorderRadius.circular(2))),
              const SizedBox(height: 16),
              const Text('Business & Financial Tools', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 17)),
              const SizedBox(height: 20),
              GridView.count(
                shrinkWrap: true,
                crossAxisCount: 3,
                mainAxisSpacing: 16,
                crossAxisSpacing: 16,
                children: [
                  _buildQuickToolTile(ctx, 'Purchase Lists', Icons.checklist_outlined, Colors.purple, () {
                    Navigator.pop(ctx);
                    if (SubscriptionGate.check(context, profile)) {
                      Navigator.push(context, SlideFadeRoute(page: const PurchaseListsScreen()));
                    }
                  }),
                  _buildQuickToolTile(ctx, 'Bank FDs', Icons.account_balance_outlined, Colors.blue, () {
                    Navigator.pop(ctx);
                    if (SubscriptionGate.check(context, profile)) {
                      Navigator.push(context, SlideFadeRoute(page: const FixedDepositScreen()));
                    }
                  }),
                  _buildQuickToolTile(ctx, 'Reminders', Icons.notifications_active_outlined, Colors.orange, () {
                    Navigator.pop(ctx);
                    Navigator.push(context, SlideFadeRoute(page: const RemindersScreen()));
                  }),
                  _buildQuickToolTile(ctx, 'How to Use', Icons.help_outline, Colors.teal, () {
                    Navigator.pop(ctx);
                    Navigator.push(context, SlideFadeRoute(page: const HelpScreen()));
                  }),
                  _buildQuickToolTile(ctx, 'Settings', Icons.settings_outlined, Colors.grey.shade700, () {
                    Navigator.pop(ctx);
                    Navigator.push(context, SlideFadeRoute(page: const SettingsScreen()));
                  }),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildQuickToolTile(BuildContext ctx, String label, IconData icon, Color color, VoidCallback onTap) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(16),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          CircleAvatar(
            backgroundColor: color.withValues(alpha: 0.15),
            radius: 22,
            child: Icon(icon, color: color, size: 22),
          ),
          const SizedBox(height: 6),
          Text(label, style: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold), textAlign: TextAlign.center, maxLines: 1),
        ],
      ),
    );
  }

  List<Widget> _buildAppBarActions(BuildContext context, UserProfile? profile, AppLocalizations l10n) {
    final screenWidth = MediaQuery.of(context).size.width;
    final userPrefs = Provider.of<UserPrefsProvider>(context, listen: false);
    final isDesktopMode = userPrefs.layoutMode == 'desktop' || (userPrefs.layoutMode == 'auto' && screenWidth > 620);

    if (isDesktopMode) {
      return [
        IconButton(
          icon: const Icon(Icons.trending_up),
          tooltip: 'Business Health & Daybook',
          onPressed: () {
            if (SubscriptionGate.check(context, profile)) {
              Navigator.push(context, SlideFadeRoute(page: const BusinessAnalyticsScreen()));
            }
          },
        ),
        IconButton(
          icon: const Icon(Icons.inventory_2_outlined),
          tooltip: l10n.inventoryAndStock,
          onPressed: () {
            if (SubscriptionGate.check(context, profile)) {
              Navigator.push(context, SlideFadeRoute(page: const InventoryScreen()));
            }
          },
        ),
        IconButton(
          icon: const Icon(Icons.checklist_outlined),
          tooltip: l10n.billsAndPurchaseLists,
          onPressed: () {
            if (SubscriptionGate.check(context, profile)) {
              Navigator.push(context, SlideFadeRoute(page: const PurchaseListsScreen()));
            }
          },
        ),
        IconButton(
          icon: const Icon(Icons.calculate_outlined),
          tooltip: l10n.smartCalculator,
          onPressed: () {
            if (SubscriptionGate.check(context, profile)) {
              CalculatorSheet.show(context);
            }
          },
        ),
        IconButton(
          icon: const Icon(Icons.notifications_active_outlined),
          tooltip: l10n.reminders,
          onPressed: () => Navigator.push(context, SlideFadeRoute(page: const RemindersScreen())),
        ),
        IconButton(
          icon: const Icon(Icons.account_balance_outlined),
          tooltip: l10n.bankFdsAndInterest,
          onPressed: () {
            if (SubscriptionGate.check(context, profile)) {
              Navigator.push(context, SlideFadeRoute(page: const FixedDepositScreen()));
            }
          },
        ),
        IconButton(
          icon: const Icon(Icons.settings_outlined),
          tooltip: l10n.settings,
          onPressed: () => Navigator.push(context, SlideFadeRoute(page: const SettingsScreen())),
        ),
        _buildPopupMenu(context, l10n),
      ];
    } else {
      return [
        IconButton(
          icon: const Icon(Icons.inventory_2_outlined),
          tooltip: l10n.inventoryAndStock,
          onPressed: () {
            if (SubscriptionGate.check(context, profile)) {
              Navigator.push(context, SlideFadeRoute(page: const InventoryScreen()));
            }
          },
        ),
        IconButton(
          icon: const Icon(Icons.trending_up),
          tooltip: 'Business Daybook',
          onPressed: () {
            if (SubscriptionGate.check(context, profile)) {
              Navigator.push(context, SlideFadeRoute(page: const BusinessAnalyticsScreen()));
            }
          },
        ),
        IconButton(
          icon: const Icon(Icons.calculate_outlined),
          tooltip: l10n.smartCalculator,
          onPressed: () {
            if (SubscriptionGate.check(context, profile)) {
              CalculatorSheet.show(context);
            }
          },
        ),
        IconButton(
          icon: const Icon(Icons.grid_view),
          tooltip: 'More Business Tools',
          onPressed: () => _showQuickToolsModal(context, profile, l10n),
        ),
        _buildPopupMenu(context, l10n),
      ];
    }
  }

  Widget _buildPopupMenu(BuildContext context, AppLocalizations l10n) {
    return PopupMenuButton<String>(
      icon: const Icon(Icons.more_vert),
      onSelected: (v) async {
        if (v == 'security') {
          Navigator.push(
            context,
            SlideFadeRoute(
              page: PinLockScreen(
                setupMode: true,
                onUnlocked: () => Navigator.pop(context),
              ),
            ),
          );
        } else if (v == 'clear_pin') {
          final confirmed = await showDialog<bool>(
            context: context,
            builder: (ctx) => AlertDialog(
              title: Text(l10n.clearPin),
              content: Text(l10n.clearPinWarning),
              actions: [
                TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(l10n.cancel)),
                TextButton(
                  onPressed: () => Navigator.pop(ctx, true),
                  child: Text(l10n.delete, style: const TextStyle(color: Colors.red)),
                ),
              ],
            ),
          );

          if (confirmed == true) {
            await SecurityService().clearPin();
            if (context.mounted) {
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(content: Text(l10n.settled)),
              );
            }
          }
        } else if (v == 'logout') {
          await GoogleSignIn().signOut();
          await FirebaseAuth.instance.signOut();
        }
      },
      itemBuilder: (_) => const [
        PopupMenuItem(value: 'security', child: Text('Set App PIN')),
        PopupMenuItem(value: 'clear_pin', child: Text('Clear App PIN')),
        PopupMenuItem(value: 'logout', child: Text('Logout')),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;

    return StreamBuilder<UserProfile?>(
      stream: _service.watchCurrentUserProfile(),
      builder: (context, profileSnap) {
        final profile = profileSnap.data;
        final userPrefs = Provider.of<UserPrefsProvider>(context, listen: false);

        final bool isPremium;
        if (profileSnap.hasData && profile != null) {
          isPremium = profile.isPremiumActive;
          userPrefs.setCachedIsPremium(isPremium);
        } else {
          isPremium = userPrefs.cachedIsPremium;
        }

        return DefaultTabController(
          length: 2,
          child: Scaffold(
            appBar: AppBar(
              title: Text(l10n.moneyManage),
              actions: _buildAppBarActions(context, profile, l10n),
              bottom: TabBar(
                tabs: [
                  Tab(text: l10n.contacts),
                  Tab(text: l10n.account),
                ],
                indicatorColor: Colors.white,
                labelColor: Colors.white,
                unselectedLabelColor: Colors.white70,
              ),
            ),
            body: Column(
              children: [
                // Live Streamed Active Global Broadcast Banner & Push Notifications
                StreamBuilder<AdminConfig>(
                  stream: AdminService().watchConfig(),
                  builder: (context, snapshot) {
                    final config = snapshot.data;
                    if (config == null) return const SizedBox.shrink();

                    // 1. Separate Push Notification Campaign Handler
                    if (config.isPushNotificationActive) {
                      final notifTitle = config.notificationTitle.trim();
                      final notifMsg = config.notificationMessage.trim();

                      if (config.notificationScheduleType == 'daily_time') {
                        final List<ScheduledPushNotification> allScheduledSlots = [];

                        if (notifMsg.isNotEmpty) {
                          allScheduledSlots.add(ScheduledPushNotification(
                            id: 'primary',
                            title: notifTitle.isEmpty ? '📢 App Notification' : notifTitle,
                            body: notifMsg,
                            dailyTime: config.notificationDailyTime,
                            isEnabled: true,
                          ));
                        }

                        allScheduledSlots.addAll(config.scheduledPushNotifications);

                        NotificationService().scheduleMultipleDailyAdminNotifications(allScheduledSlots);
                      } else if (_lastNotifiedBroadcastMsg != notifMsg && notifMsg.isNotEmpty) {
                        _lastNotifiedBroadcastMsg = notifMsg;
                        NotificationService().showAdminAnnouncementNotification(
                          title: notifTitle.isEmpty ? '📢 App Notification' : notifTitle,
                          body: notifMsg,
                        );
                      }
                    } else {
                      // Cancel and clear all admin announcement notifications when reset / disabled!
                      NotificationService().cancelAdminAnnouncementNotifications();
                    }

                    // 2. Separate In-App Banner Announcement Handler
                    if (_dismissedBroadcastBanner || !config.isBroadcastActive) {
                      return const SizedBox.shrink();
                    }

                    final msg = config.broadcastMessage.trim();
                    if (msg.isEmpty) return const SizedBox.shrink();

                    Color bannerBg = Colors.blue.shade50;
                    Color borderColor = Colors.blue.shade300;
                    Color iconColor = Colors.blue.shade800;

                    if (config.broadcastSeverity == 'warning') {
                      bannerBg = Colors.amber.shade50;
                      borderColor = Colors.amber.shade300;
                      iconColor = Colors.amber.shade900;
                    } else if (config.broadcastSeverity == 'critical') {
                      bannerBg = Colors.red.shade50;
                      borderColor = Colors.red.shade300;
                      iconColor = Colors.red.shade900;
                    }

                    final isLongMsg = msg.length > 80 || msg.contains('\n');

                    return Container(
                      margin: const EdgeInsets.fromLTRB(16, 10, 16, 0),
                      padding: const EdgeInsets.fromLTRB(12, 8, 8, 8),
                      decoration: BoxDecoration(
                        color: bannerBg,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: borderColor, width: 1.2),
                      ),
                      child: Row(
                        children: [
                          Icon(Icons.campaign, color: iconColor, size: 20),
                          const SizedBox(width: 8),
                          Expanded(
                            child: GestureDetector(
                              onTap: isLongMsg ? () => _showFullBroadcastDialog(context, config, msg) : null,
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Text(
                                    msg,
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: iconColor, height: 1.3),
                                  ),
                                  if (isLongMsg)
                                    Padding(
                                      padding: const EdgeInsets.only(top: 2),
                                      child: Text(
                                        'Tap to read full announcement...',
                                        style: TextStyle(fontSize: 10, color: iconColor, fontWeight: FontWeight.bold, decoration: TextDecoration.underline),
                                      ),
                                    ),
                                ],
                              ),
                            ),
                          ),
                          IconButton(
                            icon: Icon(Icons.close, size: 16, color: iconColor),
                            padding: EdgeInsets.zero,
                            constraints: const BoxConstraints(),
                            tooltip: 'Dismiss Announcement',
                            onPressed: () => setState(() => _dismissedBroadcastBanner = true),
                          ),
                        ],
                      ),
                    );
                  },
                ),

                Expanded(
                  child: TabBarView(
                    children: [
                      _ContactsTab(
                        service: _service,
                        filter: _filter,
                        search: _search,
                        onFilterChanged: (v) => setState(() => _filter = v),
                        onSearchChanged: (v) => setState(() => _search = v),
                      ),
                      _AccountTab(service: _service),
                    ],
                  ),
                ),
              ],
            ),
            floatingActionButton: Builder(builder: (context) {
              final tabController = DefaultTabController.of(context);

              return ListenableBuilder(
                listenable: tabController,
                builder: (context, _) {
                  final isAccountTab = tabController.index == 1;

                  if (!isPremium) {
                    return FloatingActionButton.extended(
                      onPressed: () => SubscriptionScreen.show(context),
                      icon: const Icon(Icons.star, color: Colors.amber),
                      label: const Text('Upgrade to Premium'),
                      backgroundColor: AppColors.primary,
                    );
                  }

                  if (isAccountTab) {
                    return FloatingActionButton.extended(
                      heroTag: 'add_bank',
                      onPressed: () => Navigator.push(
                        context,
                        SlideFadeRoute(page: const AddContactScreen(forcedMode: ContactMode.bank)),
                      ),
                      icon: const Icon(Icons.account_balance),
                      label: Text(l10n.addBank),
                      backgroundColor: AppColors.primary,
                    );
                  }

                  return FloatingActionButton(
                    heroTag: 'add_menu',
                    backgroundColor: AppColors.primary,
                    child: const Icon(Icons.add),
                    onPressed: () {
                      showModalBottomSheet(
                        context: context,
                        shape: const RoundedRectangleBorder(
                          borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
                        ),
                        builder: (ctx) => SafeArea(
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const SizedBox(height: 8),
                              Center(
                                child: Container(
                                  width: 40,
                                  height: 4,
                                  decoration: BoxDecoration(
                                    color: Colors.grey.shade300,
                                    borderRadius: BorderRadius.circular(2),
                                  ),
                                ),
                              ),
                              const SizedBox(height: 16),
                              ListTile(
                                leading: CircleAvatar(
                                  backgroundColor: AppColors.primary.withValues(alpha: 0.1),
                                  child: const Icon(Icons.person_add, color: AppColors.primary),
                                ),
                                title: Text(l10n.addContact, style: const TextStyle(fontWeight: FontWeight.bold)),
                                onTap: () {
                                  Navigator.pop(ctx);
                                  Navigator.push(context, SlideFadeRoute(page: const AddContactScreen()));
                                },
                              ),
                              ListTile(
                                leading: CircleAvatar(
                                  backgroundColor: Colors.orange.shade700.withValues(alpha: 0.1),
                                  child: Icon(Icons.call_split, color: Colors.orange.shade700),
                                ),
                                title: Text(l10n.splitBill, style: const TextStyle(fontWeight: FontWeight.bold)),
                                onTap: () {
                                  Navigator.pop(ctx);
                                  Navigator.push(context, SlideFadeRoute(page: const SplitBillScreen()));
                                },
                              ),
                              const SizedBox(height: 16),
                            ],
                          ),
                        ),
                      );
                    },
                  );
                },
              );
            }),
          ),
        );
      },
    );
  }
}

class _ContactsTab extends StatefulWidget {
  final LedgerService service;
  final String? filter;
  final String search;
  final Function(String?) onFilterChanged;
  final Function(String) onSearchChanged;

  const _ContactsTab({
    required this.service,
    required this.filter,
    required this.search,
    required this.onFilterChanged,
    required this.onSearchChanged,
  });

  @override
  State<_ContactsTab> createState() => _ContactsTabState();
}

class _ContactsTabState extends State<_ContactsTab> {
  late final ScrollController _scrollCtrl;
  bool _showSummaryCard = true;

  @override
  void initState() {
    super.initState();
    _scrollCtrl = ScrollController();
    _scrollCtrl.addListener(_onScroll);
  }

  @override
  void dispose() {
    _scrollCtrl.removeListener(_onScroll);
    _scrollCtrl.dispose();
    super.dispose();
  }

  void _onScroll() {
    if (_scrollCtrl.offset > 40 && _scrollCtrl.position.userScrollDirection == ScrollDirection.reverse) {
      if (_showSummaryCard) {
        setState(() => _showSummaryCard = false);
      }
    } else if (_scrollCtrl.position.userScrollDirection == ScrollDirection.forward || _scrollCtrl.offset <= 10) {
      if (!_showSummaryCard) {
        setState(() => _showSummaryCard = true);
      }
    }
  }

  Widget _buildFilterChoiceChip(String label, String? filterValue, {Color? color}) {
    final isSelected = widget.filter == filterValue;
    final chipColor = color ?? AppColors.primary;

    return ChoiceChip(
      label: Text(label),
      selected: isSelected,
      selectedColor: chipColor.withValues(alpha: 0.18),
      labelStyle: TextStyle(
        fontSize: 12,
        color: isSelected ? chipColor : Colors.grey.shade700,
        fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
      ),
      onSelected: (selected) {
        if (selected) {
          widget.onFilterChanged(filterValue);
        } else {
          widget.onFilterChanged(null);
        }
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final userPrefs = Provider.of<UserPrefsProvider>(context);

    return StreamBuilder<List<LedgerContact>>(
      stream: widget.service.watchContacts(),
      builder: (context, contactSnap) {
        if (!contactSnap.hasData) {
          return const Center(child: CircularProgressIndicator());
        }
        final allNonBankContacts = contactSnap.data!.where((c) => c.mode != ContactMode.bank).toList();
        var contacts = List<LedgerContact>.from(allNonBankContacts);

        final syncedCount = allNonBankContacts.where((c) => c.isLinked && c.enableSync).length;
        final personalCount = allNonBankContacts.where((c) => c.mode == ContactMode.personal).length;
        final businessCount = allNonBankContacts.where((c) => c.mode == ContactMode.business).length;

        if (widget.filter == 'synced') {
          contacts = contacts.where((c) => c.isLinked && c.enableSync).toList();
        } else if (widget.filter == 'personal') {
          contacts = contacts.where((c) => c.mode == ContactMode.personal).toList();
        } else if (widget.filter == 'business') {
          contacts = contacts.where((c) => c.mode == ContactMode.business).toList();
        }

        if (widget.search.isNotEmpty) {
          final query = widget.search.toLowerCase();
          contacts = contacts.where((c) {
            final matchesName = c.name.toLowerCase().contains(query);
            final matchesPhone = c.phone.toLowerCase().contains(query);
            final matchesCategory = (c.category ?? '').toLowerCase().contains(query);
            final matchesSync = (query == 'sync' || query == '2-way' || query == 'synced') && c.isLinked;
            return matchesName || matchesPhone || matchesCategory || matchesSync;
          }).toList();
        }

        // Sort contacts: Pinned contacts first (Max 3), then by date
        contacts.sort((a, b) {
          final aKey = a.linkedUid ?? a.id;
          final bKey = b.linkedUid ?? b.id;

          final aPinned = userPrefs.isContactPinned(aKey) || userPrefs.isContactPinned(a.id);
          final bPinned = userPrefs.isContactPinned(bKey) || userPrefs.isContactPinned(b.id);

          if (aPinned && !bPinned) return -1;
          if (!aPinned && bPinned) return 1;
          return b.createdAt.compareTo(a.createdAt);
        });

        return StreamBuilder<List<LedgerTransaction>>(
          stream: widget.service.watchAllTransactions(),
          builder: (context, txnSnap) {
            final allTxns = txnSnap.data ?? [];
            final byContact = <String, List<LedgerTransaction>>{};
            for (final t in allTxns) {
              byContact.putIfAbsent(t.contactId, () => []).add(t);
            }
            final totals = LedgerService.dashboardTotals(contacts, byContact);

            return Column(
              children: [
                AnimatedCrossFade(
                  firstChild: _SummaryCard(totals: totals),
                  secondChild: const SizedBox.shrink(),
                  crossFadeState: _showSummaryCard ? CrossFadeState.showFirst : CrossFadeState.showSecond,
                  duration: const Duration(milliseconds: 250),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
                  child: PressScale(
                    onTap: () => launchUrl(
                      Uri.parse('https://omg10.com/4/11783062'),
                      mode: LaunchMode.externalApplication,
                    ),
                    child: Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: Colors.amber.shade50,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: Colors.amber.shade300),
                      ),
                      child: Row(
                        children: [
                          Icon(Icons.stars, color: Colors.amber.shade800),
                          const SizedBox(width: 10),
                          const Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Support Project Development',
                                  style: TextStyle(
                                    fontWeight: FontWeight.bold,
                                    fontSize: 12,
                                  ),
                                ),
                                Text(
                                  'Tap here to check out special offers & support us!',
                                  style: TextStyle(fontSize: 10, color: Colors.black54),
                                ),
                              ],
                            ),
                          ),
                          Icon(Icons.arrow_forward_ios, size: 14, color: Colors.amber.shade800),
                        ],
                      ),
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 2),
                  child: Row(
                    children: [
                      Expanded(
                        child: TextField(
                          decoration: InputDecoration(
                            hintText: l10n.searchContacts,
                            prefixIcon: const Icon(Icons.search, size: 20),
                            isDense: true,
                            contentPadding: const EdgeInsets.symmetric(vertical: 8),
                            filled: true,
                            fillColor: Colors.grey.shade100,
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(10),
                              borderSide: BorderSide.none,
                            ),
                          ),
                          onChanged: widget.onSearchChanged,
                        ),
                      ),
                    ],
                  ),
                ),

                // Visible Touch Filter Chips (100% Instant Filter Reset)
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 2, 16, 4),
                  child: SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: [
                        _buildFilterChoiceChip('All (${allNonBankContacts.length})', null),
                        const SizedBox(width: 6),
                        _buildFilterChoiceChip('🔗 2-Way Synced ($syncedCount)', 'synced', color: Colors.blue),
                        const SizedBox(width: 6),
                        _buildFilterChoiceChip('Personal ($personalCount)', 'personal'),
                        const SizedBox(width: 6),
                        _buildFilterChoiceChip('Business ($businessCount)', 'business'),
                      ],
                    ),
                  ),
                ),

                Expanded(
                  child: contacts.isEmpty
                      ? Center(child: Text(l10n.noContacts))
                      : ListView.builder(
                          controller: _scrollCtrl,
                          padding: const EdgeInsets.only(top: 4, bottom: 100),
                          itemCount: contacts.length,
                          itemBuilder: (context, i) {
                            final c = contacts[i];
                            final contactTxns = (byContact[c.id] ?? []) + (c.linkedUid != null ? (byContact[c.linkedUid!] ?? []) : []);
                            final bal = LedgerService.contactBalance(c, contactTxns);
                            return _ContactTile(contact: c, balance: bal);
                          },
                        ),
                ),
              ],
            );
          },
        );
      },
    );
  }
}

class _AccountTab extends StatefulWidget {
  final LedgerService service;
  const _AccountTab({required this.service});

  @override
  State<_AccountTab> createState() => _AccountTabState();
}

class _AccountTabState extends State<_AccountTab> {
  String _search = '';
  TxnDirection? _directionFilter;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;

    return StreamBuilder<List<LedgerContact>>(
      stream: widget.service.watchContacts(),
      builder: (context, contactSnap) {
        final allContacts = contactSnap.data ?? [];
        final banks = allContacts.where((c) => c.mode == ContactMode.bank).toList();

        return StreamBuilder<List<LedgerTransaction>>(
          stream: widget.service.watchAllTransactions(),
          builder: (context, txnSnap) {
            var allTxns = txnSnap.data ?? [];

            final byContact = <String, List<LedgerTransaction>>{};
            for (final t in allTxns) {
              byContact.putIfAbsent(t.contactId, () => []).add(t);
            }

            final liveTotalBalance = LedgerService.calculateLiveBankBalance(allContacts, byContact);

            if (_search.isNotEmpty) {
              final query = _search.toLowerCase();
              allTxns = allTxns.where((t) {
                final contact = allContacts.firstWhere(
                  (c) => c.id == t.contactId || c.linkedUid == t.contactId,
                  orElse: () => LedgerContact(
                      id: '',
                      name: 'Unknown',
                      phone: '',
                      mode: ContactMode.personal,
                      createdAt: DateTime.now()),
                );
                final matchesName = contact.name.toLowerCase().contains(query);
                final matchesNote = (t.note ?? '').toLowerCase().contains(query);
                return matchesName || matchesNote;
              }).toList();
            }

            if (_directionFilter != null) {
              allTxns = allTxns.where((t) => t.direction == _directionFilter).toList();
            }

            return Column(
              children: [
                _BankBalanceCard(balance: liveTotalBalance),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: Row(
                    children: [
                      Text('My Banks',
                          style: TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.bold,
                              color: Colors.grey.shade700)),
                      const Spacer(),
                      const Icon(Icons.account_balance_wallet_outlined,
                          size: 16, color: Colors.grey),
                    ],
                  ),
                ),
                const SizedBox(height: 8),
                SizedBox(
                  height: 90,
                  child: banks.isEmpty
                      ? Center(child: Text(l10n.noContacts, style: const TextStyle(fontSize: 12, color: Colors.grey)))
                      : ListView.builder(
                          scrollDirection: Axis.horizontal,
                          padding: const EdgeInsets.symmetric(horizontal: 12),
                          itemCount: banks.length,
                          itemBuilder: (context, idx) {
                            final b = banks[idx];
                            final bal = LedgerService.contactBalance(b, byContact[b.id] ?? []);
                            return _BankCard(bank: b, balance: bal);
                          },
                        ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
                  child: Row(
                    children: [
                      Expanded(
                        child: TextField(
                          decoration: InputDecoration(
                            hintText: l10n.searchTxn,
                            prefixIcon: const Icon(Icons.search, size: 20),
                            isDense: true,
                            contentPadding: const EdgeInsets.symmetric(vertical: 8),
                            filled: true,
                            fillColor: Colors.grey.shade100,
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(10),
                              borderSide: BorderSide.none,
                            ),
                          ),
                          onChanged: (val) => setState(() => _search = val),
                        ),
                      ),
                      const SizedBox(width: 8),
                      PopupMenuButton<String>(
                        icon: const Icon(Icons.filter_list, color: AppColors.primary),
                        onSelected: (val) {
                          setState(() {
                            if (val == 'all') {
                              _directionFilter = null;
                            } else if (val == 'got') {
                              _directionFilter = TxnDirection.got;
                            } else if (val == 'gave') {
                              _directionFilter = TxnDirection.gave;
                            }
                          });
                        },
                        itemBuilder: (_) => [
                          PopupMenuItem(value: 'all', child: Text(l10n.all)),
                          PopupMenuItem(value: 'got', child: Text(l10n.deposit)),
                          PopupMenuItem(value: 'gave', child: Text(l10n.withdraw)),
                        ],
                      ),
                    ],
                  ),
                ),
                Expanded(
                  child: allTxns.isEmpty
                      ? const Center(child: Text('No transactions yet.', style: TextStyle(color: Colors.grey)))
                      : ListView.builder(
                          padding: const EdgeInsets.only(bottom: 100),
                          itemCount: allTxns.length,
                          itemBuilder: (context, idx) {
                            final txn = allTxns[idx];
                            final contactName = allContacts
                                .firstWhere((c) => c.id == txn.contactId || c.linkedUid == txn.contactId,
                                    orElse: () => LedgerContact(
                                        id: '',
                                        name: 'Unknown',
                                        phone: '',
                                        mode: ContactMode.personal,
                                        createdAt: DateTime.now()))
                                .name;
                            return _TxnTile(txn: txn, contactName: contactName, allContacts: allContacts);
                          },
                        ),
                ),
              ],
            );
          },
        );
      },
    );
  }
}

class _BankCard extends StatelessWidget {
  final LedgerContact bank;
  final double balance;

  const _BankCard({required this.bank, required this.balance});

  @override
  Widget build(BuildContext context) {
    return PressScale(
      onTap: () => Navigator.push(
        context,
        SlideFadeRoute(page: ContactDetailScreen(contact: bank)),
      ),
      child: Container(
        width: 140,
        margin: const EdgeInsets.symmetric(horizontal: 4),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: Colors.blue.shade50,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: Colors.blue.shade200),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Row(
              children: [
                const Icon(Icons.account_balance, size: 16, color: Colors.blue),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    bank.name,
                    style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              _currency.format(balance),
              style: TextStyle(
                fontWeight: FontWeight.bold,
                fontSize: 14,
                color: balance >= 0 ? Colors.blue.shade900 : Colors.red,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _TxnTile extends StatelessWidget {
  final LedgerTransaction txn;
  final String contactName;
  final List<LedgerContact> allContacts;

  const _TxnTile({
    required this.txn,
    required this.contactName,
    required this.allContacts,
  });

  @override
  Widget build(BuildContext context) {
    final dateFmt = DateFormat('dd MMM, h:mm a');
    final isGot = txn.direction == TxnDirection.got;
    final contact = allContacts.firstWhere(
      (c) => c.id == txn.contactId || c.linkedUid == txn.contactId,
      orElse: () => LedgerContact(
        id: '',
        name: contactName,
        phone: '',
        mode: ContactMode.personal,
        createdAt: DateTime.now(),
      ),
    );

    final isBankTxn = contact.mode == ContactMode.bank;

    return PressScale(
      onTap: () {
        Navigator.push(
          context,
          SlideFadeRoute(page: ContactDetailScreen(contact: contact)),
        );
      },
      child: Card(
        margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
        child: ListTile(
          leading: CircleAvatar(
            backgroundColor: isGot ? AppColors.got.withValues(alpha: 0.15) : AppColors.gave.withValues(alpha: 0.15),
            child: Icon(
              isGot ? Icons.arrow_downward : Icons.arrow_upward,
              color: isGot ? AppColors.got : AppColors.gave,
              size: 16,
            ),
          ),
          title: Row(
            children: [
              Expanded(child: Text(contactName, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14))),
              Text(
                '${isGot ? "+" : "-"} ${_currency.format(txn.amount)}',
                style: TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: 14,
                  color: isGot ? AppColors.got : AppColors.gave,
                ),
              ),
            ],
          ),
          subtitle: Row(
            children: [
              Text(dateFmt.format(txn.date), style: const TextStyle(fontSize: 10, color: Colors.grey)),
              if (isBankTxn) ...[
                const SizedBox(width: 6),
                const Icon(Icons.account_balance, size: 10, color: Colors.blue),
              ],
              if (txn.type == TransactionType.interest) ...[
                const SizedBox(width: 6),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
                  decoration: BoxDecoration(color: Colors.blue.shade50, borderRadius: BorderRadius.circular(4)),
                  child: const Text('INT', style: TextStyle(fontSize: 8, color: Colors.blue, fontWeight: FontWeight.bold)),
                ),
              ],
              const Spacer(),
              if (txn.note != null)
                Expanded(
                  child: Text(
                    txn.note!,
                    textAlign: TextAlign.right,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 10, fontStyle: FontStyle.italic),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _BankBalanceCard extends StatelessWidget {
  final double balance;
  const _BankBalanceCard({required this.balance});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final userPrefs = Provider.of<UserPrefsProvider>(context);

    return Container(
      width: double.infinity,
      margin: const EdgeInsets.all(16),
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: userPrefs.heroGradient,
        borderRadius: userPrefs.cardRadius,
        boxShadow: [
          BoxShadow(color: userPrefs.primaryColor.withValues(alpha: 0.3), blurRadius: 10, offset: const Offset(0, 4))
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(l10n.totalBankBalance, style: const TextStyle(color: Colors.white70, fontSize: 13)),
              const Icon(Icons.account_balance, color: Colors.white54, size: 20),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            _currency.format(balance),
            style: const TextStyle(color: Colors.white, fontSize: 32, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 12),
        ],
      ),
    );
  }
}

class _SummaryCard extends StatelessWidget {
  final DashboardTotals totals;
  const _SummaryCard({required this.totals});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final userPrefs = Provider.of<UserPrefsProvider>(context);
    final isNetProfit = totals.net >= 0;

    return Container(
      margin: const EdgeInsets.fromLTRB(14, 12, 14, 0),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        gradient: userPrefs.heroGradient,
        borderRadius: userPrefs.cardRadius,
        boxShadow: [
          BoxShadow(
            color: userPrefs.primaryColor.withValues(alpha: 0.3),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // Net Position Top Row
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.18),
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Text(
                        isNetProfit ? l10n.netProfit : l10n.netLoss,
                        style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.bold),
                      ),
                    ),
                    const SizedBox(height: 6),
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: Text(
                        _currency.format(totals.net.abs()),
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 24,
                          fontWeight: FontWeight.bold,
                          letterSpacing: 0.5,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.15),
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  isNetProfit ? Icons.trending_up : Icons.trending_down,
                  color: isNetProfit ? Colors.greenAccent.shade200 : Colors.redAccent.shade100,
                  size: 22,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),

          // Receivable & Payable Bottom Glass Box (Responsive & Multi-column Fit)
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
            decoration: BoxDecoration(
              color: Colors.black.withValues(alpha: 0.15),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Row(
                    children: [
                      const Icon(Icons.arrow_downward, color: Colors.greenAccent, size: 14),
                      const SizedBox(width: 4),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              l10n.youWillGet,
                              style: const TextStyle(color: Colors.white70, fontSize: 10),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                            FittedBox(
                              fit: BoxFit.scaleDown,
                              alignment: Alignment.centerLeft,
                              child: Text(
                                _currency.format(totals.toReceive),
                                style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.bold),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                Container(width: 1, height: 24, color: Colors.white24, margin: const EdgeInsets.symmetric(horizontal: 8)),
                Expanded(
                  child: Row(
                    children: [
                      const Icon(Icons.arrow_upward, color: Colors.redAccent, size: 14),
                      const SizedBox(width: 4),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              l10n.youWillGive,
                              style: const TextStyle(color: Colors.white70, fontSize: 10),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                            FittedBox(
                              fit: BoxFit.scaleDown,
                              alignment: Alignment.centerLeft,
                              child: Text(
                                _currency.format(totals.toPay),
                                style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.bold),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _ContactTile extends StatelessWidget {
  final LedgerContact contact;
  final double balance;
  const _ContactTile({required this.contact, required this.balance});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final userPrefs = Provider.of<UserPrefsProvider>(context);
    final isReceivable = balance >= 0;
    final isBank = contact.mode == ContactMode.bank;
    final pinKey = contact.linkedUid ?? contact.id;
    final isPinned = userPrefs.isContactPinned(pinKey) || userPrefs.isContactPinned(contact.id);

    return PressScale(
      onTap: () => Navigator.push(
        context,
        SlideFadeRoute(page: ContactDetailScreen(contact: contact)),
      ),
      onLongPress: () async {
        final success = await userPrefs.togglePinContact(pinKey);
        if (!success && context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('📌 Pin Limit Reached: Maximum 3 contacts can be pinned to top.'),
              backgroundColor: Colors.orange,
            ),
          );
        } else if (context.mounted) {
          final nowPinned = userPrefs.isContactPinned(pinKey);
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(nowPinned ? '📌 Pinned "${contact.name}" to top!' : 'Unpinned "${contact.name}"'),
            ),
          );
        }
      },
      child: Card(
        margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 5),
        color: isPinned ? Colors.amber.shade50.withValues(alpha: 0.6) : null,
        shape: isPinned
            ? RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
                side: BorderSide(color: Colors.amber.shade400, width: 1.2),
              )
            : null,
        child: ListTile(
          leading: Stack(
            clipBehavior: Clip.none,
            children: [
              CircleAvatar(
                backgroundColor: AppColors.primary.withValues(alpha: 0.15),
                child: Text(
                  contact.name.isNotEmpty ? contact.name[0].toUpperCase() : '?',
                  style: const TextStyle(color: AppColors.primary, fontWeight: FontWeight.bold),
                ),
              ),
              if (contact.isLinked)
                Positioned(
                  right: -2,
                  bottom: -2,
                  child: Container(
                    padding: const EdgeInsets.all(2),
                    decoration: const BoxDecoration(
                      color: Colors.blue,
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(Icons.sync, color: Colors.white, size: 10),
                  ),
                ),
            ],
          ),
          title: Row(
            children: [
              if (isPinned) ...[
                const Icon(Icons.push_pin, size: 14, color: Colors.amber),
                const SizedBox(width: 4),
              ],
              Expanded(
                child: Text(
                  contact.name,
                  style: TextStyle(
                    fontWeight: isPinned ? FontWeight.bold : FontWeight.w600,
                  ),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              if (contact.isLinked) ...[
                const SizedBox(width: 4),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1.5),
                  decoration: BoxDecoration(
                    color: Colors.blue.shade50,
                    borderRadius: BorderRadius.circular(4),
                    border: Border.all(color: Colors.blue.shade200, width: 0.8),
                  ),
                  child: const Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.sync, size: 9, color: Colors.blue),
                      SizedBox(width: 2),
                      Text(
                        '2-Way',
                        style: TextStyle(fontSize: 8.5, color: Colors.blue, fontWeight: FontWeight.bold),
                      ),
                    ],
                  ),
                ),
              ],
            ],
          ),
          subtitle: Text(
            isBank ? l10n.bank : (contact.mode == ContactMode.business ? (contact.category ?? l10n.business) : l10n.personal),
          ),
          trailing: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(
                    _currency.format(balance.abs()),
                    style: TextStyle(
                      color: balance == 0 ? Colors.grey : (isReceivable ? AppColors.got : AppColors.gave),
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  Text(
                    balance == 0
                        ? l10n.settled
                        : (isBank
                            ? (isReceivable ? l10n.currentBalance : l10n.lossBalance)
                            : (isReceivable ? l10n.youWillGet : l10n.youWillGive)),
                    style: const TextStyle(fontSize: 11, color: Colors.grey),
                  ),
                ],
              ),
              const SizedBox(width: 4),
              IconButton(
                icon: Icon(
                  isPinned ? Icons.push_pin : Icons.push_pin_outlined,
                  size: 18,
                  color: isPinned ? Colors.amber.shade800 : Colors.grey.shade400,
                ),
                tooltip: isPinned ? 'Unpin Contact' : 'Pin Contact to Top (Max 3)',
                onPressed: () async {
                  final success = await userPrefs.togglePinContact(pinKey);
                  if (!success && context.mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text('📌 Pin Limit Reached: Maximum 3 contacts can be pinned to top.'),
                        backgroundColor: Colors.orange,
                      ),
                    );
                  } else if (context.mounted) {
                    final nowPinned = userPrefs.isContactPinned(pinKey);
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text(nowPinned ? '📌 Pinned "${contact.name}" to top!' : 'Unpinned "${contact.name}"'),
                      ),
                    );
                  }
                },
              ),
            ],
          ),
        ),
      ),
    );
  }
}
