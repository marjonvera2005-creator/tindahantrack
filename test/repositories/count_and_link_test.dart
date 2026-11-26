import 'package:flutter_test/flutter_test.dart';
import 'package:tindahantrack/core/utils/result.dart';
import 'package:tindahantrack/models/enums.dart';
import 'package:tindahantrack/models/product.dart';
import 'package:tindahantrack/repositories/integrity_check.dart';
import 'package:tindahantrack/repositories/inventory_repository.dart';
import 'package:tindahantrack/repositories/product_repository.dart';
import 'package:tindahantrack/session/owner_session.dart';

import '../helpers/db.dart';

void main() {
  late OwnerSession s;
  setUp(() async => s = await openTestSession());
  tearDown(() => s.close());

  Future<Product> product(String name,
          {ProductUnit unit = ProductUnit.piece,
          int stock = 0,
          String? barcode}) async =>
      (await s.products.create(ProductDraft(
        name: name,
        unit: unit,
        sellingPriceCentavos: 2000,
        openingStockMilli: stock,
        barcode: barcode,
      )) as Ok<Product>)
          .value;

  Future<int> stock(Product p) async =>
      (await s.products.find(p.id))!.product.stockQtyMilli;

  group('count stock', () {
    test('saves only differences, up and down, as "Stock count"', () async {
      final coke = await product('Coca-Cola');
      final rice = await product('Rice', unit: ProductUnit.kilogram,
          stock: 10000);
      final candy = await product('Mentos', stock: 50000);

      final r = await s.inventory.saveCounts({
        coke.id: 24000, // 0 -> 24
        rice.id: 7500, // 10 -> 7.5 kg
        candy.id: 50000, // same: skipped
      });
      expect((r as Ok<int>).value, 2);
      expect(await stock(coke), 24000);
      expect(await stock(rice), 7500);
      expect(await stock(candy), 50000);

      final moves = await s.products.movements(rice.id);
      expect(moves.first.type, MovementType.adjustment);
      expect(moves.first.quantityChangeMilli, -2500);
      expect(moves.first.reason, InventoryRepository.countReason);
      expect(await s.products.movements(candy.id), hasLength(1)); // opening
      expect(await IntegrityCheck(s.database).stockMismatches(), isEmpty);
    });

    test('a bad number saves nothing and names the product', () async {
      final coke = await product('Coca-Cola');
      final candy = await product('Mentos');
      final r = await s.inventory.saveCounts({
        coke.id: 12000,
        candy.id: 2500, // half a piece
      });
      expect((r as Err).detail, 'Mentos');
      expect(await stock(coke), 0);
    });
  });

  group('link barcodes', () {
    test('puts the barcode on the product and keeps the rest', () async {
      final coke = await product('Coca-Cola', stock: 5000);
      final r = await s.products.setBarcode(coke.id, ' 4801981118502 ');
      final linked = (r as Ok<Product>).value;
      expect(linked.barcode, '4801981118502');
      expect(linked.stockQtyMilli, 5000);
      expect(linked.sellingPriceCentavos, 2000);
      expect((await s.products.findByBarcode('4801981118502'))!.id, coke.id);
    });

    test('a barcode another product has is refused', () async {
      await product('Coca-Cola', barcode: '4801981118502');
      final pepsi = await product('Pepsi');
      final r = await s.products.setBarcode(pepsi.id, '4801981118502');
      expect((r as Err).detail, ProductRule.barcodeInUse);
    });
  });
}
