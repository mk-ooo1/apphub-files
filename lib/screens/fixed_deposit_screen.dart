import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:uuid/uuid.dart';
import '../models/fixed_deposit.dart';
import '../services/fixed_deposit_service.dart';
import '../utils/theme.dart';
import '../widgets/feature_tutorial_dialog.dart';

class FixedDepositScreen extends StatefulWidget {
  const FixedDepositScreen({super.key});

  @override
  State<FixedDepositScreen> createState() => _FixedDepositScreenState();
}

class _FixedDepositScreenState extends State<FixedDepositScreen> {
  final _service = FixedDepositService();
  final _uuid = const Uuid();
  final _currency = NumberFormat.currency(locale: 'en_IN', symbol: '₹');
  final _dateFmt = DateFormat('dd MMM yyyy');

  void _showAddEditFdDialog({FixedDeposit? existingFd}) {
    final titleCtrl = TextEditingController(text: existingFd?.title ?? '');
    final bankCtrl = TextEditingController(text: existingFd?.bankName ?? '');
    final principalCtrl = TextEditingController(
      text: existingFd != null ? existingFd.principal.toStringAsFixed(0) : '',
    );
    final rateCtrl = TextEditingController(
      text: existingFd != null ? existingFd.interestRate.toStringAsFixed(2) : '7.5',
    );
    final tenureCtrl = TextEditingController(
      text: existingFd != null ? existingFd.tenureValue.toString() : '1',
    );

    String selectedTenureUnit = existingFd?.tenureUnit ?? 'Years';
    String selectedCompounding = existingFd?.compounding ?? 'Yearly';
    DateTime selectedStartDate = existingFd?.startDate ?? DateTime.now();

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          title: Row(
            children: [
              const Icon(Icons.account_balance, color: AppColors.primary),
              const SizedBox(width: 8),
              Text(existingFd != null ? 'Edit Fixed Deposit' : 'Add Fixed Deposit / FD'),
            ],
          ),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                TextField(
                  controller: titleCtrl,
                  autofocus: true,
                  decoration: const InputDecoration(
                    labelText: 'FD Title / Name *',
                    hintText: 'e.g. SBI 1-Year FD, House Savings FD',
                    border: OutlineInputBorder(),
                    isDense: true,
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: bankCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Bank / Institution (Optional)',
                    hintText: 'e.g. SBI, HDFC, Post Office',
                    border: OutlineInputBorder(),
                    isDense: true,
                  ),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: principalCtrl,
                        keyboardType: const TextInputType.numberWithOptions(decimal: true),
                        decoration: const InputDecoration(
                          labelText: 'Deposit Amount (₹) *',
                          prefixText: '₹ ',
                          border: OutlineInputBorder(),
                          isDense: true,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: TextField(
                        controller: rateCtrl,
                        keyboardType: const TextInputType.numberWithOptions(decimal: true),
                        decoration: const InputDecoration(
                          labelText: 'Interest Rate (% p.a.) *',
                          suffixText: '%',
                          border: OutlineInputBorder(),
                          isDense: true,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: tenureCtrl,
                        keyboardType: TextInputType.number,
                        decoration: const InputDecoration(
                          labelText: 'Tenure Duration *',
                          border: OutlineInputBorder(),
                          isDense: true,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: DropdownButtonFormField<String>(
                        initialValue: selectedTenureUnit,
                        decoration: const InputDecoration(
                          labelText: 'Tenure Unit',
                          border: OutlineInputBorder(),
                          isDense: true,
                        ),
                        items: ['Years', 'Months', 'Days']
                            .map((u) => DropdownMenuItem(value: u, child: Text(u)))
                            .toList(),
                        onChanged: (val) {
                          if (val != null) setDialogState(() => selectedTenureUnit = val);
                        },
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<String>(
                  initialValue: selectedCompounding,
                  decoration: const InputDecoration(
                    labelText: 'Interest Compounding',
                    border: OutlineInputBorder(),
                    isDense: true,
                  ),
                  items: ['Yearly', 'Monthly', 'Simple']
                      .map((c) => DropdownMenuItem(value: c, child: Text('$c Compounding')))
                      .toList(),
                  onChanged: (val) {
                    if (val != null) setDialogState(() => selectedCompounding = val);
                  },
                ),
                const SizedBox(height: 12),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(Icons.calendar_today, color: AppColors.primary),
                  title: const Text('Start Date'),
                  subtitle: Text(_dateFmt.format(selectedStartDate), style: const TextStyle(fontWeight: FontWeight.bold)),
                  trailing: const Icon(Icons.edit_calendar),
                  onTap: () async {
                    final picked = await showDatePicker(
                      context: context,
                      initialDate: selectedStartDate,
                      firstDate: DateTime(2000),
                      lastDate: DateTime(2050),
                    );
                    if (picked != null) {
                      setDialogState(() => selectedStartDate = picked);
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
                final title = titleCtrl.text.trim();
                if (title.isEmpty) return;

                final principal = double.tryParse(principalCtrl.text.trim()) ?? 0.0;
                final rate = double.tryParse(rateCtrl.text.trim()) ?? 0.0;
                final tenure = int.tryParse(tenureCtrl.text.trim()) ?? 1;

                if (principal <= 0 || rate < 0 || tenure <= 0) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('Please enter valid deposit details')),
                  );
                  return;
                }

                final fd = FixedDeposit(
                  id: existingFd?.id ?? _uuid.v4(),
                  title: title,
                  bankName: bankCtrl.text.trim().isEmpty ? null : bankCtrl.text.trim(),
                  principal: principal,
                  interestRate: rate,
                  compounding: selectedCompounding,
                  startDate: selectedStartDate,
                  tenureValue: tenure,
                  tenureUnit: selectedTenureUnit,
                );

                Navigator.pop(ctx);
                if (existingFd != null) {
                  await _service.updateFixedDeposit(fd);
                } else {
                  await _service.addFixedDeposit(fd);
                }

                if (mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(content: Text(existingFd != null ? 'FD Updated' : 'FD Created Successfully')),
                  );
                }
              },
              child: Text(existingFd != null ? 'Update FD' : 'Create FD'),
            ),
          ],
        ),
      ),
    );
  }

  void _deleteFdConfirm(FixedDeposit fd) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete Fixed Deposit?'),
        content: Text('Are you sure you want to delete "${fd.title}"?'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          TextButton(
            onPressed: () async {
              Navigator.pop(ctx);
              await _service.deleteFixedDeposit(fd.id);
              if (mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(content: Text('Deleted "${fd.title}"')),
                );
              }
            },
            child: const Text('Delete', style: TextStyle(color: Colors.red)),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Bank FDs & Fixed Interest'),
        actions: [
          IconButton(
            icon: const Icon(Icons.help_outline),
            tooltip: 'How to Use Bank FDs',
            onPressed: () {
              FeatureTutorialDialog.show(
                context,
                title: 'Bank FDs & Fixed Interest',
                icon: Icons.account_balance_outlined,
                color: AppColors.primary,
                steps: [
                  'Add fixed deposits with bank name, deposit amount, interest rate (% p.a.), and tenure.',
                  'Choose compounding frequency: Yearly, Monthly, or Simple Interest.',
                  'Track live portfolio growth with daily interest accumulation calculations.',
                  'Monitor maturity dates and expected final maturity payouts.',
                ],
                tip: 'Use this tool for bank FDs, post office savings, or fixed-rate private loans!',
              );
            },
          ),
          IconButton(
            icon: const Icon(Icons.add),
            tooltip: 'Add FD',
            onPressed: () => _showAddEditFdDialog(),
          ),
        ],
      ),
      body: StreamBuilder<List<FixedDeposit>>(
        stream: _service.watchFixedDeposits(),
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return Center(child: Text('Error loading FDs: ${snapshot.error}'));
          }
          if (!snapshot.hasData) {
            return const Center(child: CircularProgressIndicator());
          }

          final fds = snapshot.data!;

          final totalPrincipal = fds.fold<double>(0, (sum, f) => sum + f.principal);
          final totalMaturity = fds.fold<double>(0, (sum, f) => sum + f.maturityAmount);
          final totalAccruedInterest = fds.fold<double>(0, (sum, f) => sum + f.currentAccruedInterest);
          final totalCurrentValue = fds.fold<double>(0, (sum, f) => sum + f.currentValue);

          return Column(
            children: [
              // Executive Header Summary Card (Live Portfolio Growth)
              Container(
                margin: const EdgeInsets.all(12),
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: isDark ? Colors.grey.shade800 : Colors.white,
                  borderRadius: BorderRadius.circular(16),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.05),
                      blurRadius: 10,
                      spreadRadius: 2,
                    ),
                  ],
                ),
                child: Column(
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text('Total Invested', style: TextStyle(fontSize: 11, color: Colors.grey)),
                            Text(_currency.format(totalPrincipal),
                                style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15)),
                          ],
                        ),
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.center,
                          children: [
                            const Text('Live Accrued Gain', style: TextStyle(fontSize: 11, color: Colors.grey)),
                            Text(
                              '+${_currency.format(totalAccruedInterest)}',
                              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15, color: AppColors.got),
                            ),
                          ],
                        ),
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            const Text('Current Value Today', style: TextStyle(fontSize: 11, color: Colors.grey)),
                            Text(
                              _currency.format(totalCurrentValue),
                              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15, color: AppColors.primary),
                            ),
                          ],
                        ),
                      ],
                    ),
                    const Divider(height: 20),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text('Expected Final Maturity Value:', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                        Text(
                          _currency.format(totalMaturity),
                          style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 17, color: AppColors.primary),
                        ),
                      ],
                    ),
                  ],
                ),
              ),

              // FDs List
              Expanded(
                child: fds.isEmpty
                    ? Center(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(Icons.account_balance_outlined, size: 60, color: Colors.grey.shade400),
                            const SizedBox(height: 12),
                            const Text('No Bank FDs or Fixed Interest investments added yet.', style: TextStyle(color: Colors.grey)),
                            const SizedBox(height: 12),
                            ElevatedButton.icon(
                              style: ElevatedButton.styleFrom(
                                backgroundColor: AppColors.primary,
                                foregroundColor: Colors.white,
                              ),
                              icon: const Icon(Icons.add),
                              label: const Text('Add Your First FD'),
                              onPressed: () => _showAddEditFdDialog(),
                            ),
                          ],
                        ),
                      )
                    : ListView.builder(
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                        itemCount: fds.length,
                        itemBuilder: (context, idx) {
                          final fd = fds[idx];
                          final isMatured = fd.isMatured;
                          final progress = fd.progressPercentage;

                          return Card(
                            elevation: 1.5,
                            margin: const EdgeInsets.only(bottom: 12),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                            child: Padding(
                              padding: const EdgeInsets.all(16.0),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Container(
                                        padding: const EdgeInsets.all(10),
                                        decoration: BoxDecoration(
                                          color: isMatured ? Colors.green.shade50 : AppColors.primary.withValues(alpha: 0.1),
                                          shape: BoxShape.circle,
                                        ),
                                        child: Icon(
                                          isMatured ? Icons.check_circle : Icons.account_balance,
                                          color: isMatured ? Colors.green : AppColors.primary,
                                          size: 22,
                                        ),
                                      ),
                                      const SizedBox(width: 12),
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment: CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              fd.title,
                                              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                                            ),
                                            const SizedBox(height: 2),
                                            Row(
                                              children: [
                                                if (fd.bankName != null && fd.bankName!.isNotEmpty) ...[
                                                  Container(
                                                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                                    decoration: BoxDecoration(
                                                      color: Colors.grey.shade200,
                                                      borderRadius: BorderRadius.circular(4),
                                                    ),
                                                    child: Text(
                                                      fd.bankName!,
                                                      style: TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: Colors.grey.shade800),
                                                    ),
                                                  ),
                                                  const SizedBox(width: 6),
                                                ],
                                                Container(
                                                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                                  decoration: BoxDecoration(
                                                    color: AppColors.primary.withValues(alpha: 0.15),
                                                    borderRadius: BorderRadius.circular(4),
                                                  ),
                                                  child: Text(
                                                    '${fd.interestRate}% p.a. (${fd.compounding})',
                                                    style: const TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: AppColors.primary),
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ],
                                        ),
                                      ),
                                      PopupMenuButton<String>(
                                        icon: const Icon(Icons.more_vert, size: 20),
                                        onSelected: (action) {
                                          if (action == 'edit') {
                                            _showAddEditFdDialog(existingFd: fd);
                                          } else if (action == 'delete') {
                                            _deleteFdConfirm(fd);
                                          }
                                        },
                                        itemBuilder: (_) => const [
                                          PopupMenuItem(value: 'edit', child: Text('Edit FD')),
                                          PopupMenuDivider(),
                                          PopupMenuItem(value: 'delete', child: Text('Delete', style: TextStyle(color: Colors.red))),
                                        ],
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 12),
                                  Row(
                                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                    children: [
                                      Text(
                                        'Tenure: ${fd.tenureValue} ${fd.tenureUnit} (${_dateFmt.format(fd.startDate)} - ${_dateFmt.format(fd.maturityDate)})',
                                        style: const TextStyle(fontSize: 11, color: Colors.grey),
                                      ),
                                      Text(
                                        isMatured ? 'Matured' : '${(progress * 100).toInt()}%',
                                        style: TextStyle(
                                          fontSize: 11,
                                          fontWeight: FontWeight.bold,
                                          color: isMatured ? Colors.green : AppColors.primary,
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 4),
                                  ClipRRect(
                                    borderRadius: BorderRadius.circular(4),
                                    child: LinearProgressIndicator(
                                      value: progress,
                                      minHeight: 6,
                                      backgroundColor: Colors.grey.shade200,
                                      valueColor: AlwaysStoppedAnimation<Color>(isMatured ? Colors.green : AppColors.primary),
                                    ),
                                  ),
                                  const Divider(height: 18),
                                  Row(
                                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                    children: [
                                      Column(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                          const Text('Principal', style: TextStyle(fontSize: 11, color: Colors.grey)),
                                          Text(_currency.format(fd.principal), style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                                        ],
                                      ),
                                      Column(
                                        crossAxisAlignment: CrossAxisAlignment.center,
                                        children: [
                                          const Text('Accrued Gain (Live)', style: TextStyle(fontSize: 11, color: Colors.grey)),
                                          Text('+${_currency.format(fd.currentAccruedInterest)}',
                                              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: AppColors.got)),
                                        ],
                                      ),
                                      Column(
                                        crossAxisAlignment: CrossAxisAlignment.end,
                                        children: [
                                          const Text('Value Today', style: TextStyle(fontSize: 11, color: Colors.grey)),
                                          Text(_currency.format(fd.currentValue),
                                              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: AppColors.primary)),
                                        ],
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                          );
                        },
                      ),
              ),
            ],
          );
        },
      ),
      floatingActionButton: FloatingActionButton.extended(
        backgroundColor: AppColors.primary,
        onPressed: () => _showAddEditFdDialog(),
        icon: const Icon(Icons.add, color: Colors.white),
        label: const Text('Add FD', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
      ),
    );
  }
}
