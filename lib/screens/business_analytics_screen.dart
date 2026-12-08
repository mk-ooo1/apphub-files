import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:uuid/uuid.dart';
import '../models/business_cashflow.dart';
import '../services/business_analytics_service.dart';
import '../utils/theme.dart';
import '../widgets/feature_tutorial_dialog.dart';

class BusinessAnalyticsScreen extends StatefulWidget {
  const BusinessAnalyticsScreen({super.key});

  @override
  State<BusinessAnalyticsScreen> createState() => _BusinessAnalyticsScreenState();
}

class _BusinessAnalyticsScreenState extends State<BusinessAnalyticsScreen> {
  final _service = BusinessAnalyticsService();
  final _uuid = const Uuid();
  final _currency = NumberFormat.currency(locale: 'en_IN', symbol: '₹');
  final _dateFmt = DateFormat('dd MMM yyyy, h:mm a');
  final _dayFmt = DateFormat('yyyy-MM-dd');

  void _showAddCashflowDialog({required CashflowType type}) {
    final titleCtrl = TextEditingController();
    final amountCtrl = TextEditingController();
    final noteCtrl = TextEditingController();
    String selectedCategory = type == CashflowType.income ? 'Sales' : 'Raw Material';
    PaymentMethod selectedMethod = PaymentMethod.cash;

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          title: Row(
            children: [
              Icon(
                type == CashflowType.income ? Icons.arrow_downward : Icons.arrow_upward,
                color: type == CashflowType.income ? Colors.green : Colors.red,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  type == CashflowType.income ? 'Record Income / Cash In' : 'Record Expense / Cash Out',
                  style: const TextStyle(fontSize: 16),
                ),
              ),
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
                  decoration: InputDecoration(
                    labelText: type == CashflowType.income ? 'Income Title (e.g. Counter Sales)' : 'Expense Title (e.g. Supplier Pay, Rent)',
                    border: const OutlineInputBorder(),
                    isDense: true,
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: amountCtrl,
                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  decoration: const InputDecoration(
                    labelText: 'Amount (₹) *',
                    prefixText: '₹ ',
                    border: OutlineInputBorder(),
                    isDense: true,
                  ),
                ),
                const SizedBox(height: 12),

                // Payment Method Selector (Cash vs Online)
                const Text('Payment Mode:', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
                const SizedBox(height: 6),
                SegmentedButton<PaymentMethod>(
                  segments: const [
                    ButtonSegment(value: PaymentMethod.cash, label: Text('💵 Cash'), icon: Icon(Icons.money, size: 16)),
                    ButtonSegment(value: PaymentMethod.online, label: Text('💳 Online'), icon: Icon(Icons.qr_code, size: 16)),
                  ],
                  selected: {selectedMethod},
                  onSelectionChanged: (set) {
                    setDialogState(() => selectedMethod = set.first);
                  },
                ),
                const SizedBox(height: 12),

                DropdownButtonFormField<String>(
                  initialValue: selectedCategory,
                  decoration: const InputDecoration(
                    labelText: 'Category',
                    border: OutlineInputBorder(),
                    isDense: true,
                  ),
                  items: (type == CashflowType.income
                          ? ['Sales', 'Services', 'Rent Income', 'Refund', 'Other Income']
                          : ['Raw Material', 'Supplier Pay', 'Rent', 'Electricity', 'Salary', 'Transport', 'Other Expense'])
                      .map((c) => DropdownMenuItem(value: c, child: Text(c)))
                      .toList(),
                  onChanged: (val) {
                    if (val != null) setDialogState(() => selectedCategory = val);
                  },
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: noteCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Note / Bill Ref (Optional)',
                    border: OutlineInputBorder(),
                    isDense: true,
                  ),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
            FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: type == CashflowType.income ? Colors.green.shade800 : Colors.red.shade800,
              ),
              onPressed: () async {
                final title = titleCtrl.text.trim();
                final amount = double.tryParse(amountCtrl.text.trim()) ?? 0.0;
                if (title.isEmpty || amount <= 0) return;

                final entry = CashflowEntry(
                  id: _uuid.v4(),
                  title: title,
                  amount: amount,
                  type: type,
                  method: selectedMethod,
                  category: selectedCategory,
                  date: DateTime.now(),
                  note: noteCtrl.text.trim().isEmpty ? null : noteCtrl.text.trim(),
                );

                Navigator.pop(ctx);
                await _service.addCashflowEntry(entry);
                if (mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(content: Text('Recorded ${type == CashflowType.income ? "Income" : "Expense"} of ${_currency.format(amount)}')),
                  );
                }
              },
              child: Text(type == CashflowType.income ? 'Save Income' : 'Save Expense'),
            ),
          ],
        ),
      ),
    );
  }

  void _showSettleDaybookDialog(DailyDaybook todayBook) {
    final actualCashCtrl = TextEditingController(
      text: todayBook.actualClosingCash != null
          ? todayBook.actualClosingCash!.toStringAsFixed(0)
          : todayBook.expectedClosingCash.toStringAsFixed(0),
    );

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Row(
          children: [
            Icon(Icons.point_of_sale, color: AppColors.primary),
            SizedBox(width: 8),
            Expanded(child: Text('Settle Cash Drawer', style: TextStyle(fontSize: 16))),
          ],
        ),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Date: ${DateFormat("dd MMM yyyy").format(todayBook.date)}', style: const TextStyle(fontWeight: FontWeight.bold)),
              const SizedBox(height: 10),
              Text('Opening Cash: ${_currency.format(todayBook.openingCash)}'),
              Text('Cash Collected (+): ${_currency.format(todayBook.cashIn)}'),
              Text('Cash Spent (-): ${_currency.format(todayBook.cashOut)}'),
              const Divider(),
              Text('Expected Cash in Drawer: ${_currency.format(todayBook.expectedClosingCash)}', style: const TextStyle(fontWeight: FontWeight.bold, color: AppColors.primary)),
              const SizedBox(height: 14),
              TextField(
                controller: actualCashCtrl,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                decoration: const InputDecoration(
                  labelText: 'Actual Counted Cash in Drawer (₹)',
                  prefixText: '₹ ',
                  border: OutlineInputBorder(),
                  isDense: true,
                ),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: AppColors.primary),
            onPressed: () async {
              final actualCount = double.tryParse(actualCashCtrl.text.trim()) ?? todayBook.expectedClosingCash;
              final updatedBook = DailyDaybook(
                id: todayBook.id,
                date: todayBook.date,
                openingCash: todayBook.openingCash,
                cashIn: todayBook.cashIn,
                cashOut: todayBook.cashOut,
                onlineIn: todayBook.onlineIn,
                onlineOut: todayBook.onlineOut,
                actualClosingCash: actualCount,
                isClosed: true,
              );

              Navigator.pop(ctx);
              await _service.saveDaybook(updatedBook);
              if (mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Daybook Settled & Locked Successfully!')),
                );
              }
            },
            child: const Text('Settle & Lock Drawer'),
          ),
        ],
      ),
    );
  }

  void _clearAllPastDaybooksConfirm() {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Row(
          children: [
            Icon(Icons.delete_sweep, color: Colors.red),
            SizedBox(width: 8),
            Text('Clear Past Daybooks?'),
          ],
        ),
        content: const Text(
          'Are you sure you want to clear all past daybook history records? Your recorded cashflow income and expenses will remain completely safe.',
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: Colors.red),
            onPressed: () async {
              Navigator.pop(ctx);
              await _service.clearAllDaybooks();
              if (mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Past daybook history cleared successfully.')),
                );
              }
            },
            child: const Text('Clear All History'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    return DefaultTabController(
      length: 2,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Business Health & Daybook'),
          actions: [
            IconButton(
              icon: const Icon(Icons.help_outline),
              tooltip: 'How to Use Business Analytics',
              onPressed: () {
                FeatureTutorialDialog.show(
                  context,
                  title: 'Business Health & Daybook',
                  icon: Icons.trending_up,
                  color: AppColors.primary,
                  steps: [
                    'Record daily sales, income, and business expenses with Cash or Online (UPI) mode tags.',
                    'View live Profit Margin (%) and real-time Cash In/Out vs Online In/Out breakdown.',
                    'At day-end, open "Daily Daybook" tab to count physical cash in your drawer.',
                    'Settle & Lock Drawer to detect any cash mismatch or shortage automatically.',
                  ],
                  tip: 'Use categories (Raw Material, Rent, Supplier) to track where your money goes!',
                );
              },
            ),
          ],
          bottom: const TabBar(
            indicatorColor: Colors.white,
            labelColor: Colors.white,
            unselectedLabelColor: Colors.white70,
            tabs: [
              Tab(icon: Icon(Icons.trending_up, size: 20), text: 'Growth'),
              Tab(icon: Icon(Icons.point_of_sale, size: 20), text: 'Daybook'),
            ],
          ),
        ),
        body: Center(
          child: Container(
            constraints: const BoxConstraints(maxWidth: 620),
            child: TabBarView(
              children: [
                _buildGrowthTab(isDark),
                _buildDaybookTab(isDark),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildGrowthTab(bool isDark) {
    return StreamBuilder<List<CashflowEntry>>(
      stream: _service.watchCashflowEntries(),
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return Center(child: Text('Error loading cashflow: ${snapshot.error}'));
        }
        if (!snapshot.hasData) {
          return const Center(child: CircularProgressIndicator());
        }

        final entries = snapshot.data!;

        final totalIncome = entries.where((e) => e.type == CashflowType.income).fold<double>(0, (sum, e) => sum + e.amount);
        final totalExpenses = entries.where((e) => e.type == CashflowType.expense).fold<double>(0, (sum, e) => sum + e.amount);
        final netProfit = totalIncome - totalExpenses;
        final margin = totalIncome > 0 ? ((netProfit / totalIncome) * 100).clamp(-100.0, 100.0) : 0.0;

        final cashIn = entries.where((e) => e.type == CashflowType.income && e.method == PaymentMethod.cash).fold<double>(0, (sum, e) => sum + e.amount);
        final cashOut = entries.where((e) => e.type == CashflowType.expense && e.method == PaymentMethod.cash).fold<double>(0, (sum, e) => sum + e.amount);
        final onlineIn = entries.where((e) => e.type == CashflowType.income && e.method == PaymentMethod.online).fold<double>(0, (sum, e) => sum + e.amount);
        final onlineOut = entries.where((e) => e.type == CashflowType.expense && e.method == PaymentMethod.online).fold<double>(0, (sum, e) => sum + e.amount);

        final isHealthy = netProfit >= 0;

        return Column(
          children: [
            // How Growth Works Explanatory Banner
            Container(
              margin: const EdgeInsets.fromLTRB(12, 12, 12, 0),
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: isDark ? Colors.grey.shade800 : Colors.blue.shade50,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: Colors.blue.shade200),
              ),
              child: const Row(
                children: [
                  Icon(Icons.lightbulb_outline, color: AppColors.primary, size: 20),
                  SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      '💡 Business Health Tool: Track daily Cash vs Online Sales & Expenses. Net Profit = Income - Expenses.',
                      style: TextStyle(fontSize: 11, fontWeight: FontWeight.w500),
                    ),
                  ),
                ],
              ),
            ),

            // Business Growth Hero Summary Card (100% Responsive, Zero Overflow)
            Container(
              margin: const EdgeInsets.all(12),
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: isHealthy
                      ? [const Color(0xFF0F5257), AppColors.primary, const Color(0xFF0B3C40)]
                      : [Colors.red.shade900, Colors.red.shade700, Colors.red.shade900],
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
                                color: Colors.white.withValues(alpha: 0.2),
                                borderRadius: BorderRadius.circular(6),
                              ),
                              child: Text(
                                isHealthy ? '🚀 Growing Business' : '⚠️ Tight Margin',
                                style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.bold),
                              ),
                            ),
                            const SizedBox(height: 6),
                            FittedBox(
                              fit: BoxFit.scaleDown,
                              alignment: Alignment.centerLeft,
                              child: Text(
                                _currency.format(netProfit.abs()),
                                style: const TextStyle(color: Colors.white, fontSize: 24, fontWeight: FontWeight.bold),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          const Text('Profit Margin', style: TextStyle(color: Colors.white70, fontSize: 11)),
                          FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text(
                              '${margin >= 0 ? "+" : ""}${margin.toStringAsFixed(1)}%',
                              style: TextStyle(
                                color: isHealthy ? Colors.greenAccent.shade200 : Colors.amberAccent,
                                fontSize: 18,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                  const Divider(height: 20, color: Colors.white24),

                  // Cash vs Online Breakdown Bar (Responsive Fitted Columns)
                  Row(
                    children: [
                      Expanded(
                        child: Column(
                          children: [
                            const Text('💵 Cash Flow', style: TextStyle(color: Colors.white70, fontSize: 11)),
                            const SizedBox(height: 2),
                            FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Text('In: ${_currency.format(cashIn)}', style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.bold)),
                            ),
                            FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Text('Out: ${_currency.format(cashOut)}', style: const TextStyle(color: Colors.white70, fontSize: 10)),
                            ),
                          ],
                        ),
                      ),
                      Container(width: 1, height: 28, color: Colors.white24, margin: const EdgeInsets.symmetric(horizontal: 6)),
                      Expanded(
                        child: Column(
                          children: [
                            const Text('💳 Online / UPI', style: TextStyle(color: Colors.white70, fontSize: 11)),
                            const SizedBox(height: 2),
                            FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Text('In: ${_currency.format(onlineIn)}', style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.bold)),
                            ),
                            FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Text('Out: ${_currency.format(onlineOut)}', style: const TextStyle(color: Colors.white70, fontSize: 10)),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),

            // Quick Record Buttons (+ Income / - Expense)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: Row(
                children: [
                  Expanded(
                    child: FilledButton.icon(
                      style: FilledButton.styleFrom(
                        backgroundColor: Colors.green.shade800,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                      ),
                      icon: const Icon(Icons.arrow_downward, size: 18),
                      label: const Text('+ Record Income'),
                      onPressed: () => _showAddCashflowDialog(type: CashflowType.income),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: FilledButton.icon(
                      style: FilledButton.styleFrom(
                        backgroundColor: Colors.red.shade800,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                      ),
                      icon: const Icon(Icons.arrow_upward, size: 18),
                      label: const Text('- Record Expense'),
                      onPressed: () => _showAddCashflowDialog(type: CashflowType.expense),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),

            // Cashflow Stream List
            Expanded(
              child: entries.isEmpty
                  ? Center(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(Icons.query_stats, size: 60, color: Colors.grey.shade400),
                          const SizedBox(height: 12),
                          const Text('No business cashflow recorded yet.', style: TextStyle(color: Colors.grey)),
                        ],
                      ),
                    )
                  : ListView.builder(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                      itemCount: entries.length,
                      itemBuilder: (context, idx) {
                        final entry = entries[idx];
                        final isIncome = entry.type == CashflowType.income;
                        final isCash = entry.method == PaymentMethod.cash;

                        return Card(
                          margin: const EdgeInsets.only(bottom: 8),
                          child: ListTile(
                            leading: CircleAvatar(
                              backgroundColor: isIncome ? Colors.green.shade50 : Colors.red.shade50,
                              child: Icon(
                                isIncome ? Icons.arrow_downward : Icons.arrow_upward,
                                color: isIncome ? Colors.green : Colors.red,
                                size: 20,
                              ),
                            ),
                            title: Row(
                              children: [
                                Expanded(child: Text(entry.title, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14))),
                                Text(
                                  '${isIncome ? "+" : "-"} ${_currency.format(entry.amount)}',
                                  style: TextStyle(
                                    fontWeight: FontWeight.bold,
                                    color: isIncome ? Colors.green.shade800 : Colors.red.shade800,
                                  ),
                                ),
                              ],
                            ),
                            subtitle: Row(
                              children: [
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                  decoration: BoxDecoration(
                                    color: isCash ? Colors.amber.shade100 : Colors.blue.shade100,
                                    borderRadius: BorderRadius.circular(4),
                                  ),
                                  child: Text(
                                    isCash ? '💵 Cash' : '💳 Online',
                                    style: TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: isCash ? Colors.amber.shade900 : Colors.blue.shade900),
                                  ),
                                ),
                                const SizedBox(width: 6),
                                Text(entry.category, style: const TextStyle(fontSize: 11, color: Colors.grey)),
                                const Spacer(),
                                Text(_dateFmt.format(entry.date), style: const TextStyle(fontSize: 10, color: Colors.grey)),
                              ],
                            ),
                            trailing: IconButton(
                              icon: const Icon(Icons.delete_outline, color: Colors.red, size: 20),
                              onPressed: () => _service.deleteCashflowEntry(entry.id),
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

  Widget _buildDaybookTab(bool isDark) {
    return StreamBuilder<List<CashflowEntry>>(
      stream: _service.watchCashflowEntries(),
      builder: (context, snapshot) {
        final entries = snapshot.data ?? [];
        final todayStr = _dayFmt.format(DateTime.now());

        // Calculate today's cashflow
        final todayEntries = entries.where((e) => _dayFmt.format(e.date) == todayStr).toList();
        final cashIn = todayEntries.where((e) => e.type == CashflowType.income && e.method == PaymentMethod.cash).fold<double>(0, (sum, e) => sum + e.amount);
        final cashOut = todayEntries.where((e) => e.type == CashflowType.expense && e.method == PaymentMethod.cash).fold<double>(0, (sum, e) => sum + e.amount);
        final onlineIn = todayEntries.where((e) => e.type == CashflowType.income && e.method == PaymentMethod.online).fold<double>(0, (sum, e) => sum + e.amount);
        final onlineOut = todayEntries.where((e) => e.type == CashflowType.expense && e.method == PaymentMethod.online).fold<double>(0, (sum, e) => sum + e.amount);

        final todayBook = DailyDaybook(
          id: todayStr,
          date: DateTime.now(),
          openingCash: 0.0,
          cashIn: cashIn,
          cashOut: cashOut,
          onlineIn: onlineIn,
          onlineOut: onlineOut,
        );

        return StreamBuilder<List<DailyDaybook>>(
          stream: _service.watchDaybooks(),
          builder: (context, daybookSnap) {
            final savedBooks = daybookSnap.data ?? [];
            final currentSavedBook = savedBooks.firstWhere(
              (b) => b.id == todayStr,
              orElse: () => todayBook,
            );

            return ListView(
              padding: const EdgeInsets.all(16),
              children: [
                // Daybook Explanatory Banner
                Container(
                  margin: const EdgeInsets.only(bottom: 12),
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: isDark ? Colors.grey.shade800 : Colors.amber.shade50,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: Colors.amber.shade300),
                  ),
                  child: const Row(
                    children: [
                      Icon(Icons.help_outline, color: AppColors.primary, size: 20),
                      SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          '💡 What is Daybook? Count your physical cash drawer at day-end. The app checks if your counted cash matches expected sales or if there\'s a shortage.',
                          style: TextStyle(fontSize: 11, fontWeight: FontWeight.w500),
                        ),
                      ),
                    ],
                  ),
                ),

                // Today's Cash Drawer Card
                Card(
                  elevation: 2,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                  child: Padding(
                    padding: const EdgeInsets.all(16.0),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            const Row(
                              children: [
                                Icon(Icons.point_of_sale, color: AppColors.primary),
                                SizedBox(width: 8),
                                Text('Today\'s Cash Drawer (Galla)', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                              ],
                            ),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                              decoration: BoxDecoration(
                                color: currentSavedBook.isClosed ? Colors.green.shade100 : Colors.amber.shade100,
                                borderRadius: BorderRadius.circular(6),
                              ),
                              child: Text(
                                currentSavedBook.isClosed ? 'Locked / Settled' : 'Open Drawer',
                                style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: currentSavedBook.isClosed ? Colors.green.shade900 : Colors.amber.shade900),
                              ),
                            ),
                          ],
                        ),
                        const Divider(height: 20),

                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            const Text('Cash Collected (+):'),
                            FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Text(_currency.format(cashIn), style: const TextStyle(fontWeight: FontWeight.bold, color: Colors.green)),
                            ),
                          ],
                        ),
                        const SizedBox(height: 6),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            const Text('Cash Spent (-):'),
                            FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Text(_currency.format(cashOut), style: const TextStyle(fontWeight: FontWeight.bold, color: Colors.red)),
                            ),
                          ],
                        ),
                        const Divider(),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            const Text('Expected Cash in Hand:', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15)),
                            FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Text(_currency.format(todayBook.expectedClosingCash), style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 18, color: AppColors.primary)),
                            ),
                          ],
                        ),
                        if (currentSavedBook.actualClosingCash != null) ...[
                          const SizedBox(height: 8),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              const Text('Actual Counted Cash:'),
                              FittedBox(
                                fit: BoxFit.scaleDown,
                                child: Text(_currency.format(currentSavedBook.actualClosingCash!), style: const TextStyle(fontWeight: FontWeight.bold)),
                              ),
                            ],
                          ),
                          const SizedBox(height: 4),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              const Text('Cash Mismatch / Variance:'),
                              FittedBox(
                                fit: BoxFit.scaleDown,
                                child: Text(
                                  '${currentSavedBook.cashVariance >= 0 ? "+" : ""}${_currency.format(currentSavedBook.cashVariance)}',
                                  style: TextStyle(
                                    fontWeight: FontWeight.bold,
                                    color: currentSavedBook.cashVariance == 0
                                        ? Colors.green
                                        : (currentSavedBook.cashVariance > 0 ? Colors.blue : Colors.red),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ],
                        const SizedBox(height: 16),
                        SizedBox(
                          width: double.infinity,
                          child: FilledButton.icon(
                            style: FilledButton.styleFrom(backgroundColor: AppColors.primary),
                            icon: const Icon(Icons.lock_clock),
                            label: Text(currentSavedBook.isClosed ? 'Update Settle Drawer' : 'Settle & Lock Drawer'),
                            onPressed: () => _showSettleDaybookDialog(todayBook),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 20),

                // Past Daybooks Header with Clear All Button
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text('Past Daybooks History:', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                    if (savedBooks.isNotEmpty)
                      TextButton.icon(
                        icon: const Icon(Icons.delete_sweep, size: 18, color: Colors.red),
                        label: const Text('Clear Past History', style: TextStyle(color: Colors.red, fontSize: 12)),
                        onPressed: _clearAllPastDaybooksConfirm,
                      ),
                  ],
                ),
                const SizedBox(height: 8),

                if (savedBooks.isEmpty)
                  const Text('No past daybook records found.', style: TextStyle(color: Colors.grey)),

                ...savedBooks.map((b) => Card(
                      margin: const EdgeInsets.only(bottom: 8),
                      child: ListTile(
                        leading: const Icon(Icons.receipt_long, color: AppColors.primary),
                        title: Text('Daybook: ${_dayFmt.format(b.date)}', style: const TextStyle(fontWeight: FontWeight.bold)),
                        subtitle: Text('Cash In: ${_currency.format(b.cashIn)} | Cash Out: ${_currency.format(b.cashOut)}'),
                        trailing: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              crossAxisAlignment: CrossAxisAlignment.end,
                              children: [
                                Text(_currency.format(b.netDailyProfit), style: TextStyle(fontWeight: FontWeight.bold, color: b.netDailyProfit >= 0 ? Colors.green : Colors.red)),
                                Text(b.isClosed ? 'Locked' : 'Open', style: const TextStyle(fontSize: 10, color: Colors.grey)),
                              ],
                            ),
                            const SizedBox(width: 4),
                            IconButton(
                              icon: const Icon(Icons.delete_outline, color: Colors.red, size: 20),
                              tooltip: 'Delete Daybook',
                              onPressed: () => _service.deleteDaybook(b.id),
                            ),
                          ],
                        ),
                      ),
                    )),
              ],
            );
          },
        );
      },
    );
  }
}
