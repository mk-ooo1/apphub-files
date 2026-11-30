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

import 'package:qr_flutter/qr_flutter.dart';
import '../models/user_profile.dart';
import '../models/subscription_plan.dart';
import '../widgets/calculator_sheet.dart';
import 'inventory_screen.dart';
import 'purchase_lists_screen.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  int _devTapCount = 0;

  void _showPaymentDialog(BuildContext context, AdminConfig config, SubscriptionPlan plan, User user) {
    final upiUri = Uri(
      scheme: 'upi',
      host: 'pay',
      queryParameters: {
        'pa': config.upiId,
        'pn': 'Money Manage App',
        'am': plan.price.toString(),
        'cu': 'INR',
        'tn': 'Premium ${plan.days} Days',
      },
    );

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Upgrade to ${plan.name}'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Text('Pay ₹${plan.price} for ${plan.days} days of Premium.'),
              const SizedBox(height: 16),
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(12)),
                child: QrImageView(
                  data: upiUri.toString(),
                  version: QrVersions.auto,
                  size: 200.0,
                ),
              ),
              const SizedBox(height: 8),
              const Text('Scan with any UPI app', style: TextStyle(color: Colors.grey, fontSize: 12)),
              const SizedBox(height: 16),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton.icon(
                  icon: const Icon(Icons.payment),
                  label: const Text('Pay with UPI App on this phone'),
                  onPressed: () async {
                    if (await canLaunchUrl(upiUri)) {
                      await launchUrl(upiUri, mode: LaunchMode.externalApplication);
                    } else {
                      if (context.mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('No UPI app found.')));
                      }
                    }
                  },
                ),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          TextButton(
            onPressed: () async {
              // 1. Mark request in Firestore
              try {
                await LedgerService().requestActivation(plan.name);
              } catch (e) {
                debugPrint('Failed to log request: $e');
              }

              // 2. Open WhatsApp
              final waUri = Uri.parse('https://wa.me/${config.adminWhatsApp}?text=Hello Admin, I have paid ₹${plan.price} for the ${plan.name} plan. My email is ${user.email}. Please activate my premium account.');
              if (await canLaunchUrl(waUri)) {
                await launchUrl(waUri, mode: LaunchMode.externalApplication);
              }
              if (context.mounted) Navigator.pop(ctx);
            },
            child: const Text('I Have Paid (Send to Admin)'),
          ),
        ],
      ),
    );
  }

  void _handleDevTap() async {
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

    // Reach 7 taps
    _devTapCount = 0; // Reset
    ScaffoldMessenger.of(context).clearSnackBars();
    
    // Fetch the actual admin config
    final config = await AdminService().getConfig();

    if (!mounted) return;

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
                trailing: localeProvider.locale?.languageCode == 'en' ? const Icon(Icons.check, color: AppColors.primary) : null,
                onTap: () {
                  localeProvider.setLocale(const Locale('en'));
                  Navigator.pop(context);
                },
              ),
              ListTile(
                title: const Text('हिन्दी (Hindi)'),
                trailing: localeProvider.locale?.languageCode == 'hi' ? const Icon(Icons.check, color: AppColors.primary) : null,
                onTap: () {
                  localeProvider.setLocale(const Locale('hi'));
                  Navigator.pop(context);
                },
              ),
              ListTile(
                title: const Text('मराठी (Marathi)'),
                trailing: localeProvider.locale?.languageCode == 'mr' ? const Icon(Icons.check, color: AppColors.primary) : null,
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
              final isPremium = snapshot.data?.isPremiumActive == true;

              return ListTile(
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
                onTap: isPremium ? null : () async {
                  final config = await AdminService().getConfig();
                  if (context.mounted) {
                    showModalBottomSheet(
                      context: context,
                      builder: (ctx) => SafeArea(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Padding(
                              padding: EdgeInsets.all(16.0),
                              child: Text('Select a Premium Plan', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                            ),
                            if (config.plans.isEmpty) const Text('No plans currently available.'),
                            ...config.plans.map((p) => ListTile(
                              leading: const Icon(Icons.star, color: Colors.amber),
                              title: Text(p.name),
                              subtitle: Text('${p.days} Days'),
                              trailing: Text('₹${p.price}', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16, color: AppColors.primary)),
                              onTap: () {
                                Navigator.pop(ctx);
                                if (user != null) {
                                  _showPaymentDialog(context, config, p, user);
                                }
                              },
                            )),
                          ],
                        ),
                      ),
                    );
                  }
                },
              );
            },
          ),
          
          const _SectionHeader(title: 'App Preferences'),
          ListTile(
            leading: const Icon(Icons.checklist_outlined),
            title: const Text('Bills & Purchase Lists'),
            subtitle: const Text('Manage home, shop restock & utility bill checklists'),
            onTap: () => Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const PurchaseListsScreen()),
            ),
          ),
          ListTile(
            leading: const Icon(Icons.inventory_2_outlined),
            title: const Text('Inventory & Stock Management'),
            subtitle: const Text('Track products, stock in/out & low stock alerts'),
            onTap: () => Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const InventoryScreen()),
            ),
          ),
          ListTile(
            leading: const Icon(Icons.calculate_outlined),
            title: const Text('Smart Calculator'),
            subtitle: const Text('Quick math calculations for expenses'),
            onTap: () => CalculatorSheet.show(context),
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
              Provider.of<LocaleProvider>(context).locale?.languageCode == 'hi' ? 'हिन्दी' : 
              Provider.of<LocaleProvider>(context).locale?.languageCode == 'mr' ? 'मराठी' : 'English'
            ),
            onTap: () => _showLanguagePicker(context),
          ),
          ListTile(
            leading: const Icon(Icons.schedule),
            title: Text(l10n.timezone),
            subtitle: Text(Provider.of<UserPrefsProvider>(context).timezone),
            onTap: () => _showTimezonePicker(context),
          ),

          const _SectionHeader(title: 'Account & Security'),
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

          const _SectionHeader(title: 'About'),
          StreamBuilder<AdminConfig>(
            stream: AdminService().watchConfig(),
            builder: (context, snapshot) {
              if (!snapshot.hasData) return const SizedBox.shrink();
              final config = snapshot.data!;
              return ListTile(
                leading: const Icon(Icons.system_update, color: AppColors.primary),
                title: const Text('Update App', style: TextStyle(fontWeight: FontWeight.bold, color: AppColors.primary)),
                subtitle: Text(config.updateMessage, style: const TextStyle(fontSize: 12)),
                onTap: () => launchUrl(
                  Uri.parse(config.updateUrl),
                  mode: LaunchMode.externalApplication,
                ),
              );
            },
          ),
          FutureBuilder<PackageInfo>(
            future: PackageInfo.fromPlatform(),
            builder: (context, snapshot) {
              final version = snapshot.data?.version ?? '1.0.0';
              final build = snapshot.data?.buildNumber ?? '1';
              return ListTile(
                leading: const Icon(Icons.info_outline),
                title: const Text('App Version'),
                subtitle: Text('v$version (Build $build)'),
              );
            },
          ),
          ListTile(
            leading: const Icon(Icons.developer_mode),
            title: const Text('Developer'),
            subtitle: const Text('MKDevOps'),
            onTap: _handleDevTap,
          ),
          const SizedBox(height: 40),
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
