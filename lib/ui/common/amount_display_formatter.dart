import 'package:intl/intl.dart';

/// Centralized monetary display formatter for Dealer Ledger & Bottle Ledger.
///
/// Formats values at the final display/export layer without altering stored
/// amounts or underlying calculations.
class AmountDisplayFormatter {
  AmountDisplayFormatter._();

  static NumberFormat numberFormat({bool showDecimals = false}) {
    return showDecimals
        ? NumberFormat('#,##0.00', 'en_IN')
        : NumberFormat('#,##0.##', 'en_IN');
  }

  static NumberFormat currencyFormat({
    bool showDecimals = false,
    String symbol = '₹',
  }) {
    return NumberFormat.currency(
      locale: 'en_IN',
      symbol: symbol,
      decimalDigits: showDecimals ? 2 : 0,
    );
  }

  /// Format a monetary value with currency symbol:
  /// - [showDecimals] = true  -> ₹4,000.00, ₹1,250.50, ₹999.99, ₹0.00
  /// - [showDecimals] = false -> ₹4,000, ₹1,250.5, ₹999.99, ₹0
  static String format(
    num? amount, {
    bool showDecimals = false,
    String symbol = '₹',
  }) {
    final value = (amount ?? 0).toDouble();
    final isNegative = value < 0;
    final absValue = value.abs();
    final formatted = numberFormat(showDecimals: showDecimals).format(absValue);
    return isNegative ? '-$symbol$formatted' : '$symbol$formatted';
  }
}

/// Drop-in [NumberFormat] wrapper that delegates `format()` to
/// [AmountDisplayFormatter] so existing `fmt.format(value)` call sites work
/// seamlessly for both `showDecimals = true` and `showDecimals = false`.
class LedgerAmountFormat implements NumberFormat {
  final bool showDecimals;
  @override
  final String currencySymbol;

  LedgerAmountFormat({
    this.showDecimals = false,
    this.currencySymbol = '₹',
  });

  @override
  String format(dynamic number) {
    final numVal = number is num
        ? number
        : (double.tryParse(number?.toString() ?? '0') ?? 0.0);
    return AmountDisplayFormatter.format(
      numVal,
      showDecimals: showDecimals,
      symbol: currencySymbol,
    );
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
