import 'package:flutter_test/flutter_test.dart';
import 'package:tindahantrack/core/utils/result.dart';
import 'package:tindahantrack/models/category.dart';
import 'package:tindahantrack/models/enums.dart';
import 'package:tindahantrack/models/product.dart';
import 'package:tindahantrack/models/sale.dart';
import 'package:tindahantrack/repositories/integrity_check.dart';
import 'package:tindahantrack/repositories/inventory_repository.dart';
import 'package:tindahantrack/repositories/product_repository.dart';
import 'package:tindahantrack/repositories/sales_repository.dart';
import 'package:tindahantrack/services/connectivity_service.dart';
import 'package:tindahantrack/services/local_notification_service.dart';
import 'package:tindahantrack/session/owner_session.dart';
import 'package:tindahantrack/sync/sync_service.dart';
import 'package:tindahantrack/sync/sync_tables.dart';

import '../helpers/db.dart';
import '../helpers/fake_sync_api.dart';

void main() {
  late FakeSyncApi cloud;
  late FixedConnectivity net;
  final opened = <OwnerSession>[];
  var clock = DateTime.utc(2026, 11, 26, 1);

  setUp(() {
    clock = DateTime.utc(2026, 11, 26, 1);
    cloud = FakeSyncApi();
    net = FixedConnectivity(online: true);
  });
  tearDown(() async {
    for (final s in opened) {
      await s.close();
    }
    opened.clear();
  });

  /// A phone: its own database, sync pointed at the fake cloud.
  /// Timers are not started; tests call sync() themselves.
  Future<(OwnerSession, SyncService)> phone({
    LocalNotificationService? notifier,
  }) async {
    final s = await openTestSession(now: () => clock, notifier: notifier);
    opened.add(s);
    final sync = SyncService(
      database: s.database,
      ownerId: s.ownerId,
      changes: s.changes,
      connectivity: net,
      alerts: s.alerts,
      api: cloud,
      now: () => clock,
      deviceCode: s.sales.deviceCode,
    );
    return (s, sync);
  }

  Future<Product> product(OwnerSession s, String name,
          {String? categoryId, int stock = 20000}) async =>
      (await s.products.create(ProductDraft(
        name: name,
        categoryId: categoryId,
        unit: ProductUnit.piece,
        sellingPriceCentavos: 1500,
        purchasePriceCentavos: 1100,
        openingStockMilli: stock,
        minStockMilli: 5000,
      )) as Ok<Product>)
          .value;

  /// A small store: settings, a category, two products, a sale, a reduce.
  Future<({Product canton, Product coke, Sale sale})> seed(
      OwnerSession s) async {
    await s.settings.createStore('Tindahan ni Aling Nena');
    final noodles =
        (await s.categories.create('Noodles') as Ok<Category>).value;
    final canton =
        await product(s, 'Lucky Me Pancit Canton', categoryId: noodles.id);
    final coke = await product(s, 'Coke Mismo 290ml');
    final sale = (await s.sales.createSale(SaleDraft(
      id: s.sales.newSaleId(),
      amountReceivedCentavos: 5000,
      lines: [
        SaleLineDraft(
            productId: canton.id, quantityMilli: 2000, unitPriceCentavos: 1500),
        SaleLineDraft(
            productId: coke.id, quantityMilli: 1000, unitPriceCentavos: 2000),
      ],
    )) as Ok<Sale>)
        .value;
    await s.inventory.reduceStock(coke.id, 1000, ReduceReason.damagedOrExpired);
    return (canton: canton, coke: coke, sale: sale);
  }

  Future<String?> status(OwnerSession s, String table, String key,
      {String keyName = 'id'}) async {
    final rows = await s.database.db
        .query(table, where: '$keyName = ?', whereArgs: [key]);
    return rows.single['sync_status'] as String?;
  }

  test('first sync uploads everything and marks it backed up', () async {
    final (s, sync) = await phone();
    final data = await seed(s);
    await sync.refreshCounts();
    expect(sync.waiting, greaterThan(0));

    expect(await sync.sync(), SyncOutcome.done);

    expect(cloud.table('settings'), hasLength(1));
    expect(cloud.table('categories'), hasLength(1));
    expect(cloud.table('products'), hasLength(2));
    expect(cloud.table('sales'), hasLength(1));
    expect(cloud.table('sale_items'), hasLength(2));
    // 2 opening stock + 2 sale + 1 damaged.
    expect(cloud.table('stock_movements'), hasLength(5));

    // Server format: ISO times, booleans, no phone-only columns.
    final p = cloud.table('products')[data.coke.id]!;
    expect(p['created_at'], '2026-11-26T01:00:00.000Z');
    expect(p.containsKey('sync_status'), isFalse);
    expect(cloud.table('settings').values.single['notify_low_stock'], isTrue);

    expect(sync.waiting, 0);
    expect(sync.lastBackup, clock);
    expect(await status(s, 'sales', data.sale.id), 'synced');
  });

  test('the same sale uploaded twice is one sale on the server', () async {
    final (s, sync) = await phone();
    final data = await seed(s);
    await sync.sync();

    // The answer was lost (signal dropped): the phone still thinks pending.
    await s.database.db.rawUpdate(
        "UPDATE sales SET sync_status = 'pending'");
    await s.database.db.rawUpdate(
        "UPDATE stock_movements SET sync_status = 'pending'");
    expect(await sync.sync(), SyncOutcome.done);

    expect(cloud.table('sales'), hasLength(1));
    expect(cloud.table('sale_items'), hasLength(2));
    expect(cloud.table('stock_movements'), hasLength(5));
    expect(await status(s, 'sales', data.sale.id), 'synced');
  });

  test('internet drops mid-sync: nothing lost, nothing doubled', () async {
    final (s, sync) = await phone();
    await seed(s);
    cloud.callsUntilOffline = 3; // settings, categories, products, then gone

    expect(await sync.sync(), SyncOutcome.offline);
    expect(cloud.table('products'), hasLength(2));
    expect(cloud.table('sales'), isEmpty);
    await sync.refreshCounts();
    expect(sync.waiting, greaterThan(0));
    expect(sync.lastBackup, isNull);

    cloud.callsUntilOffline = null;
    expect(await sync.sync(), SyncOutcome.done);
    expect(cloud.table('sales'), hasLength(1));
    expect(cloud.table('sale_items'), hasLength(2));
    expect(cloud.table('stock_movements'), hasLength(5));
    expect(sync.waiting, 0);
  });

  test('a row changed while uploading stays waiting for the next round',
      () async {
    final (s, sync) = await phone();
    await s.settings.createStore('Tindahan ni Aling Nena');
    final coke = await product(s, 'Coke Mismo 290ml');
    var once = true;
    cloud.afterPush = (table) async {
      if (!once || table != 'products') return;
      once = false;
      // Owner sells while the upload is on its way (version 1 -> 2).
      await s.inventory
          .reduceStock(coke.id, 1000, ReduceReason.damagedOrExpired);
    };

    await sync.sync();
    expect(await status(s, 'products', coke.id), 'pending');
    expect(cloud.table('products')[coke.id]!['version'], 1);

    await sync.sync();
    expect(await status(s, 'products', coke.id), 'synced');
    expect(cloud.table('products')[coke.id]!['stock_qty_milli'], 19000);
  });

  test('a refused row is marked failed; the rest still upload', () async {
    final (s, sync) = await phone();
    await s.settings.createStore('Tindahan ni Aling Nena');
    final good = await product(s, 'Coke Mismo 290ml');
    final bad = await product(s, 'Sprite 290ml');
    cloud.rejectKeys.add(bad.id);

    expect(await sync.sync(), SyncOutcome.done);
    expect(await status(s, 'products', good.id), 'synced');
    expect(await status(s, 'products', bad.id), 'failed');
    expect(sync.failed, greaterThanOrEqualTo(1));
    expect(sync.hasProblems, isTrue);
    final failed = await sync.failedRows();
    expect(failed.any((f) => f.label == 'Sprite 290ml'), isTrue);
    expect(failed.first.error, contains('constraint'));

    // Fixed on the server side: the next round sends it again.
    cloud.rejectKeys.clear();
    await sync.sync();
    expect(await status(s, 'products', bad.id), 'synced');
  });

  group('conflicts', () {
    Future<(OwnerSession, SyncService, Product)> conflicted() async {
      final (s, sync) = await phone();
      await s.settings.createStore('Tindahan ni Aling Nena');
      final coke = await product(s, 'Coke Mismo 290ml');
      await sync.sync();
      // Another phone changed the price in the cloud (version 3, P18)...
      cloud.table('products')[coke.id] = {
        ...cloud.table('products')[coke.id]!,
        'version': 3,
        'selling_price_centavos': 1800,
        'updated_at': '2026-11-26T03:00:00.000Z',
        'server_updated_at': '2026-11-26T03:00:00.000000Z',
      };
      // ...and this phone changed it differently (version 2, P17).
      await s.products.update(
        coke.id,
        ProductDraft(
          name: coke.name,
          unit: coke.unit,
          sellingPriceCentavos: 1700,
          purchasePriceCentavos: coke.purchasePriceCentavos,
          minStockMilli: coke.minStockMilli,
        ),
      );
      await sync.sync();
      return (s, sync, coke);
    }

    test('are saved for the owner, not overwritten', () async {
      final (s, sync, coke) = await conflicted();
      final conflicts = await sync.openConflicts();
      expect(conflicts, hasLength(1));
      expect(conflicts.single.table, SyncTable.products);
      expect(conflicts.single.local['selling_price_centavos'], 1700);
      expect(conflicts.single.remote['selling_price_centavos'], 1800);
      expect(sync.conflicts, 1);
      // The phone keeps its price until the owner chooses.
      expect((await s.products.find(coke.id))!.product.sellingPriceCentavos,
          1700);
      expect(await status(s, 'products', coke.id), 'pending');

      // Not re-sent every round while waiting for a choice.
      final before = cloud.calls;
      await sync.sync();
      expect(cloud.table('products')[coke.id]!['version'], 3);
      expect(cloud.calls, greaterThan(before));
    });

    test('"Keep cloud version" takes the cloud numbers', () async {
      final (s, sync, coke) = await conflicted();
      await sync.keepRemote((await sync.openConflicts()).single);
      final p = (await s.products.find(coke.id))!.product;
      expect(p.sellingPriceCentavos, 1800);
      expect(p.sync.version, 3);
      expect(await status(s, 'products', coke.id), 'synced');
      expect(await sync.openConflicts(), isEmpty);
    });

    test('"Keep this phone\'s version" wins the next upload', () async {
      final (s, sync, coke) = await conflicted();
      await sync.keepLocal((await sync.openConflicts()).single);
      await sync.sync();
      final server = cloud.table('products')[coke.id]!;
      expect(server['selling_price_centavos'], 1700);
      expect(server['version'], 4);
      expect(await status(s, 'products', coke.id), 'synced');
      expect(await sync.openConflicts(), isEmpty);
    });
  });

  test('restore on a new phone brings the whole store back, silently',
      () async {
    final (oldPhone, oldSync) = await phone();
    final data = await seed(oldPhone);
    // Sell Coke down to low stock so an alert exists in the cloud.
    await oldPhone.inventory
        .reduceStock(data.coke.id, 14000, ReduceReason.soldToCustomer);
    await oldPhone.alerts.evaluate();
    await oldSync.sync();

    final popups = SilentNotificationService();
    final (newPhone, newSync) = await phone(notifier: popups);
    expect(await newPhone.settings.load(), isNull);

    expect(await newSync.restore(), RestoreOutcome.restored);

    expect((await newPhone.settings.load())!.storeName,
        'Tindahan ni Aling Nena');
    final coke = (await newPhone.products.find(data.coke.id))!.product;
    expect(coke.stockQtyMilli, 4000);
    expect(coke.categoryId, isNull);
    final canton = (await newPhone.products.find(data.canton.id))!;
    expect(canton.categoryName, 'Noodles');
    final sale = await newPhone.sales.find(data.sale.id);
    expect(sale!.totalCentavos, 5000);
    expect(sale.changeCentavos, 0);
    expect(await newPhone.sales.items(data.sale.id), hasLength(2));
    expect(await newPhone.products.movements(data.coke.id), hasLength(4));
    expect(await newPhone.notifications.list(), hasLength(1));
    // Restored rows are already backed up, and no pop-ups fire.
    await newSync.refreshCounts();
    expect(newSync.waiting, 0);
    expect(popups.shown, isEmpty);
    // The new phone numbers its own sales with its own code.
    final next = (await newPhone.sales.createSale(SaleDraft(
      id: newPhone.sales.newSaleId(),
      lines: [
        SaleLineDraft(
            productId: data.canton.id,
            quantityMilli: 1000,
            unitPriceCentavos: 1500),
      ],
    )) as Ok<Sale>)
        .value;
    expect(next.transactionNo, '261126-${newPhone.sales.deviceCode}-001');
  });

  test('a new account with nothing in the cloud asks for a store name',
      () async {
    final (_, sync) = await phone();
    expect(await sync.restore(), RestoreOutcome.nothingInCloud);
  });

  test('offline: nothing is sent and the phone keeps working', () async {
    final (s, sync) = await phone();
    await seed(s);
    net.isOnline = false;
    expect(await sync.sync(), SyncOutcome.offline);
    expect(cloud.calls, 0);
    expect(await sync.restore(), RestoreOutcome.offline);
  });

  test('expired session: refreshed once, then the round continues', () async {
    final (s, sync) = await phone();
    await seed(s);
    cloud.expiredCalls = 1;
    expect(await sync.sync(), SyncOutcome.done);
    expect(cloud.refreshCalls, 1);
    expect(cloud.table('sales'), hasLength(1));
  });

  test('expired session that cannot refresh asks to sign in again',
      () async {
    final (s, sync) = await phone();
    await seed(s);
    cloud.expiredCalls = 5;
    cloud.refreshWorks = false;
    expect(await sync.sync(), SyncOutcome.signInNeeded);
    expect(sync.needsSignIn, isTrue);

    cloud.session = false;
    expect(await sync.sync(), SyncOutcome.signInNeeded);
  });

  test('sync is off when cloud settings are missing', () async {
    final s = await openTestSession();
    opened.add(s);
    expect(s.sync.enabled, isFalse);
    expect(await s.sync.sync(), SyncOutcome.disabled);
  });

  group('two phones on one account', () {
    /// Phone A sets up the store and uploads it; phone B restores it.
    Future<
        ({
          OwnerSession a,
          SyncService aSync,
          OwnerSession b,
          SyncService bSync,
          Product coke,
        })> twoPhones() async {
      final (a, aSync) = await phone();
      await a.settings.createStore('Kerlyn');
      final coke = await product(a, 'Coca-Cola', stock: 50000);
      expect(await aSync.sync(), SyncOutcome.done);
      final (b, bSync) = await phone();
      expect(await bSync.restore(), RestoreOutcome.restored);
      return (a: a, aSync: aSync, b: b, bSync: bSync, coke: coke);
    }

    Future<Sale> sell(OwnerSession s, Product p, int qty) async =>
        (await s.sales.createSale(SaleDraft(
          id: s.sales.newSaleId(),
          lines: [
            SaleLineDraft(
                productId: p.id, quantityMilli: qty, unitPriceCentavos: 1500),
          ],
        )) as Ok<Sale>)
            .value;

    Future<int> stockOn(OwnerSession s, Product p) async =>
        (await s.products.find(p.id))!.product.stockQtyMilli;

    test('each phone has its own receipt numbers; both sales arrive',
        () async {
      final x = await twoPhones();
      expect(x.a.sales.deviceCode, isNot(x.b.sales.deviceCode));
      final saleA = await sell(x.a, x.coke, 2000);
      final saleB = await sell(x.b, x.coke, 3000);
      expect(saleA.transactionNo, endsWith('-001'));
      expect(saleB.transactionNo, endsWith('-001'));
      expect(saleA.transactionNo, isNot(saleB.transactionNo));

      expect(await x.aSync.sync(), SyncOutcome.done);
      expect(await x.bSync.sync(), SyncOutcome.done);
      expect(await x.aSync.sync(), SyncOutcome.done);
      expect(cloud.table('sales'), hasLength(2));
      expect(await x.a.sales.find(saleB.id), isNotNull);
      expect(await x.b.sales.find(saleA.id), isNotNull);
      expect((await x.bSync.store.counts()).failed, 0);
    });

    test('a number the cloud already has is renumbered and sent', () async {
      final x = await twoPhones();
      final saleA = await sell(x.a, x.coke, 2000);
      expect(await x.aSync.sync(), SyncOutcome.done);
      // Phone B (an older version, or the same code by chance) made the
      // same number before hearing about phone A's sale.
      final saleB = await sell(x.b, x.coke, 3000);
      await x.b.database.db.rawUpdate(
          'UPDATE sales SET transaction_no = ? WHERE id = ?',
          [saleA.transactionNo, saleB.id]);

      expect(await x.bSync.sync(), SyncOutcome.done);
      final c = await x.bSync.store.counts();
      expect((c.waiting, c.failed), (0, 0));
      final renamed = (await x.b.sales.find(saleB.id))!.transactionNo;
      expect(renamed, isNot(saleA.transactionNo));
      expect(cloud.table('sales')[saleB.id]!['transaction_no'], renamed);
    });

    test('a sale from the other phone with a number used here (not sent '
        'yet) makes this phone renumber its own', () async {
      final x = await twoPhones();
      final saleB = await sell(x.b, x.coke, 3000);
      expect(await x.bSync.sync(), SyncOutcome.done);
      // Phone A was offline and used the same number.
      final saleA = await sell(x.a, x.coke, 2000);
      await x.a.database.db.rawUpdate(
          'UPDATE sales SET transaction_no = ? WHERE id = ?',
          [saleB.transactionNo, saleA.id]);

      expect(await x.aSync.sync(), SyncOutcome.done);
      expect((await x.a.sales.find(saleB.id))!.transactionNo,
          saleB.transactionNo);
      final mine = (await x.a.sales.find(saleA.id))!.transactionNo;
      expect(mine, isNot(saleB.transactionNo));
      expect(cloud.table('sales')[saleA.id]!['transaction_no'], mine);

      // Both phones end with the same stock: 50 - 3 - 2.
      expect(await x.bSync.sync(), SyncOutcome.done);
      expect(await stockOn(x.a, x.coke), 45000);
      expect(await stockOn(x.b, x.coke), 45000);
      // Both sold Coke: that is not a question for the owner.
      expect(await x.aSync.openConflicts(), isEmpty);
      expect(await x.bSync.openConflicts(), isEmpty);
      expect(cloud.table('products')[x.coke.id]!['stock_qty_milli'], 45000);
      for (final s in [x.a, x.b]) {
        expect(await IntegrityCheck(s.database).stockMismatches(), isEmpty);
      }
    });

    test('both phones sell the same product while offline', () async {
      final x = await twoPhones();
      net.isOnline = false;
      await sell(x.a, x.coke, 4000);
      await sell(x.b, x.coke, 6000);
      await x.b.inventory.addStock(x.coke.id, 24000);
      net.isOnline = true;
      for (final sync in [x.aSync, x.bSync, x.aSync]) {
        expect(await sync.sync(), SyncOutcome.done);
      }
      // 50 - 4 - 6 + 24 = 64 on both phones and in the cloud.
      expect(await stockOn(x.a, x.coke), 64000);
      expect(await stockOn(x.b, x.coke), 64000);
      expect(cloud.table('products')[x.coke.id]!['stock_qty_milli'], 64000);
      expect(await x.aSync.openConflicts(), isEmpty);
      expect(await x.bSync.openConflicts(), isEmpty);
    });
  });
}
