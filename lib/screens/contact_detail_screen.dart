import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:intl/intl.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:money_manage_app/l10n/app_localizations.dart';
import '../models/contact.dart';
import '../models/ledger_transaction.dart';
import '../services/ledger_service.dart';
import '../services/receipt_service.dart';
import '../widgets/advance_pdf_export_sheet.dart';
import '../utils/theme.dart';
import 'add_transaction_screen.dart';
import 'add_contact_screen.dart';

import '../models/user_profile.dart';

final _currency = NumberFormat.currency(locale: 'en_IN', symbol: '₹');
final _dateFmt = DateFormat('d MMM yyyy, h:mm a');

class ContactDetailScreen extends StatefulWidget {
  final LedgerContact contact;
  const ContactDetailScreen({super.key, required this.contact});

  @override
  State<ContactDetailScreen> createState() => _ContactDetailScreenState();
}

class _ContactDetailScreenState extends State<ContactDetailScreen> {
  final _service = LedgerService();

  Future<void> _shareReceipt(LedgerTransaction txn, double currentTabBalance) async {
    final file = await ReceiptService.buildTransactionReceipt(
      contact: widget.contact,
      txn: txn,
      runningBalance: currentTabBalance,
    );
    await ReceiptService.shareReceipt(
      file,
      text: 'Receipt for ${widget.contact.name} — ${_currency.format(txn.amount)}',
      phone: widget.contact.phone,
    );
  }

  Future<void> _deleteTxn(LedgerTransaction txn) async {
    final currentUid = FirebaseAuth.instance.currentUser?.uid ?? '';

    if (!txn.canDelete(currentUid)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('🔒 Action Blocked: You can only delete transaction entries created by yourself.'),
          backgroundColor: Colors.orange,
        ),
      );
      return;
    }

    if (widget.contact.isReadOnlyFor(currentUid)) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('🔒 Read-Only: Only the account owner (${widget.contact.name}) can delete entries.')),
      );
      return;
    }

    try {
      await _service.deleteTransaction(txn.id);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.toString().replaceAll('Exception: ', ''))),
        );
      }
    }
  }

  void _showClearTransactionsDialog(BuildContext context) {
    final currentUid = FirebaseAuth.instance.currentUser?.uid ?? '';
    if (widget.contact.isReadOnlyFor(currentUid)) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('🔒 Read-Only: Only the account owner (${widget.contact.name}) can clear transactions.')),
      );
      return;
    }

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Row(
          children: [
            const Icon(Icons.cleaning_services_outlined, color: Colors.orange),
            const SizedBox(width: 8),
            Expanded(child: Text('Clear Transactions for ${widget.contact.name}?')),
          ],
        ),
        content: Text(
          'Are you sure you want to clear all transaction history for "${widget.contact.name}"? The contact profile will remain, but all transaction entries will be permanently deleted.',
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: Colors.orange.shade900),
            onPressed: () async {
              Navigator.pop(ctx);
              try {
                await _service.clearAllTransactionsForContact(widget.contact.id);
                if (mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(content: Text('All transactions cleared for ${widget.contact.name}')),
                  );
                }
              } catch (e) {
                if (mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(content: Text(e.toString().replaceAll('Exception: ', ''))),
                  );
                }
              }
            },
            child: const Text('Clear Transactions'),
          ),
        ],
      ),
    );
  }

  Future<void> _exportLedger(List<LedgerTransaction> txns, bool isPdf) async {
    if (isPdf) {
      AdvancePdfExportSheet.show(
        context,
        contact: widget.contact,
        transactions: txns,
      );
    } else {
      final chronological = txns.reversed.toList();
      final file = await ReceiptService.generateLedgerCsv(
        contact: widget.contact,
        txns: chronological,
      );
      await ReceiptService.shareReceipt(
        file,
        text: 'Money report for ${widget.contact.name}',
        phone: widget.contact.phone,
      );
    }
  }

  void _showSmsReminderDialog(BuildContext context, double currentBalance) {
    final cleanPhone = widget.contact.phone.replaceAll(' ', '').replaceAll('-', '');
    final isReceivable = currentBalance >= 0;
    final absAmount = currentBalance.abs();

    final defaultMessage = isReceivable
        ? 'Dear ${widget.contact.name}, your total pending balance on Money Manage is ${_currency.format(absAmount)}. Please clear the payment at your earliest convenience. Thank you!'
        : 'Dear ${widget.contact.name}, I have a pending balance of ${_currency.format(absAmount)} to pay you. Thank you!';

    final messageCtrl = TextEditingController(text: defaultMessage);

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Row(
          children: [
            const Icon(Icons.sms, color: AppColors.primary),
            const SizedBox(width: 8),
            Expanded(child: Text('SMS Reminder: ${widget.contact.name}', style: const TextStyle(fontSize: 16))),
          ],
        ),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Phone: ${widget.contact.phone.isEmpty ? "No phone saved" : widget.contact.phone}',
                style: const TextStyle(fontSize: 12, color: Colors.grey),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: messageCtrl,
                maxLines: 3,
                decoration: const InputDecoration(
                  labelText: 'SMS Reminder Message',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 8),
              const Text(
                '• "Send Local SIM SMS" uses your mobile plan SMS pack.\n• "Send WhatsApp" opens WhatsApp directly.',
                style: TextStyle(fontSize: 11, color: Colors.grey),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          OutlinedButton.icon(
            style: OutlinedButton.styleFrom(foregroundColor: AppColors.primary),
            icon: const Icon(Icons.chat_bubble_outline, size: 16),
            label: const Text('WhatsApp'),
            onPressed: () async {
              if (cleanPhone.isEmpty) {
                ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Please add a phone number first.')));
                return;
              }
              final waUri = Uri.parse('https://wa.me/$cleanPhone?text=${Uri.encodeComponent(messageCtrl.text.trim())}');
              if (await canLaunchUrl(waUri)) {
                await launchUrl(waUri, mode: LaunchMode.externalApplication);
              }
              if (ctx.mounted) Navigator.pop(ctx);
            },
          ),
          FilledButton.icon(
            style: FilledButton.styleFrom(backgroundColor: AppColors.primary),
            icon: const Icon(Icons.sms, size: 16),
            label: const Text('Send Local SIM SMS'),
            onPressed: () async {
              if (cleanPhone.isEmpty) {
                ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Please add a phone number first.')));
                return;
              }
              final smsUri = Uri(
                scheme: 'sms',
                path: cleanPhone,
                queryParameters: <String, String>{
                  'body': messageCtrl.text.trim(),
                },
              );
              if (await canLaunchUrl(smsUri)) {
                await launchUrl(smsUri, mode: LaunchMode.externalApplication);
              } else {
                if (context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Could not open SMS app on this device.')));
                }
              }
              if (ctx.mounted) Navigator.pop(ctx);
            },
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final isBank = widget.contact.mode == ContactMode.bank;

    Widget content(List<LedgerTransaction> txns) {
      final breakdown = LedgerService.getContactBreakdown(widget.contact, txns);
      final chronological = txns.reversed.toList();
      
      double pRunning = widget.contact.openingBalance;
      double iRunning = 0;
      final pRunningAfter = <String, double>{};
      final iRunningAfter = <String, double>{};

      for (final t in chronological) {
        if (t.type == TransactionType.interest) {
          iRunning += (t.direction == TxnDirection.got ? t.amount : -t.amount);
          iRunningAfter[t.id] = iRunning;
        } else {
          if (isBank) {
            pRunning += (t.direction == TxnDirection.got ? t.amount : -t.amount);
          } else {
            pRunning += t.signedAmount;
          }
          pRunningAfter[t.id] = pRunning;
        }
      }

      if (isBank) {
        // Simple list for Banks (no tabs)
        return _TransactionListView(
          txns: txns,
          contact: widget.contact,
          breakdown: breakdown,
          runningAfter: pRunningAfter, 
          onDelete: _deleteTxn,
          onShare: _shareReceipt,
          title: 'Bank Transactions',
          tabType: _TabType.principal,
        );
      }

      // 2-tab view for Personal/Business
      final principalTxns = txns.where((t) => t.type == TransactionType.principal).toList();
      final interestTxns = txns.where((t) => t.type == TransactionType.interest).toList();

      return TabBarView(
        children: [
          _TransactionListView(
            txns: principalTxns,
            contact: widget.contact,
            breakdown: breakdown,
            runningAfter: pRunningAfter,
            onDelete: _deleteTxn,
            onShare: _shareReceipt,
            title: l10n.principalTransactions,
            tabType: _TabType.principal,
          ),
          _TransactionListView(
            txns: interestTxns,
            contact: widget.contact,
            breakdown: breakdown,
            runningAfter: iRunningAfter,
            onDelete: _deleteTxn,
            onShare: _shareReceipt,
            title: l10n.interestRecords,
            tabType: _TabType.interest,
          ),
        ],
      );
    }

    return StreamBuilder<List<LedgerTransaction>>(
      stream: _service.watchTransactionsForContact(widget.contact.id),
      builder: (context, snap) {
        final txns = snap.data ?? [];

        if (isBank) {
          return Scaffold(
            appBar: AppBar(
              title: Row(
                children: [
                  Expanded(child: Text(widget.contact.name, overflow: TextOverflow.ellipsis)),
                  if (widget.contact.isLinked) ...[
                    const SizedBox(width: 4),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1.5),
                      decoration: BoxDecoration(color: Colors.blue.shade100, borderRadius: BorderRadius.circular(4)),
                      child: const Row(
                        children: [
                          Icon(Icons.sync, size: 9, color: Colors.blue),
                          SizedBox(width: 2),
                          Text('2-WAY', style: TextStyle(fontSize: 8.5, color: Colors.blue, fontWeight: FontWeight.bold)),
                        ],
                      ),
                    ),
                  ],
                ],
              ),
              actions: [
                IconButton(
                  icon: const Icon(Icons.sms_outlined),
                  tooltip: 'Send Local SIM SMS / WhatsApp Reminder',
                  onPressed: () => _showSmsReminderDialog(context, LedgerService.contactBalance(widget.contact, txns)),
                ),
                PopupMenuButton<String>(
                  icon: const Icon(Icons.more_vert),
                  tooltip: 'More Options',
                  onSelected: (v) {
                    if (v == 'pdf') {
                      _exportLedger(txns, true);
                    } else if (v == 'csv') {
                      _exportLedger(txns, false);
                    } else if (v == 'clear_txns') {
                      _showClearTransactionsDialog(context);
                    }
                  },
                  itemBuilder: (_) => [
                    PopupMenuItem(value: 'pdf', child: Text(l10n.exportPdf)),
                    PopupMenuItem(value: 'csv', child: Text(l10n.exportCsv)),
                    const PopupMenuDivider(),
                    const PopupMenuItem(
                      value: 'clear_txns',
                      child: Row(
                        children: [
                          Icon(Icons.cleaning_services_outlined, color: Colors.orange, size: 18),
                          SizedBox(width: 8),
                          Text('Clear All Transactions', style: TextStyle(color: Colors.orange, fontWeight: FontWeight.bold)),
                        ],
                      ),
                    ),
                  ],
                ),
                IconButton(
                  icon: const Icon(Icons.edit),
                  tooltip: l10n.editContact,
                  onPressed: () => Navigator.push(
                    context,
                    MaterialPageRoute(builder: (_) => AddContactScreen(existing: widget.contact)),
                  ),
                ),
                if (!widget.contact.isReadOnlyFor(FirebaseAuth.instance.currentUser?.uid ?? ''))
                  IconButton(
                    icon: const Icon(Icons.delete_outline),
                    tooltip: l10n.delete,
                    onPressed: () async {
                      final confirmed = await showDialog<bool>(
                        context: context,
                        builder: (ctx) => AlertDialog(
                          title: Text(l10n.deleteContact),
                          content: Text(l10n.deleteContactWarning(widget.contact.name)),
                          actions: [
                            TextButton(onPressed: () => Navigator.pop(context, false), child: Text(l10n.cancel)),
                            TextButton(
                                onPressed: () => Navigator.pop(context, true),
                                child: Text(l10n.delete, style: const TextStyle(color: Colors.red))),
                          ],
                        ),
                      );
                      if (confirmed == true) {
                        try {
                          await _service.deleteContact(widget.contact.id);
                          if (context.mounted) Navigator.pop(context);
                        } catch (e) {
                          if (context.mounted) {
                            String humanMsg = 'Unable to delete contact.';
                            final raw = e.toString().toLowerCase();
                            if (raw.contains('readonly') || raw.contains('owner') || raw.contains('permission') || raw.contains('action blocked')) {
                              humanMsg = '🔒 Action Blocked: This 2-way synced account is managed by the account owner (${widget.contact.name}). Only the owner can delete it.';
                            } else {
                              humanMsg = e.toString().replaceAll('Exception: ', '');
                            }
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: Text(humanMsg),
                                backgroundColor: Colors.orange.shade900,
                              ),
                            );
                          }
                        }
                      }
                    },
                  ),
              ],
            ),
            body: content(txns),
            floatingActionButton: _buildFAB(l10n),
          );
        }

        return DefaultTabController(
          length: 2,
          child: Scaffold(
            appBar: AppBar(
              title: Row(
                children: [
                  Expanded(child: Text(widget.contact.name, overflow: TextOverflow.ellipsis)),
                  if (widget.contact.isLinked) ...[
                    const SizedBox(width: 4),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1.5),
                      decoration: BoxDecoration(color: Colors.blue.shade100, borderRadius: BorderRadius.circular(4)),
                      child: const Row(
                        children: [
                          Icon(Icons.sync, size: 9, color: Colors.blue),
                          SizedBox(width: 2),
                          Text('2-WAY', style: TextStyle(fontSize: 8.5, color: Colors.blue, fontWeight: FontWeight.bold)),
                        ],
                      ),
                    ),
                  ],
                ],
              ),
              actions: [
                IconButton(
                  icon: const Icon(Icons.sms_outlined),
                  tooltip: 'Send Local SIM SMS / WhatsApp Reminder',
                  onPressed: () => _showSmsReminderDialog(context, LedgerService.contactBalance(widget.contact, txns)),
                ),
                PopupMenuButton<String>(
                  icon: const Icon(Icons.more_vert),
                  tooltip: 'More Options',
                  onSelected: (v) {
                    if (v == 'pdf') {
                      _exportLedger(txns, true);
                    } else if (v == 'csv') {
                      _exportLedger(txns, false);
                    } else if (v == 'clear_txns') {
                      _showClearTransactionsDialog(context);
                    }
                  },
                  itemBuilder: (_) => [
                    PopupMenuItem(value: 'pdf', child: Text(l10n.exportPdf)),
                    PopupMenuItem(value: 'csv', child: Text(l10n.exportCsv)),
                    const PopupMenuDivider(),
                    const PopupMenuItem(
                      value: 'clear_txns',
                      child: Row(
                        children: [
                          Icon(Icons.cleaning_services_outlined, color: Colors.orange, size: 18),
                          SizedBox(width: 8),
                          Text('Clear All Transactions', style: TextStyle(color: Colors.orange, fontWeight: FontWeight.bold)),
                        ],
                      ),
                    ),
                  ],
                ),
                IconButton(
                  icon: const Icon(Icons.edit),
                  tooltip: l10n.editContact,
                  onPressed: () => Navigator.push(
                    context,
                    MaterialPageRoute(builder: (_) => AddContactScreen(existing: widget.contact)),
                  ),
                ),
                if (!widget.contact.isReadOnlyFor(FirebaseAuth.instance.currentUser?.uid ?? ''))
                  IconButton(
                    icon: const Icon(Icons.delete_outline),
                    tooltip: l10n.delete,
                    onPressed: () async {
                      final confirmed = await showDialog<bool>(
                        context: context,
                        builder: (ctx) => AlertDialog(
                          title: Text(l10n.deleteContact),
                          content: Text(l10n.deleteContactWarning(widget.contact.name)),
                          actions: [
                            TextButton(onPressed: () => Navigator.pop(context, false), child: Text(l10n.cancel)),
                            TextButton(
                                onPressed: () => Navigator.pop(context, true),
                                child: Text(l10n.delete, style: const TextStyle(color: Colors.red))),
                          ],
                        ),
                      );
                      if (confirmed == true) {
                        try {
                          await _service.deleteContact(widget.contact.id);
                          if (context.mounted) Navigator.pop(context);
                        } catch (e) {
                          if (context.mounted) {
                            String humanMsg = 'Unable to delete contact.';
                            final raw = e.toString().toLowerCase();
                            if (raw.contains('readonly') || raw.contains('owner') || raw.contains('permission') || raw.contains('action blocked')) {
                              humanMsg = '🔒 Action Blocked: This 2-way synced account is managed by the account owner (${widget.contact.name}). Only the owner can delete it.';
                            } else {
                              humanMsg = e.toString().replaceAll('Exception: ', '');
                            }
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: Text(humanMsg),
                                backgroundColor: Colors.orange.shade900,
                              ),
                            );
                          }
                        }
                      }
                    },
                  ),
              ],
              bottom: TabBar(
                tabs: [
                  Tab(text: l10n.generalPrincipal),
                  Tab(text: l10n.interestAccount),
                ],
                labelColor: Colors.white,
                unselectedLabelColor: Colors.white70,
                indicatorColor: Colors.white,
                indicatorWeight: 3,
              ),
            ),
            body: content(txns),
            floatingActionButton: _buildFAB(l10n),
          ),
        );
      },
    );
  }

  Widget _buildFAB(AppLocalizations l10n) {
    final currentUid = FirebaseAuth.instance.currentUser?.uid ?? '';
    if (widget.contact.isReadOnlyFor(currentUid)) {
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        decoration: BoxDecoration(color: Colors.blue.shade100, borderRadius: BorderRadius.circular(20)),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.lock_outline, size: 16, color: Colors.blue),
            const SizedBox(width: 6),
            Text('Read-Only (Managed by ${widget.contact.name})', style: const TextStyle(fontSize: 12, color: Colors.blue, fontWeight: FontWeight.bold)),
          ],
        ),
      );
    }

    return StreamBuilder<UserProfile?>(
      stream: _service.watchCurrentUserProfile(),
      builder: (context, snapshot) {
        final isPremium = snapshot.data?.isPremiumActive == true;

        if (!isPremium) {
          return FloatingActionButton.extended(
            onPressed: () {
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text('Upgrade to Premium in Settings to add data.')),
              );
            },
            icon: const Icon(Icons.lock),
            label: const Text('Locked'),
            backgroundColor: Colors.grey,
          );
        }

        return Row(
          mainAxisAlignment: MainAxisAlignment.end,
          children: [
            FloatingActionButton.extended(
              heroTag: 'gave',
              backgroundColor: AppColors.gave,
              onPressed: () => Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => AddTransactionScreen(
                    contact: widget.contact,
                    direction: TxnDirection.gave,
                  ),
                ),
              ),
              label: Text(widget.contact.mode == ContactMode.bank ? l10n.withdraw : l10n.gave),
              icon: Icon(widget.contact.mode == ContactMode.bank ? Icons.remove : Icons.arrow_upward),
            ),
            const SizedBox(width: 12),
            FloatingActionButton.extended(
              heroTag: 'got',
              backgroundColor: AppColors.got,
              onPressed: () => Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => AddTransactionScreen(
                    contact: widget.contact,
                    direction: TxnDirection.got,
                  ),
                ),
              ),
              label: Text(widget.contact.mode == ContactMode.bank ? l10n.deposit : l10n.got),
              icon: Icon(widget.contact.mode == ContactMode.bank ? Icons.add : Icons.arrow_downward),
            ),
          ],
        );
      }
    );
  }
}

enum _TabType { principal, interest }

class _TransactionListView extends StatefulWidget {
  final List<LedgerTransaction> txns;
  final LedgerContact contact;
  final ContactBreakdown breakdown;
  final Map<String, double> runningAfter;
  final Function(LedgerTransaction) onDelete;
  final Function(LedgerTransaction, double) onShare;
  final String title;
  final _TabType tabType;

  const _TransactionListView({
    required this.txns,
    required this.contact,
    required this.breakdown,
    required this.runningAfter,
    required this.onDelete,
    required this.onShare,
    required this.title,
    required this.tabType,
  });

  @override
  State<_TransactionListView> createState() => _TransactionListViewState();
}

class _TransactionListViewState extends State<_TransactionListView> {
  String _search = '';
  TxnDirection? _directionFilter;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final isBank = widget.contact.mode == ContactMode.bank;

    var displayTxns = widget.txns;
    if (_search.isNotEmpty) {
      final query = _search.toLowerCase();
      displayTxns = displayTxns.where((t) {
        final matchesNote = (t.note ?? '').toLowerCase().contains(query);
        final matchesAmount = t.amount.toString().contains(query);
        return matchesNote || matchesAmount;
      }).toList();
    }

    if (_directionFilter != null) {
      displayTxns = displayTxns.where((t) => t.direction == _directionFilter).toList();
    }

    return Column(
      children: [
        _BalanceBanner(
            breakdown: widget.breakdown,
            contact: widget.contact,
            tabType: widget.tabType),
        if (widget.contact.isLinked && widget.contact.enableSync)
          Container(
            margin: const EdgeInsets.fromLTRB(16, 8, 16, 0),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(
              color: Colors.blue.shade50,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: Colors.blue.shade300),
            ),
            child: Row(
              children: [
                Icon(widget.contact.syncPermission == 'creator_only' ? Icons.lock : Icons.sync, color: Colors.blue, size: 18),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    widget.contact.syncPermission == 'creator_only'
                        ? '🔒 Read-Only Synced Account: Entries managed by owner (${widget.contact.name}).'
                        : '🔗 Live 2-Way Synced: Both you and ${widget.contact.name} can view and edit entries in real-time!',
                    style: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Colors.blue),
                  ),
                ),
              ],
            ),
          ),
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 16),
          child: Row(
            children: [
              Text(widget.title,
                  style: const TextStyle(
                      fontWeight: FontWeight.bold,
                      color: Colors.grey,
                      fontSize: 12)),
              const Spacer(),
              if (widget.txns.isNotEmpty)
                Text(l10n.swipeToDelete,
                    style: const TextStyle(fontSize: 11, color: Colors.grey)),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 8, 8),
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
                      borderRadius: BorderRadius.circular(8),
                      borderSide: BorderSide.none,
                    ),
                  ),
                  onChanged: (v) => setState(() => _search = v),
                ),
              ),
              PopupMenuButton<String>(
                icon: Icon(Icons.filter_list, 
                  color: _directionFilter == null ? Colors.grey : AppColors.primary),
                onSelected: (val) {
                  setState(() {
                    if (val == 'all') {
                      _directionFilter = null;
                    } else if (val == 'gave') {
                      _directionFilter = TxnDirection.gave;
                    } else if (val == 'got') {
                      _directionFilter = TxnDirection.got;
                    }
                  });
                },
                itemBuilder: (context) => [
                  PopupMenuItem(value: 'all', child: Text(l10n.all)),
                  PopupMenuItem(
                    value: 'gave', 
                    child: Text(isBank ? l10n.withdraw : l10n.gave)
                  ),
                  PopupMenuItem(
                    value: 'got', 
                    child: Text(isBank ? l10n.deposit : l10n.got)
                  ),
                ],
              ),
            ],
          ),
        ),
        Expanded(
          child: displayTxns.isEmpty
              ? Center(
                  child: Text(widget.tabType == _TabType.interest
                      ? l10n.noInterestTransactions
                      : l10n.noPrincipalTransactions))
              : ListView.builder(
                  padding: const EdgeInsets.only(bottom: 90),
                  itemCount: displayTxns.length,
                  itemBuilder: (context, i) {
                    final t = displayTxns[i];
                    final isGave = t.direction == TxnDirection.gave;
                    final currentRunning = widget.runningAfter[t.id] ?? 0;

                    return Dismissible(
                      key: ValueKey(t.id),
                      direction: t.isLocked
                          ? DismissDirection.none
                          : DismissDirection.endToStart,
                      confirmDismiss: (direction) async {
                        return await showDialog<bool>(
                          context: context,
                          builder: (ctx) => AlertDialog(
                            title: Text(l10n.deleteTransaction),
                            content: Text(l10n.deleteTransactionWarning),
                            actions: [
                              TextButton(
                                  onPressed: () => Navigator.pop(ctx, false),
                                  child: Text(l10n.cancel)),
                              TextButton(
                                  onPressed: () => Navigator.pop(ctx, true),
                                  child: Text(l10n.delete,
                                      style:
                                          const TextStyle(color: Colors.red))),
                            ],
                          ),
                        );
                      },
                      background: Container(
                        color: Colors.red,
                        alignment: Alignment.centerRight,
                        padding: const EdgeInsets.only(right: 20),
                        child: const Icon(Icons.delete, color: Colors.white),
                      ),
                      onDismissed: (_) => widget.onDelete(t),
                      child: ListTile(
                        onTap: () => Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => AddTransactionScreen(
                              contact: widget.contact,
                              direction: t.direction,
                              existing: t,
                            ),
                          ),
                        ),
                        leading: CircleAvatar(
                          backgroundColor: (isGave ? AppColors.gave : AppColors.got)
                              .withValues(alpha: 0.12),
                          child: Icon(
                            isGave ? Icons.arrow_upward : Icons.arrow_downward,
                            color: isGave ? AppColors.gave : AppColors.got,
                          ),
                        ),
                        title: Row(
                          children: [
                            Text(_currency.format(t.amount),
                                style:
                                    const TextStyle(fontWeight: FontWeight.bold)),
                            const Spacer(),
                            Text(_currency.format(currentRunning.abs()),
                                style: const TextStyle(
                                    fontSize: 13,
                                    color: Colors.grey,
                                    fontWeight: FontWeight.w500)),
                          ],
                        ),
                        subtitle: Text(
                          [
                            _dateFmt.format(t.date),
                            if (t.note != null && t.note!.isNotEmpty) t.note!,
                            if (t.reminderAt != null)
                              '⏰ ${_dateFmt.format(t.reminderAt!)}',
                          ].join('\n'),
                        ),
                        isThreeLine: t.note != null || t.reminderAt != null,
                        trailing: IconButton(
                          icon: const Icon(Icons.share, color: AppColors.primary),
                          onPressed: () => widget.onShare(t, currentRunning),
                        ),
                      ),
                    );
                  },
                ),
        ),
      ],
    );
  }
}

class _BalanceBanner extends StatelessWidget {
  final ContactBreakdown breakdown;
  final LedgerContact contact;
  final _TabType tabType;

  const _BalanceBanner({
    required this.breakdown, 
    required this.contact,
    required this.tabType,
  });

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final isBank = contact.mode == ContactMode.bank;
    final showPrincipal = tabType == _TabType.principal;
    final mainValue = showPrincipal ? breakdown.principalBalance : breakdown.interestTotal;
    final secondaryLabel = showPrincipal ? l10n.totalInterest : l10n.principalBalance;
    final secondaryValue = showPrincipal ? breakdown.interestTotal : breakdown.principalBalance;
    
    final isMainPositive = mainValue >= 0;

    String mainLabel;
    if (isBank) {
      mainLabel = showPrincipal 
        ? (mainValue >= 0 ? l10n.currentBalance : l10n.lossBalance)
        : (mainValue >= 0 ? l10n.totalInterestEarned : l10n.totalInterestOwed);
    } else {
      mainLabel = showPrincipal 
        ? (mainValue >= 0 ? l10n.principalReceivable : l10n.principalPayable)
        : (mainValue >= 0 ? l10n.totalInterestEarned : l10n.totalInterestOwed);
    }

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      color: (isMainPositive ? AppColors.got : AppColors.gave).withValues(alpha: 0.08),
      child: Column(
        children: [
          Text(
            mainLabel,
            style: const TextStyle(fontSize: 12, color: Colors.grey, fontWeight: FontWeight.w500),
          ),
          Text(
            _currency.format(mainValue.abs()),
            style: TextStyle(
              fontSize: 28,
              fontWeight: FontWeight.bold,
              color: mainValue == 0 ? Colors.grey : (isMainPositive ? AppColors.got : AppColors.gave),
            ),
          ),
          if (!isBank && (breakdown.interestTotal != 0 || breakdown.principalBalance != 0)) ...[
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(8),
                boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.05), blurRadius: 4)],
              ),
              child: IntrinsicHeight(
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                  children: [
                    _SmallStat(label: secondaryLabel, value: secondaryValue),
                    const VerticalDivider(width: 32),
                    _SmallStat(label: l10n.netTotal, value: breakdown.netBalance, isBold: true),
                  ],
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _SmallStat extends StatelessWidget {
  final String label;
  final double value;
  final bool isBold;
  const _SmallStat({required this.label, required this.value, this.isBold = false});

  @override
  Widget build(BuildContext context) {
    final isPositive = value >= 0;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(label, style: const TextStyle(fontSize: 10, color: Colors.grey, fontWeight: FontWeight.bold)),
        Text(
          _currency.format(value.abs()),
          style: TextStyle(
            fontSize: isBold ? 15 : 13,
            fontWeight: isBold ? FontWeight.bold : FontWeight.w600,
            color: value == 0 ? Colors.grey : (isPositive ? AppColors.got : AppColors.gave),
          ),
        ),
      ],
    );
  }
}
