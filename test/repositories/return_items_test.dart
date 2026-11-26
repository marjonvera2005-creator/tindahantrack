import 'package:flutter_test/flutter_test.dart';
import 'package:tindahantrack/core/utils/result.dart';
import 'package:tindahantrack/features/shell/app_shell.dart';
import 'package:tindahantrack/models/customer.dart';
import 'package:tindahantrack/models/enums.dart';
import 'package:tindahantrack/models/product.dart';
import 'package:tindahantrack/models/sale.dart';
import 'package:tindahantrack/repositories/integrity_check.dart';
import 'package:tindahantrack/repositories/product_repository.dart';
import 'package:tindahantrack/repositories/sales_repository.dart';
import 'package:tindahantrack/session/owner_session.dart';

import '../helpers/db.dart';

void main() {
  late OwnerSession s;
  var clock = DateTime.utc(2026, 11, 27, 2);
  setUp(() async {
    clock = DateTime.utc(2026, 11, 27, 2);
    s = await openTestSession(now: () => clock);
  });
  tearDown(() => s.close());

  Future<Product> product(String name, int price) async =>
      (await s.products.create(ProductDraft(
        name: name,
        unit: ProductUnit.piece,
        sellingPriceCentavos: price,
        openingStockMilli: 20000,
      )) as Ok<Product>)
          .value;

  Future<int> stock(Product p) async =>
      (await s.products.find(p.id))!.product.stockQtyMilli;

  Future<(Sale, List<SaleItem>)> sell(
    Map<Product, int> lines, {
    String? customerId,
  }) async {
    final sale = (await s.sales.createSale(SaleDraft(
      id: s.sales.newSaleId(),
      paymentMethod:
          customerId == null ? PaymentMethod.cash : PaymentMethod.utang,
      customerId: customerId,
      lines: [
        for (final MapEntry(key: p, value: q) in lines.entries)
          SaleLineDraft(
            productId: p.id,
            quantityMilli: q,
            unitPriceCentavos: p.sellingPriceCentavos,
          ),
      ],
    )) as Ok<Sale>)
        .value;
    return (sale, await s.sales.items(sale.id));
  }

  SaleItem itemOf(List<SaleItem> items, Product p) =>
      items.firstWhere((i) => i.productId == p.id);

  test('some items back: old sale reversed, new sale for what was kept',
      () async {
    final coke = await product('Coca-Cola', 2000);
    final canton = await product('Pancit Canton', 1800);
    final (sale, items) = await sell({coke: 3000, canton: 2000});
    expect(sale.totalCentavos, 6000 + 3600);

    // Later that day the customer brings back 1 Coke and both Cantons.
    clock = clock.add(const Duration(hours: 3));
    final r = await s.sales.returnItems(sale.id, {
      itemOf(items, coke).id: 1000,
      itemOf(items, canton).id: 2000,
    });
    final kept = (r as Ok<Sale?>).value!;

    expect(kept.totalCentavos, 4000);
    expect(kept.transactionAt, sale.transactionAt); // same day in reports
    final keptItems = await s.sales.items(kept.id);
    expect(keptItems.single.productId, coke.id);
    expect(keptItems.single.quantityMilli, 2000);

    final old = (await s.sales.find(sale.id))!;
    expect(old.isReversed, isTrue);
    expect(old.reversalReason, contains(kept.transactionNo));

    expect(await stock(coke), 20000 - 2000);
    expect(await stock(canton), 20000);
    expect(await IntegrityCheck(s.database).stockMismatches(), isEmpty);
  });

  test('utang: the balance drops by what came back', () async {
    final coke = await product('Coca-Cola', 2000);
    final rosa = (await s.customers.create(name: 'Aling Rosa')
            as Ok<Customer>)
        .value;
    final (sale, items) = await sell({coke: 5000}, customerId: rosa.id);
    expect(await s.customers.balanceOf(rosa.id), 10000);

    final r = await s.sales.returnItems(sale.id, {items.single.id: 2000});
    final kept = (r as Ok<Sale?>).value!;
    expect(kept.paymentMethod, PaymentMethod.utang);
    expect(kept.customerId, rosa.id);
    expect(await s.customers.balanceOf(rosa.id), 6000);
  });

  test('everything back is the same as reversing', () async {
    final coke = await product('Coca-Cola', 2000);
    final (sale, items) = await sell({coke: 2000});
    final r = await s.sales.returnItems(sale.id, {items.single.id: 2000});
    expect((r as Ok<Sale?>).value, isNull);
    expect((await s.sales.find(sale.id))!.isReversed, isTrue);
    expect(await stock(coke), 20000);
  });

  test('bad amounts change nothing', () async {
    final coke = await product('Coca-Cola', 2000);
    final (sale, items) = await sell({coke: 2000});
    for (final bad in [0, 3000, 500]) {
      final r = await s.sales.returnItems(sale.id, {items.single.id: bad});
      expect((r as Err).detail, SaleRule.returnQuantity);
    }
    expect((await s.sales.find(sale.id))!.isReversed, isFalse);
    expect(await stock(coke), 18000);
  });

  test('if the kept part cannot be saved, nothing at all is saved',
      () async {
    final coke = await product('Coca-Cola', 2000);
    final canton = await product('Pancit Canton', 1800);
    final (sale, items) = await sell({coke: 2000, canton: 1000});
    // Coke was deleted (Trash) after the sale: the kept Coke can't be
    // sold again, so the whole return is undone.
    await s.products.archive(coke.id);
    final r = await s.sales.returnItems(sale.id, {
      itemOf(items, canton).id: 1000,
    });
    expect(r, isA<Err>());
    expect((await s.sales.find(sale.id))!.isReversed, isFalse);
    expect(await stock(coke), 18000);
    expect(await stock(canton), 19000);
    expect(await IntegrityCheck(s.database).stockMismatches(), isEmpty);
  });

  test('tab Back: previous tab, then Home', () {
    final tabs = ShellTabs();
    expect(tabs.canGoBack, isFalse);
    tabs.value = ShellTabs.products;
    tabs.value = ShellTabs.reports;
    expect(tabs.canGoBack, isTrue);
    tabs.back();
    expect(tabs.value, ShellTabs.products);
    tabs.back();
    expect(tabs.value, ShellTabs.home);
    expect(tabs.canGoBack, isFalse);
    tabs.dispose();
  });
}
