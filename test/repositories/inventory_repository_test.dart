import 'package:flutter_test/flutter_test.dart';
import 'package:tindahantrack/core/database/app_database.dart';
import 'package:tindahantrack/core/database/daos/sale_dao.dart';
import 'package:tindahantrack/core/utils/result.dart';
import 'package:tindahantrack/models/enums.dart';
import 'package:tindahantrack/models/product.dart';
import 'package:tindahantrack/repositories/inventory_repository.dart';
import 'package:tindahantrack/repositories/product_repository.dart';
import 'package:tindahantrack/repositories/sales_repository.dart';
import 'package:tindahantrack/session/owner_session.dart';

import '../helpers/db.dart';

void main() {
  late OwnerSession session;
  // 2026-11-26 09:00 in Manila (UTC+8).
  var clock = DateTime.utc(2026, 11, 26, 1);

  setUp(() async {
    clock = DateTime.utc(2026, 11, 26, 1);
    session = await openTestSession(now: () => clock);
  });
  tearDown(() => session.close());

  Future<Product> product({
    String name = 'Coke Mismo 290ml',
    ProductUnit unit = ProductUnit.bottle,
    int stock = 6000,
    int min = 6000,
    int selling = 2000,
    int cost = 1500,
  }) async =>
      (await session.products.create(ProductDraft(
        name: name,
        unit: unit,
        sellingPriceCentavos: selling,
        purchasePriceCentavos: cost,
        openingStockMilli: stock,
        minStockMilli: min,
      )) as Ok<Product>)
          .value;

  Future<Product> reload(String id) async =>
      (await session.products.find(id))!.product;

  group('add stock', () {
    test('adds, records a RESTOCK movement, marks for upload', () async {
      final p = await product();
      final changes = <Set<AppTable>>[];
      final sub = session.changes.changes.listen(changes.add);

      final r = await session.inventory.addStock(p.id, 24000, note: 'Puregold');
      final change = (r as Ok<StockChange>).value;
      expect(change.before.stockQtyMilli, 6000);
      expect(change.after.stockQtyMilli, 30000);
      expect(change.after.sync.version, 2);

      final m = (await session.products.movements(p.id)).first;
      expect(m.type, MovementType.restock);
      expect(m.quantityChangeMilli, 24000);
      expect(m.previousQtyMilli, 6000);
      expect(m.newQtyMilli, 30000);
      expect(m.unitCostCentavos, 1500);
      expect(m.reason, 'Puregold');

      await Future<void>.delayed(Duration.zero);
      expect(changes.single, {AppTable.products, AppTable.stockMovements});
      await sub.cancel();
    });

    test('a new cost is recorded; the product cost changes only if asked',
        () async {
      final p = await product();
      await session.inventory.addStock(p.id, 1000, unitCostCentavos: 1600);
      expect((await reload(p.id)).purchasePriceCentavos, 1500);
      expect((await session.products.movements(p.id)).first.unitCostCentavos,
          1600);

      await session.inventory.addStock(p.id, 1000,
          unitCostCentavos: 1650, updatePurchaseCost: true);
      expect((await reload(p.id)).purchasePriceCentavos, 1650);
    });

    test('quantity must be positive and whole for pcs-type units', () async {
      final p = await product();
      for (final q in [0, -1000, 1500]) {
        final r = await session.inventory.addStock(p.id, q);
        expect((r as Err).detail, StockRule.quantity, reason: 'qty $q');
      }
      expect((await reload(p.id)).stockQtyMilli, 6000);
    });

    test('kg accepts decimals', () async {
      final rice = await product(
          name: 'Dinorado rice', unit: ProductUnit.kilogram, stock: 1250);
      await session.inventory.addStock(rice.id, 25500);
      expect((await reload(rice.id)).stockQtyMilli, 26750);
    });

    test('archived products cannot be restocked', () async {
      final p = await product();
      await session.products.archive(p.id);
      final r = await session.inventory.addStock(p.id, 1000);
      expect((r as Err).failure, AppFailure.notFound);
    });
  });

  group('reduce stock (not a sale)', () {
    test('records an ADJUSTMENT with the reason and note', () async {
      final p = await product(stock: 10000);
      final r = await session.inventory.reduceStock(
          p.id, 2000, ReduceReason.damagedOrExpired,
          note: 'Expired Nov 20');
      expect((r as Ok<StockChange>).value.after.stockQtyMilli, 8000);
      final m = (await session.products.movements(p.id)).first;
      expect(m.type, MovementType.adjustment);
      expect(m.quantityChangeMilli, -2000);
      expect(m.reason, 'Damaged or expired: Expired Nov 20');
      expect(await const SaleDao().recent(session.database.db, session.ownerId),
          isEmpty);
    });

    test('can bring stock exactly to zero', () async {
      final p = await product(stock: 3000);
      await session.inventory.reduceStock(p.id, 3000, ReduceReason.countCorrection);
      expect((await reload(p.id)).stockQtyMilli, 0);
    });

    test('never goes below zero: refused, nothing changes', () async {
      final p = await product(stock: 6000);
      final r = await session.inventory
          .reduceStock(p.id, 7000, ReduceReason.householdUse);
      expect((r as Err).failure, AppFailure.insufficientStock);
      expect((r as Err).detail, 'Coke Mismo 290ml');
      expect((await reload(p.id)).stockQtyMilli, 6000);
      expect(await session.products.movements(p.id), hasLength(1)); // opening
    });
  });

  group('reduce stock: sold to customer', () {
    test('creates a one-item sale, a SALE movement, and lowers stock',
        () async {
      final p = await product(stock: 10000, selling: 2000, cost: 1500);
      final r = await session.inventory
          .reduceStock(p.id, 3000, ReduceReason.soldToCustomer);
      final change = (r as Ok<StockChange>).value;
      final sale = change.sale!;

      expect(change.after.stockQtyMilli, 7000);
      expect(sale.totalCentavos, 6000);
      expect(sale.itemCount, 1);
      expect(sale.source, SaleSource.reduceStock);
      expect(sale.transactionNo, '261126-${session.sales.deviceCode}-001');

      final items =
          await const SaleDao().itemsFor(session.database.db, sale.id);
      expect(items.single.unitPriceCentavos, 2000);
      expect(items.single.unitCostCentavos, 1500);
      expect(items.single.productNameSnapshot, 'Coke Mismo 290ml');

      final m = (await session.products.movements(p.id)).first;
      expect(m.type, MovementType.sale);
      expect(m.saleId, sale.id);

      final today = await session.dashboard.load();
      expect(today.todaySalesCentavos, 6000);
      expect(today.todayGrossProfitCentavos, 1500);
    });

    test('a different price can be used for this sale', () async {
      final p = await product(stock: 10000, selling: 2000);
      final r = await session.inventory.reduceStock(
          p.id, 1000, ReduceReason.soldToCustomer,
          unitPriceCentavos: 1800);
      expect((r as Ok<StockChange>).value.sale!.totalCentavos, 1800);
    });

    test('kg sale rounds the line half up', () async {
      final rice = await product(
          name: 'Dinorado rice',
          unit: ProductUnit.kilogram,
          stock: 10000,
          selling: 5400);
      final r = await session.inventory
          .reduceStock(rice.id, 333, ReduceReason.soldToCustomer);
      expect((r as Ok<StockChange>).value.sale!.totalCentavos, 1798);
    });

    test('the same sale id saved twice records one sale', () async {
      final p = await product(stock: 10000);
      final id = session.sales.newSaleId();
      await session.inventory
          .reduceStock(p.id, 1000, ReduceReason.soldToCustomer, saleId: id);
      await session.inventory
          .reduceStock(p.id, 1000, ReduceReason.soldToCustomer, saleId: id);
      expect((await reload(p.id)).stockQtyMilli, 9000);
      expect(
          await const SaleDao().recent(session.database.db, session.ownerId),
          hasLength(1));
    });
  });

  group('sales core', () {
    test('transaction numbers count up per day and restart the next day',
        () async {
      final p = await product(stock: 100000);
      Future<String> sell() async => ((await session.sales.createSale(
            SaleDraft(
              id: session.sales.newSaleId(),
              lines: [
                SaleLineDraft(
                    productId: p.id, quantityMilli: 1000, unitPriceCentavos: 2000),
              ],
            ),
          )) as Ok)
              .value
              .transactionNo as String;

      final code = session.sales.deviceCode;
      expect(code, matches(RegExp(r'^[A-Z2-9]{2}$')));
      expect(await sell(), '261126-$code-001');
      expect(await sell(), '261126-$code-002');
      // 11 PM Manila is still the 26th.
      clock = DateTime.utc(2026, 11, 26, 15);
      expect(await sell(), '261126-$code-003');
      // 12:30 AM Manila on the 27th.
      clock = DateTime.utc(2026, 11, 26, 16, 30);
      expect(await sell(), '261127-$code-001');
    });

    test('multi-item sale with cash and change', () async {
      final a = await product(name: 'Coke Mismo 290ml', stock: 10000);
      final b = await product(
          name: 'Lucky Me Pancit Canton',
          unit: ProductUnit.pack,
          stock: 20000,
          selling: 1650,
          cost: 1300);
      final r = await session.sales.createSale(SaleDraft(
        id: session.sales.newSaleId(),
        amountReceivedCentavos: 10000,
        lines: [
          SaleLineDraft(productId: a.id, quantityMilli: 2000, unitPriceCentavos: 2000),
          SaleLineDraft(productId: b.id, quantityMilli: 3000, unitPriceCentavos: 1650),
        ],
      ));
      final sale = (r as Ok).value;
      expect(sale.totalCentavos, 8950);
      expect(sale.changeCentavos, 1050);
      expect((await reload(a.id)).stockQtyMilli, 8000);
      expect((await reload(b.id)).stockQtyMilli, 17000);
    });

    test('one line short of stock: whole sale refused, nothing changes',
        () async {
      final a = await product(name: 'Coke Mismo 290ml', stock: 10000);
      final b = await product(name: 'Royal 237ml', stock: 1000);
      final r = await session.sales.createSale(SaleDraft(
        id: session.sales.newSaleId(),
        lines: [
          SaleLineDraft(productId: a.id, quantityMilli: 2000, unitPriceCentavos: 2000),
          SaleLineDraft(productId: b.id, quantityMilli: 2000, unitPriceCentavos: 2000),
        ],
      ));
      expect((r as Err).failure, AppFailure.insufficientStock);
      expect((r as Err).detail, 'Royal 237ml');
      expect((await reload(a.id)).stockQtyMilli, 10000);
      expect(
          await const SaleDao().recent(session.database.db, session.ownerId),
          isEmpty);
    });

    test('cash less than total is refused', () async {
      final a = await product(stock: 10000);
      final r = await session.sales.createSale(SaleDraft(
        id: session.sales.newSaleId(),
        amountReceivedCentavos: 1000,
        lines: [
          SaleLineDraft(productId: a.id, quantityMilli: 1000, unitPriceCentavos: 2000),
        ],
      ));
      expect((r as Err).detail, SaleRule.cashTooLow);
    });

    test('same product twice in one sale is refused', () async {
      final a = await product(stock: 10000);
      final line = SaleLineDraft(
          productId: a.id, quantityMilli: 1000, unitPriceCentavos: 2000);
      final r = await session.sales.createSale(SaleDraft(
        id: session.sales.newSaleId(),
        lines: [line, line],
      ));
      expect((r as Err).detail, SaleRule.duplicateLine);
    });
  });
}
