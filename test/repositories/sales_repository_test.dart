import 'package:flutter_test/flutter_test.dart';
import 'package:tindahantrack/core/database/app_database.dart';
import 'package:tindahantrack/core/utils/result.dart';
import 'package:tindahantrack/models/enums.dart';
import 'package:tindahantrack/models/product.dart';
import 'package:tindahantrack/models/sale.dart';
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

  Future<Product> product(
    String name, {
    ProductUnit unit = ProductUnit.piece,
    int stock = 20000,
    int selling = 1500,
    int cost = 1100,
  }) async =>
      (await session.products.create(ProductDraft(
        name: name,
        unit: unit,
        sellingPriceCentavos: selling,
        purchasePriceCentavos: cost,
        openingStockMilli: stock,
      )) as Ok<Product>)
          .value;

  Future<int> stockOf(String id) async =>
      (await session.products.find(id))!.product.stockQtyMilli;

  Future<Sale> sell(List<SaleLineDraft> lines, {int? cash}) async =>
      (await session.sales.createSale(SaleDraft(
        id: session.sales.newSaleId(),
        lines: lines,
        amountReceivedCentavos: cash,
      )) as Ok<Sale>)
          .value;

  group('record sale', () {
    test('totals, kg rounding, cash and change, cost snapshot', () async {
      final canton = await product('Lucky Me Pancit Canton');
      final rice = await product('Dinorado rice',
          unit: ProductUnit.kilogram, selling: 5450, cost: 4800);

      final sale = await sell([
        SaleLineDraft(
            productId: canton.id, quantityMilli: 3000, unitPriceCentavos: 1500),
        // 1.255 kg x 54.50 = 68.3975 -> 68.40
        SaleLineDraft(
            productId: rice.id, quantityMilli: 1255, unitPriceCentavos: 5450),
      ], cash: 20000);

      expect(sale.totalCentavos, 4500 + 6840);
      expect(sale.changeCentavos, 20000 - 11340);
      expect(sale.itemCount, 2);
      expect(await stockOf(canton.id), 17000);
      expect(await stockOf(rice.id), 18745);

      final items = await session.sales.items(sale.id);
      final riceItem =
          items.firstWhere((i) => i.productId == rice.id);
      expect(riceItem.unitCostCentavos, 4800);
      expect(riceItem.costCentavos, 6024); // 1.255 x 48.00
      expect(riceItem.profitCentavos, 6840 - 6024);
    });

    test('one line short of stock: nothing is saved', () async {
      final a = await product('Bear Brand 33g', stock: 10000);
      final b = await product('Kopiko Brown', stock: 2000);
      final r = await session.sales.createSale(SaleDraft(
        id: session.sales.newSaleId(),
        lines: [
          SaleLineDraft(
              productId: a.id, quantityMilli: 2000, unitPriceCentavos: 1500),
          SaleLineDraft(
              productId: b.id, quantityMilli: 3000, unitPriceCentavos: 1000),
        ],
      ));
      final err = r as Err;
      expect(err.failure, AppFailure.insufficientStock);
      expect(err.detail, 'Kopiko Brown');
      expect(await stockOf(a.id), 10000);
      expect(await stockOf(b.id), 2000);
      final today = await session.sales.period(
          DateTime(2026, 11, 26), DateTime(2026, 11, 27));
      expect(today.sales, isEmpty);
    });
  });

  group('reverse sale', () {
    test('returns every item exactly and keeps the sale as Reversed', () async {
      final canton = await product('Lucky Me Pancit Canton');
      final rice = await product('Dinorado rice', unit: ProductUnit.kilogram);
      final sale = await sell([
        SaleLineDraft(
            productId: canton.id, quantityMilli: 4000, unitPriceCentavos: 1500),
        SaleLineDraft(
            productId: rice.id, quantityMilli: 1255, unitPriceCentavos: 5450),
      ]);
      expect(await stockOf(rice.id), 18745);

      final seen = <Set<AppTable>>[];
      final sub = session.changes.changes.listen(seen.add);
      clock = clock.add(const Duration(hours: 2));
      final r = await session.sales
          .reverseSale(sale.id, ReverseReason.customerReturned);
      final reversed = (r as Ok<Sale>).value;

      expect(reversed.status, SaleStatus.reversed);
      expect(reversed.reversedAt, clock);
      expect(reversed.reversalReason, 'Customer returned items');
      expect(reversed.sync.version, sale.sync.version + 1);
      expect(reversed.sync.status, SyncStatus.pending);
      expect(await stockOf(canton.id), 20000);
      expect(await stockOf(rice.id), 20000);

      final m = (await session.products.movements(rice.id)).first;
      expect(m.type, MovementType.saleReversal);
      expect(m.quantityChangeMilli, 1255);
      expect(m.previousQtyMilli, 18745);
      expect(m.newQtyMilli, 20000);
      expect(m.saleId, sale.id);

      await Future<void>.delayed(Duration.zero);
      expect(seen.single, {
        AppTable.customers, // an utang balance may change
        AppTable.sales,
        AppTable.products,
        AppTable.stockMovements,
      });
      await sub.cancel();
    });

    test('reversing twice is refused and stock is not returned twice',
        () async {
      final p = await product('Coke Mismo 290ml');
      final sale = await sell([
        SaleLineDraft(
            productId: p.id, quantityMilli: 2000, unitPriceCentavos: 2000),
      ]);
      await session.sales.reverseSale(sale.id, ReverseReason.wrongEntry);
      final again =
          await session.sales.reverseSale(sale.id, ReverseReason.wrongEntry);
      expect((again as Err).detail, SaleRule.alreadyReversed);
      expect(await stockOf(p.id), 20000);
    });

    test('"Other" needs a note; the note is saved with the reason', () async {
      final p = await product('Coke Mismo 290ml');
      final sale = await sell([
        SaleLineDraft(
            productId: p.id, quantityMilli: 1000, unitPriceCentavos: 2000),
      ]);
      final missing = await session.sales.reverseSale(
          sale.id, ReverseReason.other, note: '   ');
      expect((missing as Err).detail, SaleRule.reason);
      expect(await stockOf(p.id), 19000);

      final ok = await session.sales
          .reverseSale(sale.id, ReverseReason.other, note: 'Sold by mistake');
      expect((ok as Ok<Sale>).value.reversalReason, 'Other: Sold by mistake');
    });

    test('an archived product still gets its stock back', () async {
      final p = await product('Old stock item');
      final sale = await sell([
        SaleLineDraft(
            productId: p.id, quantityMilli: 5000, unitPriceCentavos: 1500),
      ]);
      await session.products.archive(p.id);
      final r =
          await session.sales.reverseSale(sale.id, ReverseReason.wrongEntry);
      expect(r.isOk, isTrue);
      expect(await stockOf(p.id), 20000);
    });
  });

  group('history', () {
    test('period lists every sale but totals only completed ones', () async {
      final p = await product('Coke Mismo 290ml');
      final first = await sell([
        SaleLineDraft(
            productId: p.id, quantityMilli: 1000, unitPriceCentavos: 2000),
      ]);
      clock = clock.add(const Duration(minutes: 10));
      await sell([
        SaleLineDraft(
            productId: p.id, quantityMilli: 2000, unitPriceCentavos: 2000),
      ]);
      await session.sales.reverseSale(first.id, ReverseReason.wrongEntry);

      // Yesterday's sale stays out of today's range.
      clock = DateTime.utc(2026, 11, 25, 3);
      await sell([
        SaleLineDraft(
            productId: p.id, quantityMilli: 1000, unitPriceCentavos: 2000),
      ]);

      final today = await session.sales.period(
          DateTime(2026, 11, 26), DateTime(2026, 11, 27));
      expect(today.sales.map((s) => s.transactionNo),
          [for (final n in ['002', '001']) '261126-${session.sales.deviceCode}-$n']);
      expect(today.count, 1);
      expect(today.totalCentavos, 4000);
    });
  });
}
