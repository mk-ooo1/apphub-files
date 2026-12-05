import 'dart:io';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:path_provider/path_provider.dart';
import '../models/contact.dart';
import '../models/ledger_transaction.dart';
import '../services/receipt_service.dart';
import '../utils/theme.dart';

class AdvancePdfExportSheet extends StatefulWidget {
  final LedgerContact contact;
  final List<LedgerTransaction> transactions;

  const AdvancePdfExportSheet({
    super.key,
    required this.contact,
    required this.transactions,
  });

  static Future<void> show(
    BuildContext context, {
    required LedgerContact contact,
    required List<LedgerTransaction> transactions,
  }) {
    return showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => AdvancePdfExportSheet(
        contact: contact,
        transactions: transactions,
      ),
    );
  }

  @override
  State<AdvancePdfExportSheet> createState() => _AdvancePdfExportSheetState();
}

class _AdvancePdfExportSheetState extends State<AdvancePdfExportSheet> {
  final _dateFmt = DateFormat('dd MMM yyyy');
  final _pdfDateFmt = DateFormat('dd/MM/yyyy HH:mm');

  late final _bizNameCtrl = TextEditingController(text: 'Money Manage');
  late final _bizPhoneCtrl = TextEditingController();
  late final _customTermsCtrl = TextEditingController(
    text: 'Thank you for your business! Please settle outstanding balances promptly.',
  );

  String _dateFilter = 'All Time'; // 'All Time', 'This Month', 'Last 30 Days', 'Custom'
  DateTimeRange? _customDateRange;
  String _txnTypeFilter = 'All'; // 'All', 'Principal Only', 'Interest Only', 'Gave Only', 'Got Only'
  bool _includeSignature = true;
  bool _isGenerating = false;

  late Set<String> _selectedTxnIds;

  @override
  void initState() {
    super.initState();
    _selectedTxnIds = widget.transactions.map((t) => t.id).toSet();
  }

  @override
  void dispose() {
    _bizNameCtrl.dispose();
    _bizPhoneCtrl.dispose();
    _customTermsCtrl.dispose();
    super.dispose();
  }

  List<LedgerTransaction> _getFilteredTransactions() {
    return widget.transactions.where((t) {
      // 1. Check ID selection
      if (!_selectedTxnIds.contains(t.id)) return false;

      // 2. Check Type filter
      if (_txnTypeFilter == 'Principal Only' && t.type != TransactionType.principal) return false;
      if (_txnTypeFilter == 'Interest Only' && t.type != TransactionType.interest) return false;
      if (_txnTypeFilter == 'Gave Only' && t.direction != TxnDirection.gave) return false;
      if (_txnTypeFilter == 'Got Only' && t.direction != TxnDirection.got) return false;

      // 3. Check Date filter
      final now = DateTime.now();
      if (_dateFilter == 'This Month') {
        if (t.date.year != now.year || t.date.month != now.month) return false;
      } else if (_dateFilter == 'Last 30 Days') {
        if (now.difference(t.date).inDays > 30) return false;
      } else if (_dateFilter == 'Custom' && _customDateRange != null) {
        if (t.date.isBefore(_customDateRange!.start) || t.date.isAfter(_customDateRange!.end.add(const Duration(days: 1)))) {
          return false;
        }
      }

      return true;
    }).toList();
  }

  Future<void> _generateAndSharePdf() async {
    final filteredTxns = _getFilteredTransactions();
    if (filteredTxns.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('No transactions match the selected filter.')),
      );
      return;
    }

    setState(() => _isGenerating = true);

    try {
      final doc = pw.Document();
      final bizName = _bizNameCtrl.text.trim().isEmpty ? 'Money Manage' : _bizNameCtrl.text.trim();
      final bizPhone = _bizPhoneCtrl.text.trim();
      final customTerms = _customTermsCtrl.text.trim();

      // Chronological order for running balance table
      final chronological = filteredTxns.reversed.toList();

      double runningNet = widget.contact.openingBalance;
      double totalGave = 0;
      double totalGot = 0;

      final isBank = widget.contact.mode == ContactMode.bank;

      final tableHeaders = isBank
          ? ['Date', 'Type', 'Note', 'Withdraw (-)', 'Deposit (+)', 'Balance']
          : ['Date', 'Type', 'Note', 'Gave (Dr)', 'Got (Cr)', 'Balance'];

      final tableData = chronological.map((t) {
        final double change;
        if (t.type == TransactionType.interest) {
          change = (t.direction == TxnDirection.got ? t.amount : -t.amount);
        } else {
          change = isBank ? (t.direction == TxnDirection.got ? t.amount : -t.amount) : t.signedAmount;
        }

        runningNet += change;

        if (t.direction == TxnDirection.gave) {
          totalGave += t.amount;
        } else {
          totalGot += t.amount;
        }

        return [
          _pdfDateFmt.format(t.date),
          t.type == TransactionType.interest ? 'INT' : 'PRIN',
          t.note ?? '-',
          t.direction == TxnDirection.gave ? t.amount.toStringAsFixed(2) : '-',
          t.direction == TxnDirection.got ? t.amount.toStringAsFixed(2) : '-',
          runningNet.toStringAsFixed(2),
        ];
      }).toList();

      final statusText = runningNet == 0
          ? 'SETTLED'
          : (runningNet > 0 ? 'RECEIVABLE' : 'PAYABLE');
      final statusColor = runningNet == 0
          ? PdfColors.green700
          : (runningNet > 0 ? PdfColors.red700 : PdfColors.green700);

      doc.addPage(
        pw.MultiPage(
          pageFormat: PdfPageFormat.a4,
          header: (context) => pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              pw.Row(
                mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                children: [
                  pw.Column(
                    crossAxisAlignment: pw.CrossAxisAlignment.start,
                    children: [
                      pw.Text(bizName, style: pw.TextStyle(fontSize: 22, fontWeight: pw.FontWeight.bold, color: PdfColors.teal800)),
                      if (bizPhone.isNotEmpty)
                        pw.Text('Phone/WhatsApp: $bizPhone', style: const pw.TextStyle(fontSize: 10, color: PdfColors.grey700)),
                      pw.Text('Statement Date: ${DateFormat("dd MMM yyyy").format(DateTime.now())}', style: const pw.TextStyle(fontSize: 10, color: PdfColors.grey700)),
                    ],
                  ),
                  pw.Container(
                    padding: const pw.EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                    decoration: pw.BoxDecoration(
                      border: pw.Border.all(color: statusColor, width: 2),
                      borderRadius: pw.BorderRadius.circular(6),
                    ),
                    child: pw.Text(
                      statusText,
                      style: pw.TextStyle(fontSize: 12, fontWeight: pw.FontWeight.bold, color: statusColor),
                    ),
                  ),
                ],
              ),
              pw.SizedBox(height: 10),
              pw.Divider(color: PdfColors.teal800),
              pw.SizedBox(height: 6),
              pw.Row(
                mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                children: [
                  pw.Text('Customer / Account: ${widget.contact.name}', style: pw.TextStyle(fontSize: 12, fontWeight: pw.FontWeight.bold)),
                  pw.Text('Contact Phone: ${widget.contact.phone}', style: const pw.TextStyle(fontSize: 11)),
                ],
              ),
              pw.SizedBox(height: 6),
            ],
          ),
          build: (context) => [
            pw.SizedBox(height: 10),
            pw.Row(
              mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
              children: [
                pw.Text('Opening Balance: Rs. ${widget.contact.openingBalance.toStringAsFixed(2)}', style: const pw.TextStyle(fontSize: 11)),
                pw.Text('Filtered Records: ${chronological.length} Transactions', style: const pw.TextStyle(fontSize: 11, color: PdfColors.grey700)),
              ],
            ),
            pw.SizedBox(height: 8),
            pw.TableHelper.fromTextArray(
              headerStyle: pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 10, color: PdfColors.white),
              cellStyle: const pw.TextStyle(fontSize: 9),
              headers: tableHeaders,
              data: tableData,
              cellAlignment: pw.Alignment.centerLeft,
              headerDecoration: const pw.BoxDecoration(color: PdfColors.teal800),
            ),
            pw.SizedBox(height: 16),
            pw.Row(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                pw.Expanded(
                  child: customTerms.isNotEmpty
                      ? pw.Container(
                          padding: const pw.EdgeInsets.all(8),
                          decoration: pw.BoxDecoration(
                            border: pw.Border.all(color: PdfColors.grey400),
                            borderRadius: pw.BorderRadius.circular(6),
                          ),
                          child: pw.Column(
                            crossAxisAlignment: pw.CrossAxisAlignment.start,
                            children: [
                              pw.Text('Notes & Terms:', style: pw.TextStyle(fontSize: 10, fontWeight: pw.FontWeight.bold)),
                              pw.SizedBox(height: 4),
                              pw.Text(customTerms, style: const pw.TextStyle(fontSize: 9, color: PdfColors.grey700)),
                            ],
                          ),
                        )
                      : pw.SizedBox(),
                ),
                pw.SizedBox(width: 16),
                pw.Container(
                  width: 200,
                  padding: const pw.EdgeInsets.all(10),
                  decoration: const pw.BoxDecoration(color: PdfColors.grey100),
                  child: pw.Column(
                    children: [
                      _summaryRow('Total Gave (Dr):', totalGave),
                      _summaryRow('Total Got (Cr):', totalGot),
                      pw.Divider(color: PdfColors.grey),
                      _summaryRow('NET BALANCE:', runningNet, bold: true, fontSize: 12),
                    ],
                  ),
                ),
              ],
            ),
            if (_includeSignature) ...[
              pw.SizedBox(height: 30),
              pw.Row(
                mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                children: [
                  pw.Column(
                    crossAxisAlignment: pw.CrossAxisAlignment.start,
                    children: [
                      pw.Container(width: 120, height: 1, color: PdfColors.grey600),
                      pw.SizedBox(height: 4),
                      pw.Text('Customer Signature', style: const pw.TextStyle(fontSize: 9, color: PdfColors.grey700)),
                    ],
                  ),
                  pw.Column(
                    crossAxisAlignment: pw.CrossAxisAlignment.end,
                    children: [
                      pw.Container(width: 120, height: 1, color: PdfColors.grey600),
                      pw.SizedBox(height: 4),
                      pw.Text('Authorized Signature', style: const pw.TextStyle(fontSize: 9, color: PdfColors.grey700)),
                    ],
                  ),
                ],
              ),
            ],
          ],
          footer: (context) => pw.Container(
            alignment: pw.Alignment.centerRight,
            margin: const pw.EdgeInsets.only(top: 10),
            child: pw.Text('Page ${context.pageNumber} of ${context.pagesCount} | Generated via Money Manage App',
                style: const pw.TextStyle(fontSize: 8, color: PdfColors.grey)),
          ),
        ),
      );

      final dir = await getTemporaryDirectory();
      final file = File('${dir.path}/advance_statement_${widget.contact.id}.pdf');
      await file.writeAsBytes(await doc.save());

      if (mounted) {
        Navigator.pop(context);
        await ReceiptService.shareReceipt(
          file,
          text: 'Statement for ${widget.contact.name} (${_getFilteredTransactions().length} Transactions)',
          phone: widget.contact.phone,
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to generate PDF: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _isGenerating = false);
    }
  }

  pw.Widget _summaryRow(String label, double value, {bool bold = false, double fontSize = 10}) {
    return pw.Padding(
      padding: const pw.EdgeInsets.symmetric(vertical: 2),
      child: pw.Row(
        mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
        children: [
          pw.Text(label, style: pw.TextStyle(fontSize: fontSize, fontWeight: bold ? pw.FontWeight.bold : pw.FontWeight.normal)),
          pw.Text('Rs. ${value.abs().toStringAsFixed(2)}',
              style: pw.TextStyle(fontSize: fontSize, fontWeight: bold ? pw.FontWeight.bold : pw.FontWeight.normal)),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final filteredCount = _getFilteredTransactions().length;

    return Container(
      decoration: BoxDecoration(
        color: isDark ? Colors.grey.shade900 : Colors.white,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
      ),
      padding: EdgeInsets.only(
        top: 12,
        left: 20,
        right: 20,
        bottom: MediaQuery.of(context).viewInsets.bottom + 20,
      ),
      child: SafeArea(
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Handle Bar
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
              const SizedBox(height: 14),

              // Title
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Row(
                    children: [
                      Icon(Icons.picture_as_pdf, color: AppColors.primary),
                      SizedBox(width: 8),
                      Text('Advance PDF Export Options', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 17)),
                    ],
                  ),
                  IconButton(
                    icon: const Icon(Icons.close),
                    onPressed: () => Navigator.pop(context),
                  ),
                ],
              ),
              const SizedBox(height: 16),

              // Date Range Filter Section
              _buildSectionTitle('1. Date Range Filter'),
              const SizedBox(height: 8),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: ['All Time', 'This Month', 'Last 30 Days', 'Custom'].map((filter) {
                    final isSel = _dateFilter == filter;
                    return Padding(
                      padding: const EdgeInsets.only(right: 6),
                      child: ChoiceChip(
                        label: Text(filter),
                        selected: isSel,
                        selectedColor: AppColors.primary.withValues(alpha: 0.15),
                        labelStyle: TextStyle(
                          color: isSel ? AppColors.primary : Colors.grey.shade700,
                          fontWeight: isSel ? FontWeight.bold : FontWeight.normal,
                        ),
                        onSelected: (selected) async {
                          if (selected) {
                            if (filter == 'Custom') {
                              final range = await showDateRangePicker(
                                context: context,
                                firstDate: DateTime(2000),
                                lastDate: DateTime(2100),
                              );
                              if (range != null) {
                                setState(() {
                                  _dateFilter = filter;
                                  _customDateRange = range;
                                });
                              }
                            } else {
                              setState(() => _dateFilter = filter);
                            }
                          }
                        },
                      ),
                    );
                  }).toList(),
                ),
              ),
              if (_dateFilter == 'Custom' && _customDateRange != null)
                Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Text(
                    'Range: ${_dateFmt.format(_customDateRange!.start)} - ${_dateFmt.format(_customDateRange!.end)}',
                    style: const TextStyle(fontSize: 12, color: AppColors.primary, fontWeight: FontWeight.bold),
                  ),
                ),
              const SizedBox(height: 16),

              // Transaction Type Filter Section
              _buildSectionTitle('2. Transaction Type Filter'),
              const SizedBox(height: 8),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: ['All', 'Principal Only', 'Interest Only', 'Gave Only', 'Got Only'].map((t) {
                    final isSel = _txnTypeFilter == t;
                    return Padding(
                      padding: const EdgeInsets.only(right: 6),
                      child: ChoiceChip(
                        label: Text(t),
                        selected: isSel,
                        selectedColor: AppColors.primary.withValues(alpha: 0.15),
                        labelStyle: TextStyle(
                          color: isSel ? AppColors.primary : Colors.grey.shade700,
                          fontWeight: isSel ? FontWeight.bold : FontWeight.normal,
                        ),
                        onSelected: (selected) {
                          if (selected) setState(() => _txnTypeFilter = t);
                        },
                      ),
                    );
                  }).toList(),
                ),
              ),
              const SizedBox(height: 16),

              // Business Branding Section
              _buildSectionTitle('3. Business Header & Branding'),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _bizNameCtrl,
                      decoration: const InputDecoration(
                        labelText: 'Business Name',
                        border: OutlineInputBorder(),
                        isDense: true,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: TextField(
                      controller: _bizPhoneCtrl,
                      decoration: const InputDecoration(
                        labelText: 'Business Phone / WA',
                        border: OutlineInputBorder(),
                        isDense: true,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              TextField(
                controller: _customTermsCtrl,
                decoration: const InputDecoration(
                  labelText: 'Custom Terms / Footer Note',
                  border: OutlineInputBorder(),
                  isDense: true,
                ),
              ),
              const SizedBox(height: 10),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Include Authorized Signature Lines', style: TextStyle(fontSize: 13)),
                value: _includeSignature,
                onChanged: (val) => setState(() => _includeSignature = val),
              ),
              const SizedBox(height: 12),

              // Selective Transactions Toggle Accordion
              ExpansionTile(
                tilePadding: EdgeInsets.zero,
                title: Text(
                  'Select Specific Transactions ($filteredCount Included)',
                  style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: AppColors.primary),
                ),
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      TextButton(
                        onPressed: () {
                          setState(() {
                            _selectedTxnIds = widget.transactions.map((t) => t.id).toSet();
                          });
                        },
                        child: const Text('Select All'),
                      ),
                      TextButton(
                        onPressed: () {
                          setState(() {
                            _selectedTxnIds.clear();
                          });
                        },
                        child: const Text('Deselect All', style: TextStyle(color: Colors.red)),
                      ),
                    ],
                  ),
                  Container(
                    constraints: const BoxConstraints(maxHeight: 180),
                    child: ListView.builder(
                      shrinkWrap: true,
                      itemCount: widget.transactions.length,
                      itemBuilder: (ctx, idx) {
                        final t = widget.transactions[idx];
                        final isSel = _selectedTxnIds.contains(t.id);
                        return CheckboxListTile(
                          dense: true,
                          title: Text('${t.direction == TxnDirection.gave ? "Gave" : "Got"}: Rs. ${t.amount} (${_dateFmt.format(t.date)})'),
                          subtitle: Text(t.note ?? 'No note', style: const TextStyle(fontSize: 11)),
                          value: isSel,
                          onChanged: (val) {
                            setState(() {
                              if (val == true) {
                                _selectedTxnIds.add(t.id);
                              } else {
                                _selectedTxnIds.remove(t.id);
                              }
                            });
                          },
                        );
                      },
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 20),

              // Confirm Export Button
              SizedBox(
                width: double.infinity,
                height: 50,
                child: FilledButton.icon(
                  style: FilledButton.styleFrom(
                    backgroundColor: AppColors.primary,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                  ),
                  onPressed: _isGenerating ? null : _generateAndSharePdf,
                  icon: const Icon(Icons.share),
                  label: _isGenerating
                      ? const CircularProgressIndicator(color: Colors.white)
                      : Text('Generate & Share PDF ($filteredCount Items)', style: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold)),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildSectionTitle(String title) {
    return Text(
      title,
      style: const TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: AppColors.primary),
    );
  }
}
