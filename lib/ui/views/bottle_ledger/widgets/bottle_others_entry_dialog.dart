import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';
import '../../../../app/app.locator.dart';
import '../../../../models/bottle_ledger_models.dart';
import '../../../../services/bottle_ledger_service.dart';
import '../../../../services/subscription_guard.dart';
import '../../../common/app_colors.dart';

class _SelectedBottleItem {
  final int productId;
  final String productName;
  final String productSku;
  int quantity;
  double amount;
  final TextEditingController qtyController;
  final TextEditingController amountController;

  _SelectedBottleItem({
    required this.productId,
    required this.productName,
    this.productSku = '',
    required this.quantity,
    required this.amount,
  })  : qtyController = TextEditingController(text: quantity.toString()),
        amountController =
            TextEditingController(text: amount.toStringAsFixed(2));

  double get lineTotal => quantity * amount;

  void dispose() {
    qtyController.dispose();
    amountController.dispose();
  }
}

class BottleOthersEntryDialog extends StatefulWidget {
  final DateTime? initialDate;
  final BottleOtherEntryModel? existingEntry;
  final VoidCallback onSaved;

  const BottleOthersEntryDialog({
    super.key,
    this.initialDate,
    this.existingEntry,
    required this.onSaved,
  });

  @override
  State<BottleOthersEntryDialog> createState() =>
      _BottleOthersEntryDialogState();
}

class _BottleOthersEntryDialogState extends State<BottleOthersEntryDialog> {
  final _formKey = GlobalKey<FormState>();
  final BottleLedgerService _ledgerService =
      locator.isRegistered<BottleLedgerService>()
          ? locator<BottleLedgerService>()
          : BottleLedgerService();

  late DateTime _selectedDate;
  List<BottleOtherProductModel> _products = [];
  final List<_SelectedBottleItem> _selectedItems = [];
  bool _isLoadingData = true;
  bool _isSubmitting = false;
  String? _errorMessage;
  String _searchQuery = '';

  late final TextEditingController _notesController;
  final TextEditingController _searchController = TextEditingController();

  final NumberFormat _currencyFormat =
      NumberFormat.currency(locale: 'en_IN', symbol: '₹', decimalDigits: 2);

  int get _totalQuantity =>
      _selectedItems.fold<int>(0, (sum, item) => sum + item.quantity);

  double get _grandTotalAmount =>
      _selectedItems.fold<double>(0.0, (sum, item) => sum + item.lineTotal);

  @override
  void initState() {
    super.initState();
    _selectedDate = widget.initialDate ?? DateTime.now();
    _notesController =
        TextEditingController(text: widget.existingEntry?.notes ?? '');

    if (widget.existingEntry != null) {
      try {
        _selectedDate = DateTime.parse(widget.existingEntry!.date);
      } catch (_) {}
    }

    _loadInitialData();
  }

  @override
  void dispose() {
    _notesController.dispose();
    _searchController.dispose();
    for (final item in _selectedItems) {
      item.dispose();
    }
    super.dispose();
  }

  Future<void> _loadInitialData() async {
    setState(() {
      _isLoadingData = true;
      _errorMessage = null;
    });

    try {
      final productsFuture = _ledgerService.getWithoutRefillProducts();
      final entryFuture = widget.existingEntry != null
          ? _ledgerService
              .getOtherEntry(widget.existingEntry!.id)
              .catchError((_) => widget.existingEntry!)
          : Future<BottleOtherEntryModel?>.value(null);

      final products = await productsFuture;
      final fullEntry = await entryFuture;

      if (!mounted) return;

      for (final old in _selectedItems) {
        old.dispose();
      }
      _selectedItems.clear();

      if (fullEntry != null) {
        try {
          _selectedDate = DateTime.parse(fullEntry.date);
        } catch (_) {}
        _notesController.text = fullEntry.notes;

        for (final item in fullEntry.items) {
          if (_selectedItems.any((s) => s.productId == item.productId)) {
            continue;
          }
          _selectedItems.add(
            _SelectedBottleItem(
              productId: item.productId,
              productName: item.productName,
              productSku: item.productSku,
              quantity: item.quantity > 0 ? item.quantity : 1,
              amount: item.amount,
            ),
          );
        }
      }

      setState(() {
        _products = products;
        _isLoadingData = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _isLoadingData = false;
        _errorMessage = 'Failed to load products: $e';
      });
    }
  }

  void _addOrIncrementProduct(BottleOtherProductModel product) {
    final existingIdx =
        _selectedItems.indexWhere((item) => item.productId == product.id);
    setState(() {
      _errorMessage = null;
      if (existingIdx >= 0) {
        final existing = _selectedItems[existingIdx];
        existing.quantity += 1;
        existing.qtyController.text = existing.quantity.toString();
      } else {
        _selectedItems.add(
          _SelectedBottleItem(
            productId: product.id,
            productName: product.name,
            productSku: product.sku ?? '',
            quantity: 1,
            amount: product.defaultPrice,
          ),
        );
      }
    });
  }

  void _updateItemQuantity(_SelectedBottleItem item, int newQty) {
    if (newQty < 1) return;
    setState(() {
      item.quantity = newQty;
      if (item.qtyController.text != newQty.toString()) {
        item.qtyController.text = newQty.toString();
      }
    });
  }

  void _removeSelectedItem(int index) {
    setState(() {
      final removed = _selectedItems.removeAt(index);
      removed.dispose();
    });
  }

  Future<void> _selectDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _selectedDate,
      firstDate: DateTime(2020),
      lastDate: DateTime(2035),
      builder: (context, child) {
        return Theme(
          data: Theme.of(context).copyWith(
            colorScheme: const ColorScheme.light(
              primary: AppColors.primary,
              onPrimary: Colors.white,
              onSurface: AppColors.textPrimary,
            ),
          ),
          child: child!,
        );
      },
    );

    if (picked != null) {
      setState(() => _selectedDate = picked);
    }
  }

  Future<void> _handleSubmit() async {
    if (!SubscriptionGuard.checkAccess(context)) return;
    if (_selectedItems.isEmpty) {
      setState(() {
        _errorMessage = 'Please select at least one bottle product.';
      });
      return;
    }

    for (final item in _selectedItems) {
      final parsedQty = int.tryParse(item.qtyController.text.trim()) ?? 0;
      final parsedAmt = double.tryParse(item.amountController.text.trim());
      if (parsedQty <= 0) {
        setState(() {
          _errorMessage =
              'Quantity for ${item.productName} must be greater than zero.';
        });
        return;
      }
      if (parsedAmt == null || parsedAmt < 0) {
        setState(() {
          _errorMessage =
              'Enter a valid non-negative price for ${item.productName}.';
        });
        return;
      }
      item.quantity = parsedQty;
      item.amount = parsedAmt;
    }

    if (!_formKey.currentState!.validate()) return;

    final dateStr = DateFormat('yyyy-MM-dd').format(_selectedDate);
    final notes = _notesController.text.trim();

    setState(() {
      _isSubmitting = true;
      _errorMessage = null;
    });

    try {
      final payload = {
        'entry_date': dateStr,
        'notes': notes.isNotEmpty ? notes : null,
        'items': _selectedItems
            .map((item) => {
                  'product_id': item.productId,
                  'quantity': item.quantity,
                  'amount': item.amount,
                })
            .toList(),
      };

      if (widget.existingEntry != null) {
        await _ledgerService.updateOtherEntry(
            widget.existingEntry!.id, payload);
      } else {
        await _ledgerService.createOtherEntry(payload);
      }

      widget.onSaved();
      if (mounted) {
        Navigator.of(context).pop(true);
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _isSubmitting = false;
          _errorMessage = 'Failed to save entry: $e';
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final isEditing = widget.existingEntry != null;
    final filteredProducts = _searchQuery.trim().isEmpty
        ? _products
        : _products
            .where((p) =>
                p.name.toLowerCase().contains(_searchQuery.toLowerCase()) ||
                (p.sku ?? '')
                    .toLowerCase()
                    .contains(_searchQuery.toLowerCase()))
            .toList();

    return Dialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      backgroundColor: Colors.white,
      insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 20),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 680, maxHeight: 760),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Header
            Padding(
              padding: const EdgeInsets.fromLTRB(22, 18, 16, 12),
              child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(9),
                    decoration: BoxDecoration(
                      color: const Color(0xFF0F3460).withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: const Icon(
                      Icons.add_shopping_cart_rounded,
                      color: Color(0xFF0F3460),
                      size: 20,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          isEditing
                              ? 'Edit Others Bottle Entry'
                              : 'Add Others Bottle Entry',
                          style: GoogleFonts.outfit(
                            fontSize: 17,
                            fontWeight: FontWeight.bold,
                            color: AppColors.textPrimary,
                          ),
                        ),
                        Text(
                          'Select one or more bottle products under one transaction',
                          style: GoogleFonts.inter(
                            fontSize: 12,
                            color: AppColors.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    onPressed: _isSubmitting
                        ? null
                        : () => Navigator.of(context).pop(false),
                    icon: const Icon(Icons.close, size: 20),
                    color: AppColors.textSecondary,
                  ),
                ],
              ),
            ),
            const Divider(height: 1),

            // Body
            Flexible(
              child: _isLoadingData
                  ? const Padding(
                      padding: EdgeInsets.all(48),
                      child: Center(
                        child:
                            CircularProgressIndicator(color: Color(0xFF0F3460)),
                      ),
                    )
                  : SingleChildScrollView(
                      padding: const EdgeInsets.fromLTRB(22, 16, 22, 16),
                      child: Form(
                        key: _formKey,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            if (_errorMessage != null) ...[
                              Container(
                                padding: const EdgeInsets.all(10),
                                decoration: BoxDecoration(
                                  color: Colors.red.shade50,
                                  borderRadius: BorderRadius.circular(8),
                                  border:
                                      Border.all(color: Colors.red.shade200),
                                ),
                                child: Text(
                                  _errorMessage!,
                                  style: GoogleFonts.inter(
                                    color: Colors.red.shade700,
                                    fontSize: 12.5,
                                  ),
                                ),
                              ),
                              const SizedBox(height: 12),
                            ],

                            // Date Picker
                            Text(
                              'Entry Date *',
                              style: GoogleFonts.inter(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w600,
                                color: AppColors.textPrimary,
                              ),
                            ),
                            const SizedBox(height: 6),
                            InkWell(
                              onTap: _selectDate,
                              borderRadius: BorderRadius.circular(8),
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 12, vertical: 11),
                                decoration: BoxDecoration(
                                  border:
                                      Border.all(color: Colors.grey.shade300),
                                  borderRadius: BorderRadius.circular(8),
                                  color: Colors.grey.shade50,
                                ),
                                child: Row(
                                  children: [
                                    const Icon(Icons.calendar_today_rounded,
                                        size: 17, color: Color(0xFF0F3460)),
                                    const SizedBox(width: 10),
                                    Text(
                                      DateFormat('dd-MM-yyyy (EEE)')
                                          .format(_selectedDate),
                                      style: GoogleFonts.inter(
                                        fontSize: 13.5,
                                        fontWeight: FontWeight.w500,
                                        color: AppColors.textPrimary,
                                      ),
                                    ),
                                    const Spacer(),
                                    const Icon(Icons.arrow_drop_down,
                                        color: AppColors.textSecondary),
                                  ],
                                ),
                              ),
                            ),
                            const SizedBox(height: 16),

                            // Available Bottle Products Selection
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Text(
                                  'Available Bottle Products *',
                                  style: GoogleFonts.inter(
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w600,
                                    color: AppColors.textPrimary,
                                  ),
                                ),
                                Text(
                                  'Tap a product to add or +1',
                                  style: GoogleFonts.inter(
                                    fontSize: 11,
                                    color: AppColors.textSecondary,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 6),
                            TextField(
                              controller: _searchController,
                              onChanged: (val) =>
                                  setState(() => _searchQuery = val),
                              decoration: InputDecoration(
                                hintText: 'Search bottle products...',
                                prefixIcon: const Icon(Icons.search, size: 18),
                                isDense: true,
                                filled: true,
                                fillColor: Colors.grey.shade50,
                                contentPadding: const EdgeInsets.symmetric(
                                    horizontal: 12, vertical: 9),
                                border: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(8),
                                  borderSide:
                                      BorderSide(color: Colors.grey.shade300),
                                ),
                                enabledBorder: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(8),
                                  borderSide:
                                      BorderSide(color: Colors.grey.shade300),
                                ),
                              ),
                              style: GoogleFonts.inter(fontSize: 13),
                            ),
                            const SizedBox(height: 8),
                            if (filteredProducts.isEmpty)
                              Container(
                                padding: const EdgeInsets.all(14),
                                decoration: BoxDecoration(
                                  color: Colors.grey.shade50,
                                  borderRadius: BorderRadius.circular(8),
                                  border:
                                      Border.all(color: Colors.grey.shade200),
                                ),
                                child: Text(
                                  'No bottle products available.',
                                  textAlign: TextAlign.center,
                                  style: GoogleFonts.inter(
                                      fontSize: 12.5,
                                      color: AppColors.textSecondary),
                                ),
                              )
                            else
                              Wrap(
                                spacing: 8,
                                runSpacing: 8,
                                children: filteredProducts.map((p) {
                                  final selected = _selectedItems
                                      .where((s) => s.productId == p.id)
                                      .firstOrNull;
                                  final isSelected = selected != null;
                                  return InkWell(
                                    onTap: () => _addOrIncrementProduct(p),
                                    borderRadius: BorderRadius.circular(8),
                                    child: Container(
                                      padding: const EdgeInsets.symmetric(
                                          horizontal: 10, vertical: 7),
                                      decoration: BoxDecoration(
                                        color: isSelected
                                            ? const Color(0xFF0F3460)
                                                .withValues(alpha: 0.08)
                                            : Colors.white,
                                        borderRadius: BorderRadius.circular(8),
                                        border: Border.all(
                                          color: isSelected
                                              ? const Color(0xFF0F3460)
                                              : Colors.grey.shade300,
                                        ),
                                      ),
                                      child: Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          Icon(
                                            isSelected
                                                ? Icons.check_circle_rounded
                                                : Icons
                                                    .add_circle_outline_rounded,
                                            size: 16,
                                            color: isSelected
                                                ? const Color(0xFF0F3460)
                                                : AppColors.textSecondary,
                                          ),
                                          const SizedBox(width: 6),
                                          Text(
                                            p.name,
                                            style: GoogleFonts.inter(
                                              fontSize: 12.5,
                                              fontWeight: isSelected
                                                  ? FontWeight.w600
                                                  : FontWeight.w500,
                                              color: isSelected
                                                  ? const Color(0xFF0F3460)
                                                  : AppColors.textPrimary,
                                            ),
                                          ),
                                          if (p.defaultPrice > 0) ...[
                                            const SizedBox(width: 5),
                                            Text(
                                              '(${_currencyFormat.format(p.defaultPrice)})',
                                              style: GoogleFonts.inter(
                                                fontSize: 11,
                                                color: AppColors.textSecondary,
                                              ),
                                            ),
                                          ],
                                          if (isSelected) ...[
                                            const SizedBox(width: 6),
                                            Container(
                                              padding:
                                                  const EdgeInsets.symmetric(
                                                      horizontal: 6,
                                                      vertical: 1),
                                              decoration: BoxDecoration(
                                                color: const Color(0xFF0F3460),
                                                borderRadius:
                                                    BorderRadius.circular(10),
                                              ),
                                              child: Text(
                                                '${selected.quantity}',
                                                style: GoogleFonts.inter(
                                                  fontSize: 10.5,
                                                  fontWeight: FontWeight.bold,
                                                  color: Colors.white,
                                                ),
                                              ),
                                            ),
                                          ],
                                        ],
                                      ),
                                    ),
                                  );
                                }).toList(),
                              ),
                            const SizedBox(height: 18),

                            // Selected Products Summary Section
                            Container(
                              padding: const EdgeInsets.all(12),
                              decoration: BoxDecoration(
                                color: const Color(0xFFF8FAFC),
                                borderRadius: BorderRadius.circular(10),
                                border:
                                    Border.all(color: const Color(0xFFCBD5E1)),
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  Row(
                                    mainAxisAlignment:
                                        MainAxisAlignment.spaceBetween,
                                    children: [
                                      Text(
                                        'Selected Products (${_selectedItems.length})',
                                        style: GoogleFonts.outfit(
                                          fontSize: 13.5,
                                          fontWeight: FontWeight.bold,
                                          color: const Color(0xFF0F3460),
                                        ),
                                      ),
                                      Text(
                                        'Total Qty: $_totalQuantity',
                                        style: GoogleFonts.inter(
                                          fontSize: 12,
                                          fontWeight: FontWeight.w700,
                                          color: const Color(0xFF0F3460),
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 10),
                                  if (_selectedItems.isEmpty)
                                    Padding(
                                      padding: const EdgeInsets.symmetric(
                                          vertical: 16),
                                      child: Text(
                                        'No products selected yet. Tap products above to add them.',
                                        textAlign: TextAlign.center,
                                        style: GoogleFonts.inter(
                                          fontSize: 12.5,
                                          color: AppColors.textSecondary,
                                        ),
                                      ),
                                    )
                                  else
                                    ..._selectedItems
                                        .asMap()
                                        .entries
                                        .map((entry) {
                                      final idx = entry.key;
                                      final item = entry.value;
                                      return Container(
                                        margin:
                                            const EdgeInsets.only(bottom: 8),
                                        padding: const EdgeInsets.all(10),
                                        decoration: BoxDecoration(
                                          color: Colors.white,
                                          borderRadius:
                                              BorderRadius.circular(8),
                                          border: Border.all(
                                              color: Colors.grey.shade200),
                                        ),
                                        child: Wrap(
                                          spacing: 10,
                                          runSpacing: 8,
                                          crossAxisAlignment:
                                              WrapCrossAlignment.center,
                                          alignment: WrapAlignment.spaceBetween,
                                          children: [
                                            SizedBox(
                                              width: 170,
                                              child: Column(
                                                crossAxisAlignment:
                                                    CrossAxisAlignment.start,
                                                children: [
                                                  Text(
                                                    item.productName,
                                                    style: GoogleFonts.inter(
                                                      fontSize: 13,
                                                      fontWeight:
                                                          FontWeight.w600,
                                                      color:
                                                          AppColors.textPrimary,
                                                    ),
                                                  ),
                                                  if (item
                                                      .productSku.isNotEmpty)
                                                    Text(
                                                      item.productSku,
                                                      style: GoogleFonts.inter(
                                                        fontSize: 11,
                                                        color: AppColors
                                                            .textSecondary,
                                                      ),
                                                    ),
                                                ],
                                              ),
                                            ),

                                            // Quantity stepper + field
                                            Row(
                                              mainAxisSize: MainAxisSize.min,
                                              children: [
                                                IconButton(
                                                  icon: const Icon(
                                                      Icons
                                                          .remove_circle_outline,
                                                      size: 18),
                                                  visualDensity:
                                                      VisualDensity.compact,
                                                  onPressed: item.quantity > 1
                                                      ? () =>
                                                          _updateItemQuantity(
                                                              item,
                                                              item.quantity - 1)
                                                      : null,
                                                ),
                                                SizedBox(
                                                  width: 54,
                                                  child: TextField(
                                                    controller:
                                                        item.qtyController,
                                                    keyboardType:
                                                        TextInputType.number,
                                                    textAlign: TextAlign.center,
                                                    inputFormatters: [
                                                      FilteringTextInputFormatter
                                                          .digitsOnly,
                                                    ],
                                                    onChanged: (v) {
                                                      final q =
                                                          int.tryParse(v) ?? 0;
                                                      setState(() {
                                                        item.quantity = q;
                                                      });
                                                    },
                                                    decoration: InputDecoration(
                                                      isDense: true,
                                                      contentPadding:
                                                          const EdgeInsets
                                                              .symmetric(
                                                              horizontal: 6,
                                                              vertical: 6),
                                                      border:
                                                          OutlineInputBorder(
                                                        borderRadius:
                                                            BorderRadius
                                                                .circular(6),
                                                      ),
                                                    ),
                                                    style: GoogleFonts.inter(
                                                      fontSize: 13,
                                                      fontWeight:
                                                          FontWeight.bold,
                                                    ),
                                                  ),
                                                ),
                                                IconButton(
                                                  icon: const Icon(
                                                      Icons.add_circle_outline,
                                                      size: 18),
                                                  visualDensity:
                                                      VisualDensity.compact,
                                                  onPressed: () =>
                                                      _updateItemQuantity(item,
                                                          item.quantity + 1),
                                                ),
                                              ],
                                            ),

                                            // Unit Price field
                                            SizedBox(
                                              width: 92,
                                              child: TextField(
                                                controller:
                                                    item.amountController,
                                                keyboardType:
                                                    const TextInputType
                                                        .numberWithOptions(
                                                        decimal: true),
                                                onChanged: (v) {
                                                  final a =
                                                      double.tryParse(v) ?? 0.0;
                                                  setState(() {
                                                    item.amount = a;
                                                  });
                                                },
                                                decoration: InputDecoration(
                                                  prefixText: '₹',
                                                  labelText: 'Rate',
                                                  isDense: true,
                                                  contentPadding:
                                                      const EdgeInsets
                                                          .symmetric(
                                                          horizontal: 8,
                                                          vertical: 7),
                                                  border: OutlineInputBorder(
                                                    borderRadius:
                                                        BorderRadius.circular(
                                                            6),
                                                  ),
                                                ),
                                                style: GoogleFonts.inter(
                                                    fontSize: 12.5),
                                              ),
                                            ),

                                            // Line Total + Remove
                                            Row(
                                              mainAxisSize: MainAxisSize.min,
                                              children: [
                                                Text(
                                                  _currencyFormat
                                                      .format(item.lineTotal),
                                                  style: GoogleFonts.outfit(
                                                    fontSize: 13,
                                                    fontWeight: FontWeight.bold,
                                                    color:
                                                        const Color(0xFF0F3460),
                                                  ),
                                                ),
                                                const SizedBox(width: 4),
                                                IconButton(
                                                  icon: Icon(
                                                    Icons
                                                        .delete_outline_rounded,
                                                    color: Colors.red.shade700,
                                                    size: 18,
                                                  ),
                                                  tooltip: 'Remove Product',
                                                  visualDensity:
                                                      VisualDensity.compact,
                                                  onPressed: () =>
                                                      _removeSelectedItem(idx),
                                                ),
                                              ],
                                            ),
                                          ],
                                        ),
                                      );
                                    }),
                                ],
                              ),
                            ),
                            const SizedBox(height: 14),

                            // Notes Field
                            Text(
                              'Notes (Optional)',
                              style: GoogleFonts.inter(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w600,
                                color: AppColors.textPrimary,
                              ),
                            ),
                            const SizedBox(height: 6),
                            TextFormField(
                              controller: _notesController,
                              maxLines: 2,
                              decoration: InputDecoration(
                                hintText: 'Add any reference or remarks...',
                                filled: true,
                                fillColor: Colors.grey.shade50,
                                contentPadding: const EdgeInsets.symmetric(
                                    horizontal: 12, vertical: 10),
                                border: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(8),
                                  borderSide:
                                      BorderSide(color: Colors.grey.shade300),
                                ),
                                enabledBorder: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(8),
                                  borderSide:
                                      BorderSide(color: Colors.grey.shade300),
                                ),
                              ),
                            ),
                            const SizedBox(height: 14),

                            // Grand Total Banner
                            Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 14, vertical: 12),
                              decoration: BoxDecoration(
                                color: const Color(0xFF0F3460)
                                    .withValues(alpha: 0.06),
                                borderRadius: BorderRadius.circular(8),
                                border: Border.all(
                                    color: const Color(0xFF0F3460)
                                        .withValues(alpha: 0.15)),
                              ),
                              child: Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: [
                                  Text(
                                    'Grand Total ($_totalQuantity bottles):',
                                    style: GoogleFonts.inter(
                                      fontSize: 13,
                                      fontWeight: FontWeight.w600,
                                      color: const Color(0xFF0F3460),
                                    ),
                                  ),
                                  Text(
                                    _currencyFormat.format(_grandTotalAmount),
                                    style: GoogleFonts.outfit(
                                      fontSize: 18,
                                      fontWeight: FontWeight.bold,
                                      color: const Color(0xFF0F3460),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
            ),

            const Divider(height: 1),
            // Actions Footer
            Padding(
              padding: const EdgeInsets.fromLTRB(22, 12, 22, 16),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  TextButton(
                    onPressed: _isSubmitting
                        ? null
                        : () => Navigator.of(context).pop(false),
                    child: const Text('Cancel'),
                  ),
                  const SizedBox(width: 10),
                  ElevatedButton.icon(
                    onPressed: (_isSubmitting || _isLoadingData)
                        ? null
                        : _handleSubmit,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF0F3460),
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(
                          horizontal: 20, vertical: 12),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(8),
                      ),
                    ),
                    icon: _isSubmitting
                        ? const SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(
                                strokeWidth: 2, color: Colors.white),
                          )
                        : const Icon(Icons.check_rounded, size: 18),
                    label: Text(
                      isEditing ? 'Update Entry' : 'Save Entry',
                      style: GoogleFonts.inter(
                          fontWeight: FontWeight.w600, fontSize: 13.5),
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
