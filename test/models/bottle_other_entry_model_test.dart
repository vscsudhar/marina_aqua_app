import 'package:flutter_test/flutter_test.dart';
import 'package:marina_aqua/models/bottle_ledger_models.dart';

void main() {
  group('BottleOtherEntryModel', () {
    test('parses multi-product JSON payload with items array', () {
      final model = BottleOtherEntryModel.fromJson({
        'id': 12,
        'date': '2026-12-11',
        'formatted_date': '11-12-2026',
        'product_id': 1,
        'product_name': '2 Products: 20 Litre Bottle (10), 10 Litre Bottle (5)',
        'quantity': 15,
        'amount': 0,
        'total_amount': 650,
        'notes': 'Multi-product test',
        'item_count': 2,
        'items': [
          {
            'id': 101,
            'product_id': 1,
            'product_name': '20 Litre Bottle',
            'product_sku': '20L',
            'quantity': 10,
            'amount': 50,
            'total_amount': 500,
          },
          {
            'id': 102,
            'product_id': 2,
            'product_name': '10 Litre Bottle',
            'product_sku': '10L',
            'quantity': 5,
            'amount': 30,
            'total_amount': 150,
          },
        ],
      });

      expect(model.id, 12);
      expect(model.quantity, 15);
      expect(model.totalAmount, 650.0);
      expect(model.itemCount, 2);
      expect(model.items.length, 2);
      expect(model.items[0].productName, '20 Litre Bottle');
      expect(model.items[0].quantity, 10);
      expect(model.items[1].productName, '10 Litre Bottle');
      expect(model.items[1].quantity, 5);
    });

    test(
        'falls back cleanly for legacy single-product JSON without items array',
        () {
      final model = BottleOtherEntryModel.fromJson({
        'id': 5,
        'date': '2026-11-20',
        'formatted_date': '20-11-2026',
        'product_id': 3,
        'product_name': '5 Litre Bottle',
        'product_sku': '5L',
        'quantity': 8,
        'amount': 20,
        'total_amount': 160,
        'notes': 'Legacy single row',
      });

      expect(model.itemCount, 1);
      expect(model.items.length, 1);
      expect(model.items.first.productId, 3);
      expect(model.items.first.quantity, 8);
      expect(model.items.first.totalAmount, 160.0);
    });
  });
}
