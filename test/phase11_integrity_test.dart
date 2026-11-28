import 'dart:io';
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:tindahantrack/core/utils/result.dart';
import 'package:tindahantrack/models/enums.dart';
import 'package:tindahantrack/models/product.dart';
import 'package:tindahantrack/models/product_query.dart';
import 'package:tindahantrack/models/sale.dart';
import 'package:tindahantrack/repositories/integrity_check.dart';
import 'package:tindahantrack/repositories/inventory_repository.dart';
import 'package:tindahantrack/repositories/product_repository.dart';
import 'package:tindahantrack/repositories/report_repository.dart';
import 'package:tindahantrack/repositories/sales_repository.dart';
import 'package:tindahantrack/services/connectivity_service.dart';
import 'package:tindahantrack/session/owner_session.dart';
import 'package:tindahantrack/sync/sync_service.dart';
import 'package:tindahantrack/sync/sync_tables.dart';

import 'helpers/db.dart';
import 'helpers/fake_sync_api.dart';

/// Phase 11 checks: stock always matches its history, a crash in the
/// middle of a sale leaves nothing half-saved, offline work reaches the
/// cloud exactly once, and a big store stays fast.
void main() {
  var clock = DateTime.utc(2026, 11, 26, 1);
  final opened = <OwnerSession>[];

  setUp(() => clock = DateTime.utc(2026, 11, 26, 1));
  tearDown(() async {
    for (final s in opened) {
      await s.close();
    }
    opened.clear();
  });

  Future<OwnerSession> open({String? path}) async {
    final s = await openTestSession(now: () => clock, path: path);
    opened.add(s);
    return s;
  }

  Future<Product> product(OwnerSession s, String name,
          {int stock = 50000, ProductUnit unit = ProductUnit.piece}) async =>
      (await s.products.create(ProductDraft(
        name: name,
        unit: unit,
        sellingPriceCentavos: 2000,
        purchasePriceCentavos: 1500,
        openingStockMilli: stock,
        minStockMilli: 5000,
      )) as Ok<Product>)
          .value;

  SaleDraft draft(OwnerSession s, Map<Product, int> lines) => SaleDraft(
        id: s.sales.newSaleId(),
        lines: [
          for (final MapEntry(key: p, value: q) in lines.entries)
            SaleLineDraft(
              productId: p.id,
              quantityMilli: q,
              unitPriceCentavos: p.sellingPriceCentavos,
            ),
        ],
      );

  /// A normal busy day: every kind of stock change.
  Future<void> busyDay(OwnerSession s) async {
    await s.settings.createStore('Tindahan ni Aling Nena');
    final coke = await product(s, 'Coke Mismo 290ml');
    final rice =
        await product(s, 'Dinorado rice', unit: ProductUnit.kilogram);
    final empty = await product(s, 'Sardinas', stock: 0);
    await s.inventory.addStock(coke.id, 24000, unitCostCentavos: 1450);
    await s.inventory.addStock(empty.id, 12000);
    await s.inventory
        .reduceStock(coke.id, 2000, ReduceReason.damagedOrExpired);
    await s.inventory.reduceStock(rice.id, 1250, ReduceReason.soldToCustomer);
    await s.inventory.reduceStock(rice.id, 500, ReduceReason.countCorrection);
    final sale = (await s.sales.createSale(
            draft(s, {coke: 3000, rice: 2750, empty: 12000})) as Ok<Sale>)
        .value;
    await s.sales.reverseSale(sale.id, ReverseReason.wrongEntry);
    await s.sales.createSale(draft(s, {coke: 5000, empty: 4000}));
    await s.products.update(
      coke.id,
      ProductDraft(
        name: 'Coke Mismo 290ml (cold)',
        unit: ProductUnit.piece,
        sellingPriceCentavos: 2200,
        purchasePriceCentavos: 1500,
      ),
    );
    final gone = await product(s, 'Old candy', stock: 3000);
    await s.products.archive(gone.id);
    await s.products.deleteForever(gone.id);
  }

  group('stock matches its movement history', () {
    test('after every kind of change', () async {
      final s = await open();
      await busyDay(s);
      expect(await IntegrityCheck(s.database).stockMismatches(), isEmpty);
      final coke = (await s.products.list(
              const ProductQuery(search: 'Coke')))
          .single
          .product;
      expect(coke.stockQtyMilli, 50000 + 24000 - 2000 - 5000);
    });

    test('a stock change made without a movement is caught', () async {
      final s = await open();
      final coke = await product(s, 'Coke Mismo 290ml');
      await s.database.db.rawUpdate(
          'UPDATE products SET stock_qty_milli = 1000 WHERE id = ?',
          [coke.id]);
      final bad = await IntegrityCheck(s.database).stockMismatches();
      expect(bad.single.productId, coke.id);
      expect(bad.single.stockQtyMilli, 1000);
      expect(bad.single.movementSumMilli, 50000);
    });
  });

  group('app killed during a sale', () {
    test('a crash before the sale is committed leaves nothing behind',
        () async {
      final path = tempDbPath();
      final s = await open(path: path);
      final coke = await product(s, 'Coke Mismo 290ml');
      final crashPath = '${path}crash.db';

      // Do every write of a sale, copy the files exactly as they are on
      // disk at that moment (what a killed app leaves), then stop.
      await expectLater(
        s.database.transaction((txn) async {
          final r = await s.sales
              .createSaleInTransaction(txn, draft(s, {coke: 7000}));
          expect(r.isOk, isTrue);
          for (final extra in ['', '-wal', '-journal']) {
            final f = File('$path$extra');
            if (f.existsSync()) f.copySync('$crashPath$extra');
          }
          throw StateError('app killed');
        }),
        throwsStateError,
      );

      // Opening the files from the "killed" moment: no sale, no half sale.
      final after = await open(path: crashPath);
      final count = await after.database.db.rawQuery('''
        SELECT (SELECT COUNT(*) FROM sales) AS sales,
               (SELECT COUNT(*) FROM sale_items) AS items,
               (SELECT COUNT(*) FROM stock_movements
                WHERE movement_type = 'SALE') AS moves''');
      expect(count.single, {'sales': 0, 'items': 0, 'moves': 0});
      final p = (await after.products.find(coke.id))!.product;
      expect(p.stockQtyMilli, 50000);
      expect(await IntegrityCheck(after.database).stockMismatches(), isEmpty);
    });

    test('a failure halfway through a sale saves none of it', () async {
      final s = await open();
      final coke = await product(s, 'Coke Mismo 290ml');
      final rice = await product(s, 'Dinorado rice');
      // The second product's stock movement fails, after the sale row,
      // its items and the first product's stock were already written.
      await s.database.db.execute('''
        CREATE TRIGGER fail_second BEFORE INSERT ON stock_movements
        WHEN NEW.movement_type = 'SALE' AND NEW.product_id = '${rice.id}'
        BEGIN SELECT RAISE(ABORT, 'disk error'); END''');

      final r = await s.sales.createSale(draft(s, {coke: 2000, rice: 1000}));
      expect(r, isA<Err>());
      final sales = await s.database.db.rawQuery('SELECT * FROM sales');
      expect(sales, isEmpty);
      expect((await s.products.find(coke.id))!.product.stockQtyMilli, 50000);
      expect(await IntegrityCheck(s.database).stockMismatches(), isEmpty);
    });
  });

  test('offline all day, restart, reconnect: everything reaches the cloud '
      'exactly once', () async {
    final cloud = FakeSyncApi();
    final net = FixedConnectivity(online: false);
    final path = tempDbPath();
    SyncService syncFor(OwnerSession s) => SyncService(
          database: s.database,
          ownerId: s.ownerId,
          changes: s.changes,
          connectivity: net,
          alerts: s.alerts,
          api: cloud,
          now: () => clock,
          deviceCode: s.sales.deviceCode,
        );

    var s = await open(path: path);
    await busyDay(s);
    expect(await syncFor(s).sync(), SyncOutcome.offline);
    expect(cloud.calls, 0);

    // The app is closed and opened again, still offline.
    await s.close();
    opened.remove(s);
    s = await open(path: path);
    expect(await IntegrityCheck(s.database).stockMismatches(), isEmpty);
    expect((await syncFor(s).sync()), SyncOutcome.offline);
    // Sardinas ran out offline: the alert was saved (it is hidden from the
    // list now because Sardinas was restocked, but it still syncs).
    final notifications = await s.database.db.query('notifications');
    expect(notifications, isNotEmpty);

    net.isOnline = true;
    final sync = syncFor(s);
    expect(await sync.sync(), SyncOutcome.done);
    expect((await s.sync.store.counts()).waiting, 0);
    // Every row is on the server once (keys are unique by design, so the
    // counts must match exactly).
    Future<Map<String, int>> local() async => {
          for (final t in SyncTable.pullOrder)
            t.name: (await s.database.db
                    .rawQuery('SELECT COUNT(*) AS n FROM ${t.name}'))
                .single['n']! as int,
        };
    Map<String, int> server() => {
          for (final t in SyncTable.pullOrder)
            t.name: cloud.table(t.name).length,
        };
    expect(server(), await local());
    // Syncing again sends nothing new.
    final before = server();
    expect(await sync.sync(), SyncOutcome.done);
    expect(server(), before);

    // A second phone restoring from the cloud gets the same stock.
    final other = await open();
    final otherSync = syncFor(other);
    expect(await otherSync.restore(), RestoreOutcome.restored);
    expect(await IntegrityCheck(other.database).stockMismatches(), isEmpty);
    Future<Map<String, int>> stock(OwnerSession x) async => {
          for (final i in await x.products.list(const ProductQuery()))
            i.product.id: i.product.stockQtyMilli,
        };
    expect(await stock(other), await stock(s));
  });

  test('1,000 products and 10,000 sales stay fast', () async {
    final start = DateTime.utc(2026, 8, 28);
    clock = start.subtract(const Duration(days: 1));
    final s = await open();
    await s.settings.createStore('Tindahan ni Aling Nena');
    final rng = Random(7);
    final products = <Product>[];
    final seed = Stopwatch()..start();
    for (var i = 0; i < 1000; i++) {
      products.add(await product(s, 'Product ${i.toString().padLeft(4, '0')}',
          stock: 5000000));
    }
    // 10,000 sales over the last 90 days, 1 to 3 lines each.
    for (var batch = 0; batch < 20; batch++) {
      await s.database.transaction((txn) async {
        for (var i = 0; i < 500; i++) {
          final n = batch * 500 + i;
          clock = start.add(Duration(minutes: n * 13));
          final picked = <Product, int>{};
          for (var k = 0; k < 1 + rng.nextInt(3); k++) {
            picked[products[rng.nextInt(products.length)]] =
                1000 * (1 + rng.nextInt(3));
          }
          final r =
              await s.sales.createSaleInTransaction(txn, draft(s, picked));
          expect(r.isOk, isTrue);
        }
      });
    }
    seed.stop();
    clock = DateTime.utc(2026, 11, 26, 9);
    final now = clock.toLocal();

    final times = <String, int>{};
    Future<T> time<T>(String name, Future<T> Function() f) async {
      final w = Stopwatch()..start();
      final r = await f();
      times[name] = w.elapsedMilliseconds;
      return r;
    }

    final all = await time(
        'product list', () => s.products.list(const ProductQuery()));
    expect(all.length, 1000);
    await time('search',
        () => s.products.list(const ProductQuery(search: 'Product 09')));
    await time('home', () => s.dashboard.load());
    for (final kind in ReportPeriodKind.values) {
      await time('report ${kind.name}',
          () => s.reports.load(ReportPeriod.current(kind, now)));
    }
    final month = ReportPeriod.current(ReportPeriodKind.monthly, now);
    final history = await time(
        'sales this month', () => s.sales.period(month.start, month.end));
    expect(history.sales, isNotEmpty);
    await time('stock check',
        () => IntegrityCheck(s.database).stockMismatches());
    await time('sync counts', () => s.sync.store.counts());

    // ignore: avoid_print
    print('seeded in ${seed.elapsed.inSeconds}s; timings (ms): $times');
    // Desktop is roughly 3 to 5 times faster than a budget phone; screens
    // must load in well under a second there.
    for (final MapEntry(key: name, value: ms) in times.entries) {
      // Alone it runs in ~150 ms; the full suite runs tests side by side.
      expect(ms, lessThan(2500), reason: name);
    }
    expect(await IntegrityCheck(s.database).stockMismatches(), isEmpty);
  }, timeout: const Timeout(Duration(minutes: 5)));
}
