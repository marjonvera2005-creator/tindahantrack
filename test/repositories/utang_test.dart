import 'package:flutter_test/flutter_test.dart';
import 'package:tindahantrack/core/utils/result.dart';
import 'package:tindahantrack/models/customer.dart';
import 'package:tindahantrack/models/enums.dart';
import 'package:tindahantrack/models/product.dart';
import 'package:tindahantrack/models/sale.dart';
import 'package:tindahantrack/repositories/customer_repository.dart';
import 'package:tindahantrack/repositories/product_repository.dart';
import 'package:tindahantrack/repositories/report_repository.dart';
import 'package:tindahantrack/repositories/sales_repository.dart';
import 'package:tindahantrack/services/connectivity_service.dart';
import 'package:tindahantrack/session/owner_session.dart';
import 'package:tindahantrack/sync/sync_service.dart';

import '../helpers/db.dart';
import '../helpers/fake_sync_api.dart';

void main() {
  final opened = <OwnerSession>[];
  tearDown(() async {
    for (final s in opened) {
      await s.close();
    }
    opened.clear();
  });

  Future<OwnerSession> open() async {
    final s = await openTestSession();
    opened.add(s);
    return s;
  }

  Future<Product> coke(OwnerSession s) async =>
      (await s.products.create(const ProductDraft(
        name: 'Coca-Cola',
        unit: ProductUnit.bottle,
        sellingPriceCentavos: 2000,
        openingStockMilli: 50000,
      )) as Ok<Product>)
          .value;

  Future<Customer> customer(OwnerSession s, String name, {int? limit}) async =>
      (await s.customers.create(name: name, creditLimitCentavos: limit)
              as Ok<Customer>)
          .value;

  Future<Result<Sale>> sell(OwnerSession s, Product p, int qty,
          {String? customerId, int? cash}) =>
      s.sales.createSale(SaleDraft(
        id: s.sales.newSaleId(),
        paymentMethod:
            customerId == null ? PaymentMethod.cash : PaymentMethod.utang,
        customerId: customerId,
        amountReceivedCentavos: cash,
        lines: [
          SaleLineDraft(
              productId: p.id,
              quantityMilli: qty,
              unitPriceCentavos: p.sellingPriceCentavos),
        ],
      ));

  test('customers: names are unique, trimmed', () async {
    final s = await open();
    await customer(s, '  Aling   Rosa ');
    final again = await s.customers.create(name: 'aling rosa');
    expect((again as Err).failure, AppFailure.duplicateName);
    final empty = await s.customers.create(name: '  ');
    expect((empty as Err).detail, CustomerRule.name);
    expect((await s.customers.list()).single.customer.name, 'Aling Rosa');
  });

  test('utang sale: needs a customer, keeps no cash, raises the balance',
      () async {
    final s = await open();
    final p = await coke(s);
    final rosa = await customer(s, 'Aling Rosa');

    final none = await s.sales.createSale(SaleDraft(
      id: s.sales.newSaleId(),
      paymentMethod: PaymentMethod.utang,
      lines: [
        SaleLineDraft(
            productId: p.id, quantityMilli: 1000, unitPriceCentavos: 2000),
      ],
    ));
    expect((none as Err).detail, SaleRule.customer);

    final sale =
        (await sell(s, p, 3000, customerId: rosa.id, cash: 10000) as Ok<Sale>)
            .value;
    expect(sale.paymentMethod, PaymentMethod.utang);
    expect(sale.customerId, rosa.id);
    expect(sale.amountReceivedCentavos, isNull);
    expect(await s.customers.balanceOf(rosa.id), 6000);
    // Stock goes down like any sale.
    expect((await s.products.find(p.id))!.product.stockQtyMilli, 47000);

    // A cash sale does not touch anyone's utang.
    await sell(s, p, 1000);
    expect(await s.customers.balanceOf(rosa.id), 6000);
  });

  test('a cash sale can name its customer; it is not owed', () async {
    final s = await open();
    final p = await coke(s);
    final rosa = await customer(s, 'Aling Rosa');
    final r = await s.sales.createSale(SaleDraft(
      id: s.sales.newSaleId(),
      customerId: rosa.id,
      amountReceivedCentavos: 5000,
      lines: [
        SaleLineDraft(
            productId: p.id, quantityMilli: 2000, unitPriceCentavos: 2000),
      ],
    ));
    final sale = (r as Ok<Sale>).value;
    expect(sale.paymentMethod, PaymentMethod.cash);
    expect(sale.customerId, rosa.id);
    expect(sale.changeCentavos, 1000);
    expect(await s.customers.balanceOf(rosa.id), 0);
    final history = await s.customers.history(rosa.id);
    expect(history.single.paidCash, isTrue);
    expect(history.single.amountCentavos, 4000);

    // A removed customer can't be named on a new sale.
    await s.customers.remove(rosa.id);
    final gone = await s.sales.createSale(SaleDraft(
      id: s.sales.newSaleId(),
      customerId: rosa.id,
      lines: [
        SaleLineDraft(
            productId: p.id, quantityMilli: 1000, unitPriceCentavos: 2000),
      ],
    ));
    expect((gone as Err).detail, SaleRule.customer);
  });

  test('payments: up to the balance; void puts it back; reversal lowers it',
      () async {
    final s = await open();
    final p = await coke(s);
    final rosa = await customer(s, 'Aling Rosa');
    final first =
        (await sell(s, p, 5000, customerId: rosa.id) as Ok<Sale>).value;
    await sell(s, p, 2000, customerId: rosa.id); // owes 140.00

    final tooMuch = await s.customers.recordPayment(rosa.id, 14001);
    expect((tooMuch as Err).detail, CustomerRule.moreThanBalance);

    final pay = (await s.customers.recordPayment(rosa.id, 5000,
            note: 'Partial') as Ok<CustomerPayment>)
        .value;
    expect(await s.customers.balanceOf(rosa.id), 9000);

    await s.customers.voidPayment(pay.id);
    expect(await s.customers.balanceOf(rosa.id), 14000);

    await s.sales.reverseSale(first.id, ReverseReason.customerReturned);
    expect(await s.customers.balanceOf(rosa.id), 4000);

    final history = await s.customers.history(rosa.id);
    expect(history, hasLength(3));
    expect(history.where((e) => e.cancelled), hasLength(2));
  });

  test('summary, limit warning flag, and remove only when paid up', () async {
    final s = await open();
    final p = await coke(s);
    final rosa = await customer(s, 'Aling Rosa', limit: 5000);
    final ben = await customer(s, 'Mang Ben');
    await sell(s, p, 3000, customerId: rosa.id); // 60 > limit 50
    await sell(s, p, 1000, customerId: ben.id);
    await s.customers.recordPayment(ben.id, 500);

    final list = await s.customers.list();
    expect(list.first.customer.name, 'Aling Rosa'); // owes most
    expect(list.first.overLimit, isTrue);

    final sum = await s.customers.summary();
    expect(sum.totalCentavos, 6000 + 1500);
    expect(sum.customersOwing, 2);
    expect(sum.collectedTodayCentavos, 500);
    expect((await s.dashboard.load()).utang!.totalCentavos, 7500);

    final refused = await s.customers.remove(ben.id);
    expect((refused as Err).detail, CustomerRule.stillOwes);
    await s.customers.recordPayment(ben.id, 1500);
    expect((await s.customers.remove(ben.id)).isOk, isTrue);
    expect((await s.customers.list()).map((c) => c.customer.name),
        ['Aling Rosa']);

    final report = await s.reports
        .load(ReportPeriod.current(ReportPeriodKind.daily, DateTime.now()));
    expect(report.utangSalesCentavos, 6000 + 2000);
    expect(report.collectedCentavos, 500 + 1500);
  });

  group('sync', () {
    late FakeSyncApi cloud;
    final net = FixedConnectivity(online: true);
    setUp(() => cloud = FakeSyncApi());

    SyncService syncFor(OwnerSession s) => SyncService(
          database: s.database,
          ownerId: s.ownerId,
          changes: s.changes,
          connectivity: net,
          alerts: s.alerts,
          api: cloud,
          deviceCode: s.sales.deviceCode,
        );

    test('customers, payments and utang sales reach the other phone',
        () async {
      final a = await open();
      await a.settings.createStore('Kerlyn');
      final p = await coke(a);
      final rosa = await customer(a, 'Aling Rosa');
      await sell(a, p, 4000, customerId: rosa.id);
      await a.customers.recordPayment(rosa.id, 3000);
      expect(await syncFor(a).sync(), SyncOutcome.done);
      expect(cloud.table('customers'), hasLength(1));
      expect(cloud.table('customer_payments'), hasLength(1));

      final b = await open();
      expect(await syncFor(b).restore(), RestoreOutcome.restored);
      expect(await b.customers.balanceOf(rosa.id), 5000);
      final sale = (await b.customers.history(rosa.id))
          .firstWhere((e) => e.isSale);
      expect(sale.amountCentavos, 8000);
    });

    test('a server without the utang update: the rest still syncs',
        () async {
      cloud.missingTables.addAll({'customers', 'customer_payments'});
      final a = await open();
      await a.settings.createStore('Kerlyn');
      final p = await coke(a);
      final rosa = await customer(a, 'Aling Rosa');
      await a.customers.recordPayment(rosa.id, 1).then((_) {});
      final sync = syncFor(a);
      expect(await sync.sync(), SyncOutcome.done);
      expect(sync.tablesNotSetUp, {'customers', 'customer_payments'});
      expect(cloud.table('products')[p.id], isNotNull);

      // After the SQL update runs, the waiting rows go up.
      cloud.missingTables.clear();
      expect(await sync.sync(), SyncOutcome.done);
      expect(sync.tablesNotSetUp, isEmpty);
      expect(cloud.table('customers'), hasLength(1));
    });
  });
}
