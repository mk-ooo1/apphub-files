import 'package:flutter/material.dart';
import '../utils/theme.dart';

class HelpScreen extends StatelessWidget {
  const HelpScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('How to Use Money Manage'),
        backgroundColor: AppColors.primary,
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: const [
          _HelpSection(
            icon: Icons.account_balance_wallet,
            title: '1. Customer & Bank Ledgers (Principal & Interest)',
            body:
                '• Tap "+ Add Contact" or "+ Add Bank" to create profiles with opening balances.\n'
                '• Record "Gave" (Debit) or "Got" (Credit) transactions instantly.\n'
                '• Separate Principal and Interest tabs with independent running totals.\n'
                '• Toggle "Lock Transaction" to create cumulative, tamper-proof entries.',
          ),
          _HelpSection(
            icon: Icons.inventory_2_outlined,
            title: '2. Inventory & Traffic Light Stock Cards',
            body:
                '• Traffic Light Cards: Green (Healthy), Amber (Low Stock), Red (Out of Stock).\n'
                '• Command & Scan Bar: Quick SKU/Barcode scanning to search items.\n'
                '• Mobile-First Quick Adjust Sheet (+ Stock In / - Stock Out) with optional manual selling price update!\n'
                '• Optional FEFO Expiry tracking with 30-day advance expiry warnings.',
          ),
          _HelpSection(
            icon: Icons.file_upload_outlined,
            title: '3. 3-Level Bulk Import (CSV, Gemini AI, Spreadsheet)',
            body:
                '• 📄 CSV Upload: Bulk import products directly from Excel/CSV files.\n'
                '• 🤖 Gemini 2.5 AI Bill Snap: Take a photo of any bill/invoice for AI JSON auto-parsing of product names, prices, and quantities!\n'
                '• 📊 Multi-Row Spreadsheet Grid: Type multiple products directly in a live grid.\n'
                '• 🛡️ Duplicate Protection: Automatically increments existing stock without creating duplicate product cards.',
          ),
          _HelpSection(
            icon: Icons.checklist_outlined,
            title: '4. Bills & Purchase Checklists',
            body:
                '• Create checklists for home, shop restock, or utility bills.\n'
                '• Purchase-Time Confirmation: When checking off items, confirm the actual counter price and quantity paid.\n'
                '• Calculates Estimated Cost vs. Actual Spent Cost in real-time.',
          ),
          _HelpSection(
            icon: Icons.account_balance,
            title: '5. Bank FDs & Fixed Interest Tracker',
            body:
                '• Track fixed deposits and fixed interest loans with tenure in Years, Months, or Days.\n'
                '• Choose Yearly, Monthly, or Simple Interest compounding.\n'
                '• Live Automatic Interest Accrual: Interest increases automatically every day up to today!',
          ),
          _HelpSection(
            icon: Icons.calculate_outlined,
            title: '6. Smart Calculator with GST & 10-Item History',
            body:
                '• Real-time arithmetic evaluation with quick GST chips (+5%, +12%, +18%, +28%, -18% Base).\n'
                '• 1-Tap Clipboard Copy for live results.\n'
                '• Dedicated History Page (Last 10): Tap the History icon to view, copy, or reload any of your last 10 calculations!',
          ),
          _HelpSection(
            icon: Icons.picture_as_pdf_outlined,
            title: '7. Advance PDF Export & Custom Invoices',
            body:
                '• Filter by Date Range (This Month, Last 30 Days, Custom Range).\n'
                '• Filter by Transaction Type (Principal, Interest, Gave, Got).\n'
                '• Selective Transaction Checkboxes: Select specific items to generate on the PDF.\n'
                '• Custom Business Name, Phone, Terms/Notes, Status Stamps (SETTLED, RECEIVABLE), and Authorized Signature lines!',
          ),
          _HelpSection(
            icon: Icons.call_split,
            title: '8. Split Bills & Group Expenses',
            body:
                '• Tap "Split Bill" to divide a shared expense among multiple contacts.\n'
                '• Automatically calculates individual shares and posts entries directly to each person\'s ledger.',
          ),
          _HelpSection(
            icon: Icons.notifications_active_outlined,
            title: '9. Reminders & Recurring Alerts',
            body:
                '• Set one-time or recurring reminders (Daily, Weekly, Monthly) for dues, EMI, or rent.\n'
                '• One-time reminders include automatic 30-minute advance notifications.',
          ),
          _HelpSection(
            icon: Icons.security,
            title: '10. Cross-Platform Sync, Security & Data Clear',
            body:
                '• Seamless Email/Password, Password Reset, and Guest login across Mobile & Windows Desktop.\n'
                '• Set 4-digit App PIN lock in Settings for device security.\n'
                '• Clear All App Data: Secure option under Settings with mandatory "DELETE" typing confirmation.',
          ),
        ],
      ),
    );
  }
}

class _HelpSection extends StatelessWidget {
  final IconData icon;
  final String title;
  final String body;

  const _HelpSection({
    required this.icon,
    required this.title,
    required this.body,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    return Card(
      elevation: 1.5,
      margin: const EdgeInsets.only(bottom: 12),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: AppColors.primary.withValues(alpha: 0.1),
                shape: BoxShape.circle,
              ),
              child: Icon(icon, color: AppColors.primary, size: 22),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    body,
                    style: TextStyle(
                      fontSize: 13,
                      height: 1.4,
                      color: isDark ? Colors.grey.shade300 : Colors.black87,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
