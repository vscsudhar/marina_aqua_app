import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';

import '../../../../models/dealer_ledger_report_models.dart';
import '../../../common/amount_display_formatter.dart';
import '../../../common/app_colors.dart';
import 'others_entry_dialog.dart';

class OthersCellDetailsDialog extends StatefulWidget {
  final DateTime date;
  final LedgerDayOthersEntry entry;
  final bool showDecimals;
  final Future<bool> Function(Map<String, dynamic> payload) onSave;
  final Future<bool> Function(int id, Map<String, dynamic> payload) onUpdate;
  final Future<bool> Function(int id) onDelete;

  const OthersCellDetailsDialog({
    super.key,
    required this.date,
    required this.entry,
    this.showDecimals = false,
    required this.onSave,
    required this.onUpdate,
    required this.onDelete,
  });

  static Future<void> show(
    BuildContext context, {
    required DateTime date,
    required LedgerDayOthersEntry entry,
    bool showDecimals = false,
    required Future<bool> Function(Map<String, dynamic> payload) onSave,
    required Future<bool> Function(int id, Map<String, dynamic> payload)
        onUpdate,
    required Future<bool> Function(int id) onDelete,
  }) {
    return showDialog(
      context: context,
      barrierDismissible: true,
      builder: (ctx) => OthersCellDetailsDialog(
        date: date,
        entry: entry,
        showDecimals: showDecimals,
        onSave: onSave,
        onUpdate: onUpdate,
        onDelete: onDelete,
      ),
    );
  }

  @override
  State<OthersCellDetailsDialog> createState() =>
      _OthersCellDetailsDialogState();
}

class _OthersCellDetailsDialogState extends State<OthersCellDetailsDialog> {
  late final NumberFormat _currency =
      LedgerAmountFormat(showDecimals: widget.showDecimals);
  late List<LedgerOtherEntryItem> _entries;
  int? _deletingId;

  @override
  void initState() {
    super.initState();
    if (widget.entry.entries.isNotEmpty) {
      _entries = List<LedgerOtherEntryItem>.from(widget.entry.entries);
    } else if (widget.entry.id != null) {
      _entries = [
        LedgerOtherEntryItem(
          id: widget.entry.id!,
          transactionDate: DateFormat('yyyy-MM-dd').format(widget.date),
          caneQty: widget.entry.caneQty,
          fillingAmount: widget.entry.fillingAmount,
          paymentsReceived: widget.entry.paymentsReceived,
          notes: widget.entry.notes,
        ),
      ];
    } else {
      _entries = [];
    }
  }

  int get _totalCanes => _entries.fold(0, (s, e) => s + e.caneQty);
  double get _totalFilling => _entries.fold(0.0, (s, e) => s + e.fillingAmount);
  double get _totalPayments =>
      _entries.fold(0.0, (s, e) => s + e.paymentsReceived);

  String _formatTime(String? iso) {
    if (iso == null || iso.isEmpty) return '';
    final dt = DateTime.tryParse(iso)?.toLocal();
    if (dt == null) return '';
    return DateFormat('hh:mm a').format(dt);
  }

  Future<void> _handleAddNew() async {
    final created = await showDialog<bool>(
      context: context,
      builder: (_) => OthersEntryDialog(
        initialDate: widget.date,
        onSave: widget.onSave,
      ),
    );

    if (created == true && mounted) {
      Navigator.of(context).pop();
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('New Other Entries (Retail) record added.'),
          backgroundColor: AppColors.success,
        ),
      );
    }
  }

  Future<void> _handleEdit(LedgerOtherEntryItem item) async {
    final itemDate = DateTime.tryParse(item.transactionDate) ?? widget.date;
    final updated = await showDialog<bool>(
      context: context,
      builder: (_) => OthersEntryDialog(
        initialDate: itemDate,
        initialCaneQty: item.caneQty,
        initialFilling: item.fillingAmount,
        initialPayments: item.paymentsReceived,
        initialNotes: item.notes,
        onSave: (payload) => widget.onUpdate(item.id, payload),
      ),
    );

    if (updated == true && mounted) {
      Navigator.of(context).pop();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Retail entry #OTH-${item.id} updated successfully.'),
          backgroundColor: AppColors.success,
        ),
      );
    }
  }

  Future<void> _handleDelete(LedgerOtherEntryItem item) async {
    final formattedDate = DateFormat('dd MMM yyyy').format(widget.date);

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete Retail Entry'),
        content: Text(
          'Are you sure you want to delete Retail entry #OTH-${item.id} (${_currency.format(item.fillingAmount)}) on $formattedDate?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: AppColors.error),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Delete', style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );

    if (confirmed != true || !mounted) return;

    setState(() => _deletingId = item.id);
    final success = await widget.onDelete(item.id);
    if (!mounted) return;
    setState(() => _deletingId = null);

    if (success) {
      setState(() {
        _entries.removeWhere((e) => e.id == item.id);
      });
      if (_entries.isEmpty) {
        Navigator.of(context).pop();
      }
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Retail entry #OTH-${item.id} deleted successfully.'),
          backgroundColor: AppColors.success,
        ),
      );
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Failed to delete Retail entry.'),
          backgroundColor: AppColors.error,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.of(context).size;
    final formattedDate = DateFormat('dd MMMM yyyy').format(widget.date);

    return Dialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      backgroundColor: Colors.white,
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: 680,
          maxHeight: size.height * 0.85,
        ),
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Header
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: AppColors.primary.withValues(alpha: 0.1),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: const Icon(Icons.storefront_rounded,
                            color: AppColors.primary, size: 24),
                      ),
                      const SizedBox(width: 14),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Others (Retail / Counter)',
                            style: GoogleFonts.outfit(
                              fontSize: 18,
                              fontWeight: FontWeight.bold,
                              color: AppColors.textPrimary,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            '${_entries.length} ${_entries.length == 1 ? 'Entry' : 'Entries'}  •  $formattedDate',
                            style: GoogleFonts.inter(
                              fontSize: 12,
                              color: AppColors.textSecondary,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      ElevatedButton.icon(
                        onPressed: _handleAddNew,
                        icon: const Icon(Icons.add, size: 16),
                        label: const Text('Add Entry'),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppColors.primary,
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(
                              horizontal: 12, vertical: 8),
                          shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(8)),
                        ),
                      ),
                      const SizedBox(width: 8),
                      IconButton(
                        icon: const Icon(Icons.close_rounded),
                        onPressed: () => Navigator.of(context).pop(),
                      ),
                    ],
                  ),
                ],
              ),
              const SizedBox(height: 16),

              // Daily Total KPI Header Bar
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                decoration: BoxDecoration(
                  color: const Color(0xFFF8FAFC),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: AppColors.border),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceAround,
                  children: [
                    _kpiItem(
                        'Cane Count', '$_totalCanes cans', AppColors.primary),
                    _divider(),
                    _kpiItem('Filling Amount', _currency.format(_totalFilling),
                        const Color(0xFF3730A3)),
                    _divider(),
                    _kpiItem(
                        'Payments Received',
                        _currency.format(_totalPayments),
                        const Color(0xFF15803D)),
                  ],
                ),
              ),
              const SizedBox(height: 16),

              // Individual Entries List
              Expanded(
                child: _entries.isEmpty
                    ? Center(
                        child: Text(
                          'No Retail entries recorded on $formattedDate.',
                          style: GoogleFonts.inter(
                              color: AppColors.textSecondary, fontSize: 13),
                        ),
                      )
                    : ListView.separated(
                        itemCount: _entries.length,
                        separatorBuilder: (_, __) => const SizedBox(height: 12),
                        itemBuilder: (context, idx) {
                          final item = _entries[idx];
                          final timeLabel = _formatTime(item.createdAt);
                          final isDeletingThis = _deletingId == item.id;

                          return Container(
                            padding: const EdgeInsets.all(14),
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(color: AppColors.border),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  mainAxisAlignment:
                                      MainAxisAlignment.spaceBetween,
                                  children: [
                                    Row(
                                      children: [
                                        Container(
                                          padding: const EdgeInsets.symmetric(
                                              horizontal: 8, vertical: 3),
                                          decoration: BoxDecoration(
                                            color: AppColors.primary
                                                .withValues(alpha: 0.1),
                                            borderRadius:
                                                BorderRadius.circular(6),
                                          ),
                                          child: Text(
                                            'Retail Entry',
                                            style: GoogleFonts.inter(
                                              fontSize: 11,
                                              fontWeight: FontWeight.bold,
                                              color: AppColors.primary,
                                            ),
                                          ),
                                        ),
                                        const SizedBox(width: 8),
                                        Text(
                                          '#OTH-${item.id}${timeLabel.isNotEmpty ? ' • $timeLabel' : ''}',
                                          style: GoogleFonts.outfit(
                                            fontSize: 14,
                                            fontWeight: FontWeight.bold,
                                            color: AppColors.textPrimary,
                                          ),
                                        ),
                                      ],
                                    ),
                                    Text(
                                      _currency.format(item.fillingAmount),
                                      style: GoogleFonts.outfit(
                                        fontSize: 15,
                                        fontWeight: FontWeight.bold,
                                        color: AppColors.textPrimary,
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 8),
                                Wrap(
                                  spacing: 8,
                                  runSpacing: 6,
                                  children: [
                                    _detailChip('Qty: ${item.caneQty} cans'),
                                    _detailChip(
                                        'Paid: ${_currency.format(item.paymentsReceived)}'),
                                    _detailChip(
                                        'Mode: ${item.paymentsReceived > 0 ? 'Cash' : 'None'}'),
                                  ],
                                ),
                                if (item.notes != null &&
                                    item.notes!.trim().isNotEmpty) ...[
                                  const SizedBox(height: 6),
                                  Text(
                                    'Notes: ${item.notes}',
                                    style: GoogleFonts.inter(
                                      fontSize: 11.5,
                                      fontStyle: FontStyle.italic,
                                      color: AppColors.textSecondary,
                                    ),
                                  ),
                                ],
                                const Divider(height: 12),
                                Row(
                                  mainAxisAlignment: MainAxisAlignment.end,
                                  children: [
                                    TextButton.icon(
                                      onPressed: isDeletingThis
                                          ? null
                                          : () => _handleEdit(item),
                                      icon: const Icon(Icons.edit_outlined,
                                          size: 15),
                                      label: const Text('Edit'),
                                      style: TextButton.styleFrom(
                                        foregroundColor: AppColors.primary,
                                        padding: const EdgeInsets.symmetric(
                                            horizontal: 10, vertical: 6),
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    TextButton.icon(
                                      onPressed: isDeletingThis
                                          ? null
                                          : () => _handleDelete(item),
                                      icon: isDeletingThis
                                          ? const SizedBox(
                                              width: 14,
                                              height: 14,
                                              child: CircularProgressIndicator(
                                                  strokeWidth: 2),
                                            )
                                          : const Icon(Icons.delete_outline,
                                              size: 15),
                                      label: const Text('Delete'),
                                      style: TextButton.styleFrom(
                                        foregroundColor: AppColors.error,
                                        padding: const EdgeInsets.symmetric(
                                            horizontal: 10, vertical: 6),
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          );
                        },
                      ),
              ),
              const SizedBox(height: 12),
              Align(
                alignment: Alignment.centerRight,
                child: OutlinedButton(
                  onPressed: () => Navigator.of(context).pop(),
                  child: const Text('Close'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _detailChip(String text) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: const Color(0xFFF1F5F9),
        borderRadius: BorderRadius.circular(4),
      ),
      child: Text(
        text,
        style: GoogleFonts.inter(fontSize: 11, color: AppColors.textPrimary),
      ),
    );
  }

  Widget _kpiItem(String title, String value, Color color) {
    return Column(
      children: [
        Text(title,
            style: GoogleFonts.inter(
                fontSize: 11, color: AppColors.textSecondary)),
        const SizedBox(height: 2),
        Text(value,
            style: GoogleFonts.outfit(
                fontSize: 14, fontWeight: FontWeight.bold, color: color)),
      ],
    );
  }

  Widget _divider() {
    return Container(height: 24, width: 1, color: AppColors.border);
  }
}
