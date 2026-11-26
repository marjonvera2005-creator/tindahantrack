import 'package:flutter_test/flutter_test.dart';
import 'package:tindahantrack/core/utils/result.dart';
import 'package:tindahantrack/models/enums.dart';
import 'package:tindahantrack/models/product.dart';
import 'package:tindahantrack/repositories/product_repository.dart';
import 'package:tindahantrack/repositories/restock_repository.dart';
import 'package:tindahantrack/repositories/sales_repository.dart';
import 'package:tindahantrack/session/owner_session.dart';

import '../helpers/db.dart';

void main() {
  late OwnerSession s;
  var clock = DateTime.utc(2026, 11, 26, 1);
  setUp(() async {
    clock = DateTime.utc(2026, 11, 26, 1);
    s = await openTestSession(now: () => clock);
  });
  tearDown(() => s.close());

  Future<Product> product(String name,
          {int stock = 0,
          int min = 0,
          int price = 2000,
          ProductUnit unit = ProductUnit.piece}) async =>
      (await s.products.create(ProductDraft(
        name: name,
        unit: unit,
        sellingPriceCentavos: price,
        openingStockMilli: stock,
        minStockMilli: min,
      )) as Ok<Product>)
          .value;

  Future<void> sell(Product p, int qty) async {
    final r = await s.sales.createSale(SaleDraft(
      id: s.sales.newSaleId(),
      lines: [
        SaleLineDraft(
            productId: p.id,
            quantityMilli: qty,
            unitPriceCentavos: p.sellingPriceCentavos),
      ],
    ));
    expect(r.isOk, isTrue);
  }

  group('restock list', () {
    test('low and out products, with sales and a suggestion', () async {
      final coke = await product('Coca-Cola', stock: 40000, min: 6000);
      final canton = await product('Pancit Canton', stock: 0);
      await product('Plenty', stock: 100000, min: 5000);
      await product('Never sold', stock: 0); // no sales, no alert level

      // 36 Cokes in the last 14 days -> 18 a week; 4 left.
      await sell(coke, 20000);
      clock = clock.add(const Duration(days: 3));
      await sell(coke, 16000);
      // A sale 20 days ago does not count.
      final items = await s.restock.load();
      final names = items.map((i) => i.product.name).toList();
      expect(names, containsAll(['Coca-Cola', 'Pancit Canton', 'Never sold']));
      expect(names, isNot(contains('Plenty')));

      final c = items.firstWhere((i) => i.product.id == coke.id);
      expect(c.soldMilli, 36000);
      expect(c.suggestedMilli, 18000 - 4000);
      final n = items.firstWhere((i) => i.product.name == 'Never sold');
      expect(n.suggestedMilli, isNull);
      expect(items.firstWhere((i) => i.product.id == canton.id).soldMilli, 0);
    });

    test('suggestion: at least twice the alert level, whole units', () {
      Product p(int stock, int min, ProductUnit unit) => Product(
            id: 'x',
            ownerId: 'o',
            name: 'x',
            unit: unit,
            sellingPriceCentavos: 100,
            stockQtyMilli: stock,
            minStockMilli: min,
            createdAt: DateTime.utc(2026),
            updatedAt: DateTime.utc(2026),
          );
      expect(RestockRepository.suggest(p(2000, 5000, ProductUnit.piece), 0),
          8000);
      expect(RestockRepository.suggest(p(0, 0, ProductUnit.piece), 3000),
          2000); // 1.5 a week -> 2
      expect(
          RestockRepository.suggest(p(1000, 0, ProductUnit.kilogram), 5000),
          1500); // 2.5 kg a week - 1 kg
    });
  });

  group('edit prices', () {
    test('saves only changed products', () async {
      final coke = await product('Coca-Cola');
      final pepsi = await product('Pepsi');
      final r = await s.products.updatePrices({
        coke.id: (price: 2200, cost: 1600),
        pepsi.id: (price: 2000, cost: 0), // unchanged
      });
      expect((r as Ok<int>).value, 1);
      final now = (await s.products.find(coke.id))!.product;
      expect((now.sellingPriceCentavos, now.purchasePriceCentavos),
          (2200, 1600));
      expect(now.sync.status, SyncStatus.pending);
    });

    test('one bad price saves nothing', () async {
      final coke = await product('Coca-Cola');
      final pepsi = await product('Pepsi');
      final r = await s.products.updatePrices({
        coke.id: (price: 2500, cost: 0),
        pepsi.id: (price: 0, cost: 0),
      });
      expect((r as Err).detail, 'Pepsi');
      expect((await s.products.find(coke.id))!.product.sellingPriceCentavos,
          2000);
    });
  });

  test('quick sale is off until turned on (this phone)', () async {
    expect(await s.settings.quickSale(), isFalse);
    await s.settings.setQuickSale(true);
    expect(await s.settings.quickSale(), isTrue);
  });
}
