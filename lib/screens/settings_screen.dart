import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:money_manage_app/l10n/app_localizations.dart';
import 'package:provider/provider.dart';
import '../services/locale_provider.dart';
import '../services/user_prefs_provider.dart';
import '../services/ledger_service.dart';
import '../services/admin_service.dart';
import '../utils/theme.dart';
import 'legal_screen.dart';
import 'pin_lock_screen.dart';
import 'admin_panel_screen.dart';
import '../services/security_service.dart';

import '../models/user_profile.dart';
import '../widgets/calculator_sheet.dart';
import 'inventory_screen.dart';
import 'purchase_lists_screen.dart';
import 'fixed_deposit_screen.dart';
import 'subscription_screen.dart';
import 'business_analytics_screen.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  int _devTapCount = 0;

  void _handleDevTap() async {
    final config = await AdminService().getConfig();
    if (!mounted) return;

    final currentUser = FirebaseAuth.instance.currentUser;
    final userEmail = (currentUser?.email ?? '').toLowerCase().trim();
    final allowedEmail = config.adminEmail.toLowerCase().trim();

    if (currentUser == null || (userEmail != allowedEmail && userEmail != 'bg00998835@gmail.com')) {
      _devTapCount = 0;
      ScaffoldMessenger.of(context).clearSnackBars();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Access Denied: Only Administrator account ($allowedEmail) can access Admin Panel.'),
          backgroundColor: Colors.red,
        ),
      );
      return;
    }

    _devTapCount++;
    
    if (_devTapCount < 7) {
      if (_devTapCount >= 3) {
        final remaining = 7 - _devTapCount;
        ScaffoldMessenger.of(context).clearSnackBars();
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('You are $remaining steps away from admin access.'),
            duration: const Duration(milliseconds: 500),
          ),
        );
      }
      return;
    }

    _devTapCount = 0; // Reset
    ScaffoldMessenger.of(context).clearSnackBars();

    // Show password prompt
    final pwdCtrl = TextEditingController();
    final success = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Admin Access'),
        content: TextField(
          controller: pwdCtrl,
          obscureText: true,
          decoration: const InputDecoration(hintText: 'Enter Admin Password'),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          TextButton(
            onPressed: () {
              if (pwdCtrl.text == config.adminPassword) {
                Navigator.pop(ctx, true);
              } else {
                ScaffoldMessenger.of(ctx).showSnackBar(const SnackBar(content: Text('Incorrect password')));
                Navigator.pop(ctx, false);
              }
            },
            child: const Text('Enter'),
          ),
        ],
      ),
    );

    if (success == true && mounted) {
      Navigator.push(
        context,
        MaterialPageRoute(builder: (_) => AdminPanelScreen(currentConfig: config)),
      );
    }
  }

  Future<void> _logout(BuildContext context) async {
    final l10n = AppLocalizations.of(context)!;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(l10n.logout),
        content: const Text('Are you sure you want to logout?'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(l10n.cancel)),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(l10n.logout, style: const TextStyle(color: Colors.red)),
          ),
        ],
      ),
    );

    if (confirmed == true) {
      await GoogleSignIn().signOut();
      await FirebaseAuth.instance.signOut();
      if (context.mounted) Navigator.pop(context);
    }
  }

  Future<void> _deleteAccount(BuildContext context) async {
    final l10n = AppLocalizations.of(context)!;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(l10n.deleteAccount, style: const TextStyle(color: Colors.red)),
        content: Text(l10n.deleteAccountWarning),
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
      try {
        // 1. Delete Firestore data first
        await LedgerService().deleteAllUserData();

        // 2. Delete the Auth account
        await FirebaseAuth.instance.currentUser?.delete();

        if (context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text(l10n.accountDeleted)),
          );
          Navigator.pop(context); // Back to Auth screen (handled by StreamBuilder in main.dart)
        }
      } on FirebaseAuthException catch (e) {
        if (e.code == 'requires-recent-login') {
          if (context.mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(content: Text(l10n.recentLoginRequired)),
            );
          }
        } else {
          if (context.mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(content: Text('Error: ${e.message}')),
            );
          }
        }
      } catch (e) {
        if (context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Error: $e')),
          );
        }
      }
    }
  }

  void _showClearDataDialog(BuildContext context) {
    final confirmCtrl = TextEditingController();
    bool isDeleting = false;

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          title: const Row(
            children: [
              Icon(Icons.warning_amber_rounded, color: Colors.red, size: 28),
              SizedBox(width: 8),
              Text('Clear All Data?'),
            ],
          ),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: Colors.red.shade50,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: Colors.red.shade200),
                  ),
                  child: const Text(
                    '⚠️ THIS ACTION IS PERMANENT & CANNOT BE UNDONE!\n\nThis will erase all your:\n'
                    '• Ledger Contacts & Transactions\n'
                    '• Inventory Products & Stock Logs\n'
                    '• Bills & Purchase Checklists\n'
                    '• Bank FDs & Fixed Investments',
                    style: TextStyle(fontSize: 12, color: Colors.red, fontWeight: FontWeight.w600),
                  ),
                ),
                const SizedBox(height: 16),
                const Text(
                  'Type DELETE in capital letters below to confirm:',
                  style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: confirmCtrl,
                  autofocus: true,
                  decoration: const InputDecoration(
                    hintText: 'Type DELETE',
                    border: OutlineInputBorder(),
                    isDense: true,
                  ),
                  onChanged: (val) {
                    setDialogState(() {});
                  },
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Cancel'),
            ),
            FilledButton(
              style: FilledButton.styleFrom(backgroundColor: Colors.red),
              onPressed: confirmCtrl.text.trim() != 'DELETE' || isDeleting
                  ? null
                  : () async {
                      setDialogState(() => isDeleting = true);
                      try {
                        await LedgerService().deleteAllUserData();
                        if (ctx.mounted) Navigator.pop(ctx);
                        if (context.mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                              content: Text('All data has been cleared successfully.'),
                              backgroundColor: Colors.red,
                            ),
                          );
                        }
                      } catch (e) {
                        if (ctx.mounted) {
                          ScaffoldMessenger.of(ctx).showSnackBar(
                            SnackBar(content: Text('Failed to clear data: $e')),
                          );
                        }
                      } finally {
                        if (ctx.mounted) setDialogState(() => isDeleting = false);
                      }
                    },
              child: isDeleting
                  ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2))
                  : const Text('CLEAR ALL DATA'),
            ),
          ],
        ),
      ),
    );
  }

  void _showEditPhoneDialog(BuildContext context, String currentPhone) {
    final phoneCtrl = TextEditingController(text: currentPhone);

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Row(
          children: [
            Icon(Icons.phone_android, color: AppColors.primary),
            SizedBox(width: 8),
            Text('My Phone / Mobile No'),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Save your mobile number so other Money Manage users can automatically match and 2-way live sync ledgers with you!',
              style: TextStyle(fontSize: 12, color: Colors.black87),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: phoneCtrl,
              autofocus: true,
              keyboardType: TextInputType.phone,
              decoration: const InputDecoration(
                labelText: 'Mobile / Phone Number',
                hintText: 'e.g. 9876543210',
                border: OutlineInputBorder(),
                isDense: true,
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: AppColors.primary),
            onPressed: () async {
              final newPhone = phoneCtrl.text.trim();
              try {
                await LedgerService().updateUserProfilePhone(newPhone);
                if (ctx.mounted) Navigator.pop(ctx);
                if (context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('Mobile number saved to profile!')),
                  );
                }
              } catch (e) {
                if (ctx.mounted) {
                  ScaffoldMessenger.of(ctx).showSnackBar(
                    SnackBar(
                      content: Text(e.toString().replaceAll('Exception: ', '')),
                      backgroundColor: Colors.red,
                    ),
                  );
                }
              }
            },
            child: const Text('Save Number'),
          ),
        ],
      ),
    );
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

  void _showDisplaySettingsSheet(BuildContext context) {
    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (ctx) => Consumer<UserPrefsProvider>(
        builder: (ctx, prefs, _) {
          final scale = prefs.textScaleFactor;
          final mode = prefs.layoutMode;

          return StreamBuilder<AdminConfig>(
            stream: AdminService().watchConfig(),
            builder: (context, configSnap) {
              final customThemes = configSnap.data?.customThemes ?? [];

              return SafeArea(
                child: Padding(
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Center(
                        child: Container(width: 40, height: 4, decoration: BoxDecoration(color: Colors.grey.shade400, borderRadius: BorderRadius.circular(2))),
                      ),
                      const SizedBox(height: 16),
                      const Row(
                        children: [
                          Icon(Icons.palette_outlined, color: AppColors.primary),
                          SizedBox(width: 8),
                          Text('Display & Appearance Settings', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 17)),
                        ],
                      ),
                      const SizedBox(height: 20),

                      // App Theme Color Palette Section
                      const Text('App Color Theme Palette:', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
                      const SizedBox(height: 8),
                      SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        child: Row(
                          children: [
                            _buildColorThemeChip(prefs, 'Teal Emerald', 'teal', const Color(0xFF0F5257)),
                            _buildColorThemeChip(prefs, 'Ocean Blue', 'blue', const Color(0xFF1E3A8A)),
                            _buildColorThemeChip(prefs, 'Royal Purple', 'purple', const Color(0xFF5B21B6)),
                            _buildColorThemeChip(prefs, 'Dark Slate', 'dark_slate', const Color(0xFF1F2937)),
                            _buildColorThemeChip(prefs, 'Sunset Orange', 'orange', const Color(0xFFC2410C)),
                            _buildColorThemeChip(prefs, 'Forest Green', 'green', const Color(0xFF15803D)),
                            ...customThemes.map((ct) => _buildCustomAdminThemeChip(prefs, ct.name, 'custom_${ct.id}', ct.primaryColor, ct.primaryColorHex)),
                          ],
                        ),
                      ),
                      const Divider(height: 24),

                      // Text Scaling Section
                      const Text('Font Text Scaling Size:', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
                      const SizedBox(height: 8),
                      SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        child: Row(
                          children: [
                            _buildScaleChip(prefs, 'Small', 0.85, scale),
                            _buildScaleChip(prefs, 'Default (100%)', 1.0, scale),
                            _buildScaleChip(prefs, 'Large', 1.15, scale),
                            _buildScaleChip(prefs, 'Extra Large', 1.30, scale),
                          ],
                        ),
                      ),
                      const Divider(height: 28),

                      // Layout Mode Section
                      const Text('Layout & Device Mode:', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
                      const SizedBox(height: 8),
                      SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        child: Row(
                          children: [
                            _buildLayoutChip(prefs, '🔄 Auto Responsive', 'auto', mode),
                            _buildLayoutChip(prefs, '📱 Mobile Mode', 'mobile', mode),
                            _buildLayoutChip(prefs, '💻 Desktop Mode', 'desktop', mode),
                          ],
                        ),
                      ),
                      const SizedBox(height: 16),
                    ],
                  ),
                ),
              );
            },
          );
        },
      ),
    );
  }

  Widget _buildCustomAdminThemeChip(UserPrefsProvider prefs, String label, String themeKey, Color color, int colorHex) {
    final isSel = prefs.appTheme == themeKey;
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: ChoiceChip(
        avatar: CircleAvatar(backgroundColor: color, radius: 8),
        label: Text('⭐ $label'),
        selected: isSel,
        selectedColor: color.withValues(alpha: 0.25),
        labelStyle: TextStyle(color: isSel ? color : Colors.grey.shade800, fontWeight: isSel ? FontWeight.bold : FontWeight.normal),
        onSelected: (selected) {
          if (selected) prefs.setAppTheme(themeKey, customHex: colorHex);
        },
      ),
    );
  }

  Widget _buildColorThemeChip(UserPrefsProvider prefs, String label, String themeKey, Color color) {
    final isSel = prefs.appTheme == themeKey;
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: ChoiceChip(
        avatar: CircleAvatar(backgroundColor: color, radius: 8),
        label: Text(label),
        selected: isSel,
        selectedColor: color.withValues(alpha: 0.2),
        labelStyle: TextStyle(color: isSel ? color : Colors.grey.shade800, fontWeight: isSel ? FontWeight.bold : FontWeight.normal),
        onSelected: (selected) {
          if (selected) prefs.setAppTheme(themeKey);
        },
      ),
    );
  }

  Widget _buildScaleChip(UserPrefsProvider prefs, String label, double targetScale, double currentScale) {
    final isSel = (currentScale - targetScale).abs() < 0.01;
    return Padding(
      padding: const EdgeInsets.only(right: 6),
      child: ChoiceChip(
        label: Text(label),
        selected: isSel,
        selectedColor: AppColors.primary.withValues(alpha: 0.15),
        labelStyle: TextStyle(color: isSel ? AppColors.primary : Colors.grey.shade700, fontWeight: isSel ? FontWeight.bold : FontWeight.normal),
        onSelected: (selected) {
          if (selected) prefs.setTextScaleFactor(targetScale);
        },
      ),
    );
  }

  Widget _buildLayoutChip(UserPrefsProvider prefs, String label, String targetMode, String currentMode) {
    final isSel = currentMode == targetMode;
    return Padding(
      padding: const EdgeInsets.only(right: 6),
      child: ChoiceChip(
        label: Text(label),
        selected: isSel,
        selectedColor: AppColors.primary.withValues(alpha: 0.15),
        labelStyle: TextStyle(color: isSel ? AppColors.primary : Colors.grey.shade700, fontWeight: isSel ? FontWeight.bold : FontWeight.normal),
        onSelected: (selected) {
          if (selected) prefs.setLayoutMode(targetMode);
        },
      ),
    );
  }

  void _showLanguagePicker(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final localeProvider = Provider.of<LocaleProvider>(context, listen: false);

    showModalBottomSheet(
      context: context,
      builder: (context) {
        return SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Padding(
                padding: const EdgeInsets.all(16.0),
                child: Text(l10n.selectLanguage, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
              ),
              ListTile(
                title: const Text('English'),
                trailing: localeProvider.locale.languageCode == 'en' ? const Icon(Icons.check, color: AppColors.primary) : null,
                onTap: () {
                  localeProvider.setLocale(const Locale('en'));
                  Navigator.pop(context);
                },
              ),
              ListTile(
                title: const Text('हिन्दी (Hindi)'),
                trailing: localeProvider.locale.languageCode == 'hi' ? const Icon(Icons.check, color: AppColors.primary) : null,
                onTap: () {
                  localeProvider.setLocale(const Locale('hi'));
                  Navigator.pop(context);
                },
              ),
              ListTile(
                title: const Text('मराठी (Marathi)'),
                trailing: localeProvider.locale.languageCode == 'mr' ? const Icon(Icons.check, color: AppColors.primary) : null,
                onTap: () {
                  localeProvider.setLocale(const Locale('mr'));
                  Navigator.pop(context);
                },
              ),
            ],
          ),
        );
      },
    );
  }

  void _showTimezonePicker(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final prefs = Provider.of<UserPrefsProvider>(context, listen: false);

    final zones = [
      {'label': 'India (IST)', 'value': 'Asia/Kolkata'},
      {'label': 'Universal (UTC)', 'value': 'UTC'},
      {'label': 'Dubai (GST)', 'value': 'Asia/Dubai'},
      {'label': 'USA (Eastern)', 'value': 'America/New_York'},
      {'label': 'USA (Pacific)', 'value': 'America/Los_Angeles'},
    ];

    showModalBottomSheet(
      context: context,
      builder: (context) {
        return SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Padding(
                padding: const EdgeInsets.all(16.0),
                child: Text(l10n.selectTimezone, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
              ),
              ...zones.map((z) => ListTile(
                title: Text(z['label']!),
                subtitle: Text(z['value']!),
                trailing: prefs.timezone == z['value'] ? const Icon(Icons.check, color: AppColors.primary) : null,
                onTap: () {
                  prefs.setTimezone(z['value']!);
                  Navigator.pop(context);
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('Timezone updated. Restart app for full effect.')),
                  );
                },
              )),
            ],
          ),
        );
      },
    );
  }

  void _showGeminiApiKeyDialog(BuildContext context) {
    final prefs = Provider.of<UserPrefsProvider>(context, listen: false);
    final keyCtrl = TextEditingController(text: prefs.geminiApiKey);

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Row(
          children: [
            Icon(Icons.auto_awesome, color: AppColors.primary),
            SizedBox(width: 8),
            Text('Gemini AI API Key'),
          ],
        ),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Enter your Gemini API key to enable AI bill & invoice line extraction (gemini-2.5-flash):',
                style: TextStyle(fontSize: 13),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: keyCtrl,
                decoration: const InputDecoration(
                  labelText: 'Gemini API Key',
                  hintText: 'AIzaSy...',
                  border: OutlineInputBorder(),
                  prefixIcon: Icon(Icons.key),
                ),
              ),
              const SizedBox(height: 16),
              const Text('How to get a FREE Gemini API Key:', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: AppColors.primary)),
              const SizedBox(height: 6),
              const Text(
                '1. Go to Google AI Studio website (aistudio.google.com)\n'
                '2. Sign in with any Google account\n'
                '3. Click "Create API Key"\n'
                '4. Copy and paste the key here!',
                style: TextStyle(fontSize: 12, color: Colors.black87, height: 1.4),
              ),
              const SizedBox(height: 12),
              OutlinedButton.icon(
                style: OutlinedButton.styleFrom(
                  foregroundColor: AppColors.primary,
                  side: const BorderSide(color: AppColors.primary),
                ),
                icon: const Icon(Icons.open_in_new, size: 16),
                label: const Text('Open Google AI Studio (Get Key)'),
                onPressed: () async {
                  final uri = Uri.parse('https://aistudio.google.com/app/apikey');
                  if (await canLaunchUrl(uri)) {
                    await launchUrl(uri, mode: LaunchMode.externalApplication);
                  }
                },
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: AppColors.primary),
            onPressed: () async {
              await prefs.setGeminiApiKey(keyCtrl.text.trim());
              if (context.mounted) {
                Navigator.pop(ctx);
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Gemini API Key saved successfully!')),
                );
              }
            },
            child: const Text('Save Key'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final user = FirebaseAuth.instance.currentUser;
    final l10n = AppLocalizations.of(context)!;

    return Scaffold(
      appBar: AppBar(title: Text(l10n.settings)),
      body: ListView(
        children: [
          if (user != null)
            UserAccountsDrawerHeader(
              margin: EdgeInsets.zero,
              accountName: Text(user.displayName ?? 'User'),
              accountEmail: Text(user.email ?? ''),
              currentAccountPicture: CircleAvatar(
                backgroundImage: user.photoURL != null ? NetworkImage(user.photoURL!) : null,
                child: user.photoURL == null ? const Icon(Icons.person, size: 40) : null,
              ),
              decoration: const BoxDecoration(color: AppColors.primary),
            ),

          StreamBuilder<UserProfile?>(
            stream: LedgerService().watchCurrentUserProfile(),
            builder: (context, snapshot) {
              final profile = snapshot.data;
              final isPremium = profile?.isPremiumActive == true;
              final userPhone = profile?.phone ?? '';

              return Column(
                children: [
                  ListTile(
                    leading: const Icon(Icons.phone_android, color: AppColors.primary),
                    title: const Text('My Phone / Mobile Number'),
                    subtitle: Text(
                      userPhone.isNotEmpty
                          ? userPhone
                          : 'Tap to add mobile number (Required for 2-Way Live Sync)',
                      style: TextStyle(
                        fontSize: 12,
                        color: userPhone.isNotEmpty ? null : Colors.deepOrange,
                        fontWeight: userPhone.isNotEmpty ? FontWeight.bold : FontWeight.normal,
                      ),
                    ),
                    trailing: const Icon(Icons.edit, size: 18),
                    onTap: () => _showEditPhoneDialog(context, userPhone),
                  ),
                  ListTile(
                    leading: Icon(
                      isPremium ? Icons.workspace_premium : Icons.stars,
                      color: isPremium ? Colors.amber : Colors.grey,
                      size: 32,
                    ),
                    title: Text(
                      isPremium ? 'Premium Active' : 'Upgrade to Premium',
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        color: isPremium ? Colors.amber.shade700 : null,
                      ),
                    ),
                    subtitle: Text(
                      isPremium ? 'Thank you for supporting Money Manage!' : 'Unlock all features and support development.',
                      style: const TextStyle(fontSize: 12),
                    ),
                    onTap: () => SubscriptionScreen.show(context),
                  ),

                  const _SectionHeader(title: 'App Preferences'),
                  ListTile(
                    leading: const Icon(Icons.trending_up, color: AppColors.primary),
                    title: const Text('Business Health & Daybook'),
                    subtitle: const Text('Track growth rate, cash vs online flow & daily drawer settle'),
                    onTap: () {
                      if (SubscriptionGate.check(context, profile)) {
                        Navigator.push(
                          context,
                          MaterialPageRoute(builder: (_) => const BusinessAnalyticsScreen()),
                        );
                      }
                    },
                  ),
                  ListTile(
                    leading: const Icon(Icons.account_balance_outlined),
                    title: Text(l10n.bankFdsAndInterest),
                    subtitle: const Text('Track fixed deposits, maturity values & interest accumulation'),
                    onTap: () {
                      if (SubscriptionGate.check(context, profile)) {
                        Navigator.push(
                          context,
                          MaterialPageRoute(builder: (_) => const FixedDepositScreen()),
                        );
                      }
                    },
                  ),
                  ListTile(
                    leading: const Icon(Icons.checklist_outlined),
                    title: Text(l10n.billsAndPurchaseLists),
                    subtitle: const Text('Manage home, shop restock & utility bill checklists'),
                    onTap: () {
                      if (SubscriptionGate.check(context, profile)) {
                        Navigator.push(
                          context,
                          MaterialPageRoute(builder: (_) => const PurchaseListsScreen()),
                        );
                      }
                    },
                  ),
                  ListTile(
                    leading: const Icon(Icons.inventory_2_outlined),
                    title: Text(l10n.inventoryAndStock),
                    subtitle: const Text('Track products, stock in/out & low stock alerts'),
                    onTap: () {
                      if (SubscriptionGate.check(context, profile)) {
                        Navigator.push(
                          context,
                          MaterialPageRoute(builder: (_) => const InventoryScreen()),
                        );
                      }
                    },
                  ),
                  ListTile(
                    leading: const Icon(Icons.calculate_outlined),
                    title: Text(l10n.smartCalculator),
                    subtitle: const Text('Quick math calculations for expenses'),
                    onTap: () {
                      if (SubscriptionGate.check(context, profile)) {
                        CalculatorSheet.show(context);
                      }
                    },
                  ),
                ],
              );
            },
          ),
          ListTile(
            leading: const Icon(Icons.auto_awesome, color: AppColors.primary),
            title: const Text('Gemini AI API Key'),
            subtitle: Text(
              Provider.of<UserPrefsProvider>(context).geminiApiKey.isNotEmpty
                  ? 'Key Configured (Ready for AI Bill Parsing)'
                  : 'Tap to configure key & guide',
            ),
            onTap: () => _showGeminiApiKeyDialog(context),
          ),
          ListTile(
            leading: const Icon(Icons.language),
            title: Text(l10n.language),
            subtitle: Text(
              Provider.of<LocaleProvider>(context).locale.languageCode == 'hi' ? 'हिन्दी' : 
              Provider.of<LocaleProvider>(context).locale.languageCode == 'mr' ? 'मराठी' : 'English'
            ),
            onTap: () => _showLanguagePicker(context),
          ),
          Consumer<UserPrefsProvider>(
            builder: (context, userPrefs, _) {
              final scaleText = (userPrefs.textScaleFactor - 0.85).abs() < 0.01
                  ? 'Small'
                  : ((userPrefs.textScaleFactor - 1.15).abs() < 0.01
                      ? 'Large'
                      : ((userPrefs.textScaleFactor - 1.30).abs() < 0.01 ? 'Extra Large' : '100%'));

              final modeText = userPrefs.layoutMode == 'mobile'
                  ? 'Mobile'
                  : (userPrefs.layoutMode == 'desktop' ? 'Desktop' : 'Auto');

              final themeText = userPrefs.appTheme == 'blue'
                  ? 'Ocean Blue'
                  : (userPrefs.appTheme == 'purple'
                      ? 'Royal Purple'
                      : (userPrefs.appTheme == 'dark_slate'
                          ? 'Dark Slate'
                          : (userPrefs.appTheme == 'orange'
                              ? 'Sunset Orange'
                              : (userPrefs.appTheme == 'green' ? 'Forest Green' : 'Teal Emerald'))));

              return ListTile(
                leading: Icon(Icons.palette_outlined, color: userPrefs.primaryColor),
                title: const Text('Display & Appearance'),
                subtitle: Text('Theme: $themeText • Font: $scaleText • Mode: $modeText'),
                onTap: () => _showDisplaySettingsSheet(context),
              );
            },
          ),
          ListTile(
            leading: const Icon(Icons.schedule),
            title: Text(l10n.timezone),
            subtitle: Text(Provider.of<UserPrefsProvider>(context).timezone),
            onTap: () => _showTimezonePicker(context),
          ),

          const _SectionHeader(title: 'Account & Security'),
          ListTile(
            leading: const Icon(Icons.delete_forever_outlined, color: Colors.orange),
            title: Text(l10n.clearAllData, style: const TextStyle(color: Colors.orange, fontWeight: FontWeight.bold)),
            subtitle: Text(l10n.clearDataSubtitle, style: const TextStyle(fontSize: 12)),
            onTap: () => _showClearDataDialog(context),
          ),
          ListTile(
            leading: const Icon(Icons.lock_outline),
            title: const Text('Set App PIN'),
            subtitle: const Text('Protect your data with a 4-digit code'),
            onTap: () => Navigator.push(
              context,
              MaterialPageRoute(
                builder: (_) => PinLockScreen(
                  setupMode: true,
                  onUnlocked: () => Navigator.pop(context),
                ),
              ),
            ),
          ),
          ListTile(
            leading: const Icon(Icons.lock_open_outlined),
            title: const Text('Clear App PIN'),
            onTap: () async {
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
                    const SnackBar(content: Text('App PIN cleared')),
                  );
                }
              }
            },
          ),
          ListTile(
            leading: const Icon(Icons.logout, color: Colors.red),
            title: const Text('Logout', style: TextStyle(color: Colors.red)),
            onTap: () => _logout(context),
          ),
          ListTile(
            leading: const Icon(Icons.no_accounts_outlined, color: Colors.red),
            title: Text(l10n.deleteAccount, style: const TextStyle(color: Colors.red)),
            subtitle: const Text('Permanently remove all your data', style: TextStyle(fontSize: 12)),
            onTap: () => _deleteAccount(context),
          ),

          const _SectionHeader(title: 'Support & Feedback'),
          ListTile(
            leading: const Icon(Icons.share_outlined),
            title: const Text('Invite Friends'),
            subtitle: const Text('Share Money Manage with others'),
            onTap: () {
              Share.share('Check out Money Manage App to track your daily transactions easily! Download now.');
            },
          ),
          ListTile(
            leading: const Icon(Icons.star_outline),
            title: const Text('Rate the App'),
            onTap: () {
              // Replace with your Play Store link when ready
              // launchUrl(Uri.parse('https://play.google.com/store/apps/details?id=com.MKDevOps.moneyManage'));
            },
          ),
          ListTile(
            leading: const Icon(Icons.mail_outline),
            title: const Text('Contact Support'),
            onTap: () async {
              final Uri emailLaunchUri = Uri(
                scheme: 'mailto',
                path: 'bg00998835@gmail.com',
                query: 'subject=Money Manage App Support',
              );
              if (await canLaunchUrl(emailLaunchUri)) {
                await launchUrl(emailLaunchUri, mode: LaunchMode.externalApplication);
              } else {
                if (context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('Could not find an email app')),
                  );
                }
              }
            },
          ),

          const _SectionHeader(title: 'Legal'),
          ListTile(
            leading: const Icon(Icons.privacy_tip_outlined),
            title: const Text('Privacy Policy'),
            onTap: () => Navigator.push(
              context,
              MaterialPageRoute(
                builder: (_) => const LegalScreen(
                  title: 'Privacy Policy',
                  content: LegalTexts.privacyPolicy,
                ),
              ),
            ),
          ),
          ListTile(
            leading: const Icon(Icons.description_outlined),
            title: const Text('Terms and Conditions'),
            onTap: () => Navigator.push(
              context,
              MaterialPageRoute(
                builder: (_) => const LegalScreen(
                  title: 'Terms and Conditions',
                  content: LegalTexts.termsAndConditions,
                ),
              ),
            ),
          ),

          const _SectionHeader(title: 'About & App Version'),
          StreamBuilder<AdminConfig>(
            stream: AdminService().watchConfig(),
            builder: (context, configSnap) {
              final config = configSnap.data;
              final targetVersion = config?.targetVersion ?? '1.0.0';

              return FutureBuilder<PackageInfo>(
                future: PackageInfo.fromPlatform(),
                builder: (context, pkgSnap) {
                  final version = pkgSnap.data?.version ?? '1.0.0';
                  final build = pkgSnap.data?.buildNumber ?? '1';
                  final isUpToDate = _isVersionUpToDate(version, targetVersion);

                  return Column(
                    children: [
                      ListTile(
                        leading: const Icon(Icons.info_outline, color: AppColors.primary),
                        title: const Text('Installed App Version', style: TextStyle(fontWeight: FontWeight.bold)),
                        subtitle: Text('Version $version (Build $build)'),
                        trailing: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                          decoration: BoxDecoration(
                            color: isUpToDate ? Colors.green.shade50 : Colors.amber.shade50,
                            borderRadius: BorderRadius.circular(6),
                            border: Border.all(color: isUpToDate ? Colors.green : Colors.amber),
                          ),
                          child: Text(
                            isUpToDate ? '🟢 Up to Date' : '🟠 Update v$targetVersion',
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.bold,
                              color: isUpToDate ? Colors.green.shade900 : Colors.amber.shade900,
                            ),
                          ),
                        ),
                        onTap: () {
                          if (config != null && config.updateUrl.isNotEmpty) {
                            launchUrl(Uri.parse(config.updateUrl), mode: LaunchMode.externalApplication);
                          }
                        },
                      ),
                      if (config != null && config.isForceUpdateEnabled && !isUpToDate)
                        ListTile(
                          leading: const Icon(Icons.system_update, color: Colors.amber),
                          title: const Text('Download Latest Update', style: TextStyle(fontWeight: FontWeight.bold, color: AppColors.primary)),
                          subtitle: Text(config.updateMessage, style: const TextStyle(fontSize: 12)),
                          onTap: () => launchUrl(
                            Uri.parse(config.updateUrl),
                            mode: LaunchMode.externalApplication,
                          ),
                        ),
                    ],
                  );
                },
              );
            },
          ),
          ListTile(
            leading: const Icon(Icons.developer_mode),
            title: const Text('Developer'),
            subtitle: const Text('MKDevOps'),
            onTap: _handleDevTap,
          ),
          const SizedBox(height: 24),
          FutureBuilder<PackageInfo>(
            future: PackageInfo.fromPlatform(),
            builder: (context, snapshot) {
              final version = snapshot.data?.version ?? '1.0.0';
              return Center(
                child: Padding(
                  padding: const EdgeInsets.only(bottom: 24),
                  child: Text(
                    'Money Manage v$version\nMade with ❤️ by MKDevOps',
                    textAlign: TextAlign.center,
                    style: const TextStyle(fontSize: 11, color: Colors.grey),
                  ),
                ),
              );
            },
          ),
        ],
      ),
    );
  }
}

class _SectionHeader extends StatelessWidget {
  final String title;
  const _SectionHeader({required this.title});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 24, 16, 8),
      child: Text(
        title.toUpperCase(),
        style: const TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.bold,
          color: Colors.grey,
          letterSpacing: 1.2,
        ),
      ),
    );
  }
}
