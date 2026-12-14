import 'dart:io' show Platform;
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:url_launcher/url_launcher.dart';
import '../models/subscription_plan.dart';
import '../models/user_profile.dart';
import '../services/admin_service.dart';
import '../services/ledger_service.dart';
import '../services/user_prefs_provider.dart';
import '../utils/theme.dart';

class SubscriptionScreen extends StatefulWidget {
  const SubscriptionScreen({super.key});

  static Future<void> show(BuildContext context) {
    return Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const SubscriptionScreen()),
    );
  }

  @override
  State<SubscriptionScreen> createState() => _SubscriptionScreenState();
}

class _SubscriptionScreenState extends State<SubscriptionScreen> {
  SubscriptionPlan? _selectedPlan;

  void _showUpiPaymentDialog(BuildContext context, AdminConfig config, SubscriptionPlan plan, User user) {
    final bool isDesktop = !kIsWeb && Platform.isWindows;
    final upiUri = Uri.parse(
      'upi://pay?pa=${config.upiId}&pn=MoneyManage&am=${plan.price}&cu=INR&tn=MoneyManage_Premium_${plan.name}',
    );

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Pay for ${plan.name} Plan (₹${plan.price})'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Text(
                isDesktop
                    ? 'Scan QR Code using GPay / PhonePe / Paytm / BHIM on your phone:'
                    : 'Scan QR Code or pay with any UPI app:',
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 13),
              ),
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: Colors.grey.shade300),
                ),
                child: SizedBox(
                  width: 200,
                  height: 200,
                  child: QrImageView(
                    data: upiUri.toString(),
                    version: QrVersions.auto,
                    size: 200.0,
                  ),
                ),
              ),
              const SizedBox(height: 10),

              // UPI ID Copy Row (PC & Mobile Friendly)
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                decoration: BoxDecoration(
                  color: Colors.grey.shade100,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: Colors.grey.shade300),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text('UPI ID:', style: TextStyle(fontSize: 10, color: Colors.grey)),
                        Text(config.upiId, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                      ],
                    ),
                    IconButton(
                      icon: const Icon(Icons.copy, size: 18, color: AppColors.primary),
                      tooltip: 'Copy UPI ID',
                      onPressed: () {
                        Clipboard.setData(ClipboardData(text: config.upiId));
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(content: Text('Copied UPI ID "${config.upiId}" to clipboard')),
                        );
                      },
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),

              if (!isDesktop)
                SizedBox(
                  width: double.infinity,
                  child: FilledButton.icon(
                    style: FilledButton.styleFrom(backgroundColor: AppColors.primary),
                    icon: const Icon(Icons.payment),
                    label: const Text('Open UPI App on Phone'),
                    onPressed: () async {
                      if (await canLaunchUrl(upiUri)) {
                        await launchUrl(upiUri, mode: LaunchMode.externalApplication);
                      } else {
                        if (context.mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(content: Text('No UPI app found on this device.')),
                          );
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
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: Colors.green.shade800),
            onPressed: () async {
              try {
                await LedgerService().requestActivation(plan.name);
              } catch (e) {
                debugPrint('Failed to log activation request: $e');
              }

              final waUri = Uri.parse(
                'https://wa.me/${config.adminWhatsApp}?text=Hello Admin, I have paid ₹${plan.price} for the ${plan.name} Premium plan. My email is ${user.email}. Please activate my account.',
              );
              if (await canLaunchUrl(waUri)) {
                await launchUrl(waUri, mode: LaunchMode.externalApplication);
              }

              if (context.mounted) {
                Navigator.pop(ctx);
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Text('Activation request sent to Admin. Your account will be upgraded shortly!'),
                    backgroundColor: Colors.green,
                  ),
                );
              }
            },
            child: const Text('I Have Paid (Send to Admin)'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final user = FirebaseAuth.instance.currentUser;
    final dateFmt = DateFormat('dd MMM yyyy, hh:mm a');

    return Scaffold(
      appBar: AppBar(
        title: const Text('Unlock Premium Access'),
        backgroundColor: AppColors.primary,
      ),
      body: StreamBuilder<UserProfile?>(
        stream: LedgerService().watchCurrentUserProfile(),
        builder: (context, profileSnap) {
          final profile = profileSnap.data;
          final isPremium = profile?.isPremiumActive == true;

          return StreamBuilder<AdminConfig>(
            stream: AdminService().watchConfig(),
            builder: (context, configSnap) {
              final config = configSnap.data;
              final plans = config?.plans ?? [];

              if (_selectedPlan == null && plans.isNotEmpty) {
                _selectedPlan = plans.first;
              }

              return Center(
                child: Container(
                  constraints: const BoxConstraints(maxWidth: 620),
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.all(20),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        // Premium Banner Header
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.all(20),
                          decoration: BoxDecoration(
                            gradient: const LinearGradient(
                              colors: [Color(0xFF0F5257), AppColors.primary, Color(0xFF0B3C40)],
                              begin: Alignment.topLeft,
                              end: Alignment.bottomRight,
                            ),
                            borderRadius: BorderRadius.circular(20),
                            boxShadow: [
                              BoxShadow(
                                color: AppColors.primary.withValues(alpha: 0.3),
                                blurRadius: 10,
                                spreadRadius: 2,
                              ),
                            ],
                          ),
                          child: Column(
                            children: [
                              const Icon(Icons.stars, color: Colors.amber, size: 54),
                              const SizedBox(height: 10),
                              const Text(
                                'Upgrade to Money Manage Premium',
                                style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 18),
                                textAlign: TextAlign.center,
                              ),
                              const SizedBox(height: 6),
                              Text(
                                isPremium
                                    ? 'Your Premium Plan is currently Active!'
                                    : 'Subscribe now to unlock all advanced business & accounting features!',
                                style: const TextStyle(color: Colors.white70, fontSize: 12),
                                textAlign: TextAlign.center,
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 24),

                        // Active Premium License Details Card (If Premium is Active)
                        if (profile != null && profile.isPremiumActive) ...[
                          Container(
                            padding: const EdgeInsets.all(16),
                            decoration: BoxDecoration(
                              color: Colors.amber.shade50,
                              borderRadius: BorderRadius.circular(16),
                              border: Border.all(color: Colors.amber.shade400, width: 1.5),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    const Icon(Icons.workspace_premium, color: Colors.amber, size: 28),
                                    const SizedBox(width: 10),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            profile.isLifetimePremium ? 'Lifetime Premium License' : 'Active Premium Subscription',
                                            style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16, color: Colors.amber.shade900),
                                          ),
                                          Text(
                                            profile.isLifetimePremium
                                                ? 'Permanent License (No Expiry)'
                                                : '${profile.remainingDays} Days Remaining',
                                            style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Colors.amber.shade900),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                                const Divider(height: 20),
                                Row(
                                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                  children: [
                                    Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        const Text('Status', style: TextStyle(fontSize: 11, color: Colors.grey)),
                                        Text(profile.premiumStatusText, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                                      ],
                                    ),
                                    Column(
                                      crossAxisAlignment: CrossAxisAlignment.end,
                                      children: [
                                        const Text('Expiration Date', style: TextStyle(fontSize: 11, color: Colors.grey)),
                                        Text(
                                          profile.isLifetimePremium
                                              ? 'Never (Lifetime)'
                                              : (profile.premiumUntil != null ? dateFmt.format(profile.premiumUntil!) : 'N/A'),
                                          style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                                        ),
                                      ],
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 24),
                        ],

                        // Included Premium Features Checklist
                        const Text('What\'s Included in Premium:', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                        const SizedBox(height: 12),
                        _buildFeatureItem('👥 Unlimited Customer & Bank Ledgers'),
                        _buildFeatureItem('📦 Inventory Management with Traffic Light Cards'),
                        _buildFeatureItem('📥 3-Level Bulk Import (CSV, Gemini AI Bill Snap, Grid)'),
                        _buildFeatureItem('🛒 Bills & Purchase Checklists'),
                        _buildFeatureItem('🏦 Bank FDs & Live Interest Accumulation Tracker'),
                        _buildFeatureItem('🧮 Smart Calculator with GST & 10-Item History'),
                        _buildFeatureItem('📄 Advance PDF Export & Custom Invoice Statements'),
                        _buildFeatureItem('☁️ Multi-Device Cross-Platform Sync'),
                        const SizedBox(height: 24),

                        // Subscription Plans Selector
                        if (plans.isNotEmpty) ...[
                          Text(
                            isPremium ? 'Extend Subscription / Renew Plan:' : 'Choose Your Subscription Plan:',
                            style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                          ),
                          const SizedBox(height: 12),
                          Column(
                            children: plans.map((p) {
                              final isSel = _selectedPlan == p;
                              return Padding(
                                padding: const EdgeInsets.only(bottom: 10),
                                child: InkWell(
                                  onTap: () => setState(() => _selectedPlan = p),
                                  borderRadius: BorderRadius.circular(16),
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                                    decoration: BoxDecoration(
                                      color: isSel ? AppColors.primary.withValues(alpha: 0.1) : Colors.grey.shade100,
                                      borderRadius: BorderRadius.circular(16),
                                      border: Border.all(
                                        color: isSel ? AppColors.primary : Colors.grey.shade300,
                                        width: isSel ? 2 : 1,
                                      ),
                                    ),
                                    child: Row(
                                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                      children: [
                                        Row(
                                          children: [
                                            Radio<SubscriptionPlan>(
                                              value: p,
                                              groupValue: _selectedPlan,
                                              activeColor: AppColors.primary,
                                              onChanged: (val) {
                                                if (val != null) setState(() => _selectedPlan = val);
                                              },
                                            ),
                                            Column(
                                              crossAxisAlignment: CrossAxisAlignment.start,
                                              children: [
                                                Text(p.name, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15)),
                                                Text('${p.days} Days Access', style: const TextStyle(fontSize: 12, color: Colors.grey)),
                                              ],
                                            ),
                                          ],
                                        ),
                                        Text('₹${p.price}', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 18, color: AppColors.primary)),
                                      ],
                                    ),
                                  ),
                                ),
                              );
                            }).toList(),
                          ),
                          const SizedBox(height: 20),
                        ],

                        // Pay & Upgrade Button
                        if (config != null && user != null && _selectedPlan != null)
                          SizedBox(
                            width: double.infinity,
                            height: 52,
                            child: FilledButton.icon(
                              style: FilledButton.styleFrom(
                                backgroundColor: AppColors.primary,
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                              ),
                              icon: const Icon(Icons.rocket_launch),
                              label: Text(
                                isPremium
                                    ? 'Extend Plan (₹${_selectedPlan!.price})'
                                    : 'Pay ₹${_selectedPlan!.price} & Unlock Premium',
                                style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                              ),
                              onPressed: () => _showUpiPaymentDialog(context, config, _selectedPlan!, user),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
              );
            },
          );
        },
      ),
    );
  }

  Widget _buildFeatureItem(String text) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        children: [
          const Icon(Icons.check_circle, color: Colors.green, size: 18),
          const SizedBox(width: 10),
          Expanded(child: Text(text, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w500))),
        ],
      ),
    );
  }
}

class SubscriptionGate {
  static bool check(BuildContext context, UserProfile? profile) {
    if (profile != null && profile.isPremiumActive) {
      return true;
    }
    final userPrefs = Provider.of<UserPrefsProvider>(context, listen: false);
    if (userPrefs.cachedIsPremium) {
      return true;
    }
    SubscriptionScreen.show(context);
    return false;
  }
}
