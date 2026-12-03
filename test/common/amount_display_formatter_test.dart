import 'package:flutter_test/flutter_test.dart';
import 'package:marina_aqua/services/storage_service.dart';
import 'package:marina_aqua/ui/common/amount_display_formatter.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  group('AmountDisplayFormatter', () {
    test('formats monetary amounts with 2 decimal places when enabled', () {
      expect(
        AmountDisplayFormatter.format(4000, showDecimals: true),
        '₹4,000.00',
      );
      expect(
        AmountDisplayFormatter.format(1250.5, showDecimals: true),
        '₹1,250.50',
      );
      expect(
        AmountDisplayFormatter.format(999.99, showDecimals: true),
        '₹999.99',
      );
      expect(
        AmountDisplayFormatter.format(0, showDecimals: true),
        '₹0.00',
      );
      expect(
        AmountDisplayFormatter.format(-1250.5, showDecimals: true),
        '-₹1,250.50',
      );
    });

    test('hides unnecessary trailing zeros when disabled (default)', () {
      expect(AmountDisplayFormatter.format(4000.00), '₹4,000');
      expect(AmountDisplayFormatter.format(1250.50), '₹1,250.5');
      expect(AmountDisplayFormatter.format(999.99), '₹999.99');
      expect(AmountDisplayFormatter.format(0.00), '₹0');
      expect(AmountDisplayFormatter.format(-1250.50), '-₹1,250.5');
      expect(AmountDisplayFormatter.format(null), '₹0');
    });

    test('LedgerAmountFormat delegates format() cleanly', () {
      final enabledFmt = LedgerAmountFormat(showDecimals: true);
      final disabledFmt = LedgerAmountFormat(showDecimals: false);

      expect(enabledFmt.format(4000), '₹4,000.00');
      expect(enabledFmt.format(1250.5), '₹1,250.50');
      expect(enabledFmt.format(999.99), '₹999.99');
      expect(enabledFmt.format(0), '₹0.00');

      expect(disabledFmt.format(4000.00), '₹4,000');
      expect(disabledFmt.format(1250.50), '₹1,250.5');
      expect(disabledFmt.format(999.99), '₹999.99');
      expect(disabledFmt.format(0.00), '₹0');
    });
  });

  group('StorageService showDecimals persistence', () {
    test('defaults to false and persists per module & companyId', () async {
      SharedPreferences.setMockInitialValues({});
      final storage = StorageService();
      await storage.init();

      expect(
        await storage.getShowDecimals(module: 'dealer_ledger', companyId: 1),
        isFalse,
      );
      expect(
        await storage.getShowDecimals(module: 'bottle_ledger', companyId: 1),
        isFalse,
      );

      await storage.setShowDecimals(
        module: 'dealer_ledger',
        value: true,
        companyId: 1,
      );

      expect(
        await storage.getShowDecimals(module: 'dealer_ledger', companyId: 1),
        isTrue,
      );
      expect(
        await storage.getShowDecimals(module: 'bottle_ledger', companyId: 1),
        isFalse,
      );
      expect(
        await storage.getShowDecimals(module: 'dealer_ledger', companyId: 2),
        isFalse,
      );

      await storage.setShowDecimals(
        module: 'bottle_ledger',
        value: true,
        companyId: 2,
      );
      expect(
        await storage.getShowDecimals(module: 'bottle_ledger', companyId: 2),
        isTrue,
      );
    });
  });
}
