import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:intl/intl.dart';
import 'package:money_manage_app/l10n/app_localizations.dart';
import '../models/contact.dart';
import '../models/ledger_transaction.dart';
import '../services/ledger_service.dart';
import '../utils/theme.dart';
import '../widgets/calculator_sheet.dart';

class SplitBillScreen extends StatefulWidget {
  const SplitBillScreen({super.key});

  @override
  State<SplitBillScreen> createState() => _SplitBillScreenState();
}

class _SplitBillScreenState extends State<SplitBillScreen> {
  final _service = LedgerService();
  final _amountCtrl = TextEditingController();
  final _noteCtrl = TextEditingController();
  final List<LedgerContact> _selectedContacts = [];
  bool _includeMe = true;
  bool _saving = false;

  final _currency = NumberFormat.currency(locale: 'en_IN', symbol: '₹');

  Future<void> _save() async {
    final amount = double.tryParse(_amountCtrl.text.trim()) ?? 0;
    if (amount <= 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please enter a valid bill amount')),
      );
      return;
    }
    if (_selectedContacts.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please select at least one contact to split with')),
      );
      return;
    }

    setState(() => _saving = true);

    try {
      final totalParticipants = _selectedContacts.length + (_includeMe ? 1 : 0);
      final sharePerPerson = amount / totalParticipants;
      final note = _noteCtrl.text.trim();
      final displayNote = note.isEmpty ? 'Split Bill' : note;

      int syncedCount = 0;

      for (final contact in _selectedContacts) {
        final txn = LedgerTransaction(
          id: '',
          contactId: contact.id,
          amount: sharePerPerson,
          direction: TxnDirection.gave, // You paid for them (they owe you)
          note: '$displayNote (Split share)',
          date: DateTime.now(),
        );
        await _service.addTransaction(txn);
        if (contact.isLinked && contact.enableSync) syncedCount++;
      }

      if (mounted) {
        Navigator.pop(context);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              syncedCount > 0
                  ? 'Split ${_currency.format(amount)} among $totalParticipants people! ($syncedCount live synced to their apps)'
                  : 'Split ${_currency.format(amount)} among $totalParticipants people!',
            ),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to split bill: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final totalAmount = double.tryParse(_amountCtrl.text.trim()) ?? 0.0;
    final totalParticipants = _selectedContacts.length + (_includeMe ? 1 : 0);
    final sharePerPerson = totalAmount > 0 && totalParticipants > 0 ? totalAmount / totalParticipants : 0.0;
    final totalToReceive = sharePerPerson * _selectedContacts.length;

    final syncedSelectedCount = _selectedContacts.where((c) => c.isLinked && c.enableSync).length;

    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.splitBill),
        backgroundColor: AppColors.primary,
      ),
      body: StreamBuilder<List<LedgerContact>>(
        stream: _service.watchContacts(),
        builder: (context, snap) {
          if (!snap.hasData) return const Center(child: CircularProgressIndicator());
          final currentUid = FirebaseAuth.instance.currentUser?.uid ?? '';
          // Exclude Bank contacts and Read-Only contacts from split bill list
          final contacts = snap.data!
              .where((c) => c.mode != ContactMode.bank && !c.isReadOnlyFor(currentUid))
              .toList();

          return Column(
            children: [
              Expanded(
                child: ListView(
                  children: [
                    Padding(
                      padding: const EdgeInsets.all(16.0),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          TextField(
                            controller: _amountCtrl,
                            keyboardType: const TextInputType.numberWithOptions(decimal: true),
                            style: const TextStyle(fontSize: 26, fontWeight: FontWeight.bold, color: AppColors.primary),
                            decoration: InputDecoration(
                              labelText: 'Total Bill Amount *',
                              prefixText: '₹ ',
                              border: const OutlineInputBorder(),
                              suffixIcon: IconButton(
                                icon: const Icon(Icons.calculate_outlined, color: AppColors.primary),
                                tooltip: 'Smart Calculator',
                                onPressed: () {
                                  final currentVal = double.tryParse(_amountCtrl.text);
                                  CalculatorSheet.show(
                                    context,
                                    initialAmount: currentVal,
                                    onAmountSelected: (val) {
                                      setState(() {
                                        _amountCtrl.text = val % 1 == 0
                                            ? val.toInt().toString()
                                            : val.toStringAsFixed(2);
                                      });
                                    },
                                  );
                                },
                              ),
                            ),
                            onChanged: (_) => setState(() {}),
                          ),
                          const SizedBox(height: 12),
                          TextField(
                            controller: _noteCtrl,
                            decoration: const InputDecoration(
                              labelText: 'Bill Expense Note / Title',
                              hintText: 'e.g. Dinner, Movie, House Rent, Fuel',
                              border: OutlineInputBorder(),
                              isDense: true,
                            ),
                          ),
                          const SizedBox(height: 12),
                          CheckboxListTile(
                            contentPadding: EdgeInsets.zero,
                            title: const Text('Include my share in calculation', style: TextStyle(fontWeight: FontWeight.bold)),
                            subtitle: const Text('Keep checked if you also participated in this bill'),
                            value: _includeMe,
                            onChanged: (v) => setState(() => _includeMe = v ?? true),
                            controlAffinity: ListTileControlAffinity.leading,
                          ),
                          const SizedBox(height: 12),

                          // Live Split Summary Card
                          if (totalAmount > 0 && _selectedContacts.isNotEmpty)
                            Container(
                              padding: const EdgeInsets.all(14),
                              decoration: BoxDecoration(
                                color: AppColors.primary.withValues(alpha: 0.1),
                                borderRadius: BorderRadius.circular(16),
                                border: Border.all(color: AppColors.primary.withValues(alpha: 0.3)),
                              ),
                              child: Column(
                                children: [
                                  Row(
                                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                    children: [
                                      Column(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                          const Text('Per Person Share', style: TextStyle(fontSize: 11, color: Colors.grey)),
                                          Text(_currency.format(sharePerPerson),
                                              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16, color: AppColors.primary)),
                                        ],
                                      ),
                                      Column(
                                        crossAxisAlignment: CrossAxisAlignment.end,
                                        children: [
                                          const Text('Total You Receive', style: TextStyle(fontSize: 11, color: Colors.grey)),
                                          Text(_currency.format(totalToReceive),
                                              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16, color: AppColors.got)),
                                        ],
                                      ),
                                    ],
                                  ),
                                  if (syncedSelectedCount > 0) ...[
                                    const Divider(height: 16),
                                    Row(
                                      children: [
                                        const Icon(Icons.sync, color: Colors.blue, size: 16),
                                        const SizedBox(width: 6),
                                        Expanded(
                                          child: Text(
                                            '🔗 Live 2-Way Sync Active: $syncedSelectedCount selected contacts will automatically receive this entry live on their apps!',
                                            style: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Colors.blue),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ],
                                ],
                              ),
                            ),
                        ],
                      ),
                    ),
                    const Divider(),

                    // Contact Selection List
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text('Select Contacts to Split With (${_selectedContacts.length}):',
                              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
                          if (contacts.isNotEmpty)
                            TextButton(
                              onPressed: () {
                                setState(() {
                                  if (_selectedContacts.length == contacts.length) {
                                    _selectedContacts.clear();
                                  } else {
                                    _selectedContacts.clear();
                                    _selectedContacts.addAll(contacts);
                                  }
                                });
                              },
                              child: Text(_selectedContacts.length == contacts.length ? 'Deselect All' : 'Select All'),
                            ),
                        ],
                      ),
                    ),

                    if (contacts.isEmpty)
                      Padding(
                        padding: const EdgeInsets.all(32.0),
                        child: Center(child: Text(l10n.noContacts)),
                      )
                    else
                      ...contacts.map((c) {
                        final isSelected = _selectedContacts.any((sc) => sc.id == c.id);
                        return CheckboxListTile(
                          title: Row(
                            children: [
                              Expanded(child: Text(c.name, style: const TextStyle(fontWeight: FontWeight.bold))),
                              if (c.isLinked && c.enableSync) ...[
                                const SizedBox(width: 6),
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                  decoration: BoxDecoration(color: Colors.blue.shade50, borderRadius: BorderRadius.circular(4), border: Border.all(color: Colors.blue.shade200)),
                                  child: const Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Icon(Icons.sync, size: 10, color: Colors.blue),
                                      SizedBox(width: 2),
                                      Text('2-WAY SYNC', style: TextStyle(fontSize: 9, color: Colors.blue, fontWeight: FontWeight.bold)),
                                    ],
                                  ),
                                ),
                              ],
                            ],
                          ),
                          subtitle: Text(c.phone.isNotEmpty ? c.phone : 'No phone saved', style: const TextStyle(fontSize: 12)),
                          value: isSelected,
                          activeColor: AppColors.primary,
                          onChanged: (v) {
                            setState(() {
                              if (v == true) {
                                _selectedContacts.add(c);
                              } else {
                                _selectedContacts.removeWhere((sc) => sc.id == c.id);
                              }
                            });
                          },
                        );
                      }),
                  ],
                ),
              ),

              // Confirm Split Button
              Padding(
                padding: const EdgeInsets.all(16.0),
                child: SizedBox(
                  width: double.infinity,
                  height: 50,
                  child: FilledButton.icon(
                    onPressed: _saving ? null : _save,
                    style: FilledButton.styleFrom(
                      backgroundColor: AppColors.primary,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                    ),
                    icon: const Icon(Icons.call_split),
                    label: _saving
                        ? const CircularProgressIndicator(color: Colors.white)
                        : Text('Split ${_currency.format(totalAmount)} Now', style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}
