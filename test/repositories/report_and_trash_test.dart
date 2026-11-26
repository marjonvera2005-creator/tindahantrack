import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:tindahantrack/core/utils/result.dart';
import 'package:tindahantrack/models/enums.dart';
import 'package:tindahantrack/models/product.dart';
import 'package:tindahantrack/models/product_query.dart';
import 'package:tindahantrack/models/sale.dart';
import 'package:tindahantrack/providers/session_provider.dart';
import 'package:tindahantrack/repositories/product_repository.dart';
import 'package:tindahantrack/repositories/report_repository.dart';
import 'package:tindahantrack/repositories/sales_repository.dart';
import 'package:tindahantrack/services/backup_service.dart';
import 'package:tindahantrack/session/owner_session.dart';

import '../helpers/db.dart';
import '../helpers/fakes.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('report periods (weeks start Monday)', () {
    // Thursday, Nov 26, 2026, 9:00 local.
    final now = DateTime(2026, 11, 26, 9);

    test('daily, weekly and monthly ranges and labels', () {
      final day = ReportPeriod.current(ReportPeriodKind.daily, now);
      expect(day.start, DateTime(2026, 11, 26));
      expect(day.label(now), 'Today');
      expect(day.previous.label(now), 'Yesterday');
      expect(day.bucketCount, 24);

      final week = ReportPeriod.current(ReportPeriodKind.weekly, now);
      expect(week.start, DateTime(2026, 11, 23)); // Monday
      expect(week.end, DateTime(2026, 11, 30));
      expect(week.label(now), 'Nov 23 to Nov 29');
      expect(week.bucketLabel(0), 'Mon');
      expect(week.previous.start, DateTime(2026, 11, 16));

      final month = ReportPeriod.current(ReportPeriodKind.monthly, now);
      expect(month.label(now), 'November 2026');
      expect(month.bucketCount, 30);
      expect(month.next.label(now), 'December 2026');
      expect(month.isCurrentOrLater(now), isTrue);
      expect(month.previous.isCurrentOrLater(now), isFalse);
      expect(
        ReportPeriod.current(ReportPeriodKind.monthly, DateTime(2028, 2, 3))
            .bucketCount,
        29,
      );
    });
  });

  group('reports', () {
    late OwnerSession session;
    var clock = DateTime(2026, 11, 26, 9).toUtc();
    setUp(() async {
      clock = DateTime(2026, 11, 26, 9).toUtc();
      session = await openTestSession(now: () => clock);
    });
    tearDown(() => session.close());

    Future<Product> product(String name, ProductUnit unit,
            {int selling = 2000, int cost = 1500, int stock = 50000}) async =>
        (await session.products.create(ProductDraft(
          name: name,
          unit: unit,
          sellingPriceCentavos: selling,
          purchasePriceCentavos: cost,
          openingStockMilli: stock,
        )) as Ok<Product>)
            .value;

    Future<Sale> sell(Product p, int qtyMilli) async =>
        (await session.sales.createSale(SaleDraft(
          id: session.sales.newSaleId(),
          lines: [
            SaleLineDraft(
              productId: p.id,
              quantityMilli: qtyMilli,
              unitPriceCentavos: p.sellingPriceCentavos,
            ),
          ],
        )) as Ok<Sale>)
            .value;

    test('totals, chart, best sellers and inventory value', () async {
      final coke = await product('Coke Mismo 290ml', ProductUnit.bottle);
      final rice = await product('Dinorado rice', ProductUnit.kilogram,
          selling: 5400, cost: 4800);
      final candy = await product('Mentos', ProductUnit.piece,
          selling: 200, cost: 0, stock: 100000);

      await sell(coke, 3000); // 9 AM: 60.00
      clock = DateTime(2026, 11, 26, 14, 30).toUtc();
      await sell(rice, 2500); // 2 PM: 135.00
      final mistake = await sell(candy, 10000); // 20.00, reversed below
      await session.sales.reverseSale(mistake.id, ReverseReason.wrongEntry);
      await sell(candy, 5000); // 10.00

      final now = DateTime(2026, 11, 26, 18);
      final data = await session.reports
          .load(ReportPeriod.current(ReportPeriodKind.daily, now));

      expect(data.revenueCentavos, 6000 + 13500 + 1000);
      expect(data.saleCount, 3);
      expect(data.costCentavos, 4500 + 12000 + 0);
      expect(data.profitCentavos, 20500 - 16500);
      expect(data.buckets[9], 6000);
      expect(data.buckets[14], 14500);
      expect(data.buckets.fold(0, (a, b) => a + b), 20500);

      expect(data.topByRevenue.map((b) => b.name),
          ['Dinorado rice', 'Coke Mismo 290ml', 'Mentos']);
      final mentos = data.bestSellers.firstWhere((b) => b.name == 'Mentos');
      expect(mentos.quantityMilli, 5000); // reversed sale not counted
      expect(data.topByQuantity.keys.toSet(), {
        ProductUnit.bottle,
        ProductUnit.kilogram,
        ProductUnit.piece,
      });

      // Stock now: coke 47, rice 47.5 kg, mentos 95 (no cost).
      expect(data.inventory.atCostCentavos, 47 * 1500 + 47 * 4800 + 4800 ~/ 2);
      expect(data.inventory.atPriceCentavos,
          47 * 2000 + 47 * 5400 + 5400 ~/ 2 + 95 * 200);
      expect(data.inventory.productsWithoutCost, 1);
      expect((await session.reports.productsWithoutCost()).single.name,
          'Mentos');

      final yesterday = await session.reports.load(
          ReportPeriod.current(ReportPeriodKind.daily, now).previous);
      expect(yesterday.revenueCentavos, 0);
      expect(yesterday.margin, isNull);
    });
  });

  group('trash', () {
    late OwnerSession session;
    setUp(() async => session = await openTestSession());
    tearDown(() => session.close());

    Future<Product> product(String name, {String? barcode}) async =>
        (await session.products.create(ProductDraft(
          name: name,
          unit: ProductUnit.bottle,
          sellingPriceCentavos: 2000,
          barcode: barcode,
        )) as Ok<Product>)
            .value;

    Future<List<String>> names(ProductStatus status) async => [
          for (final i in await session.products
              .list(ProductQuery(status: status)))
            i.product.name,
        ];

    test('delete moves to Trash; restore brings it back', () async {
      final p = await product('Coke Mismo 290ml');
      await session.products.archive(p.id);
      expect(await names(ProductStatus.active), isEmpty);
      expect(await names(ProductStatus.archived), ['Coke Mismo 290ml']);
      await session.products.restore(p.id);
      expect(await names(ProductStatus.active), ['Coke Mismo 290ml']);
    });

    test('delete forever: only from the Trash, then gone everywhere',
        () async {
      final p = await product('Coke Mismo 290ml', barcode: '4801981118502');
      final notInTrash = await session.products.deleteForever(p.id);
      expect((notInTrash as Err).failure, AppFailure.invalidInput);

      await session.products.archive(p.id);
      final r = await session.products.deleteForever(p.id);
      final gone = (r as Ok<Product>).value;
      expect(gone.deletedAt, isNotNull);
      expect(gone.sync.status, SyncStatus.pending);
      expect(await names(ProductStatus.archived), isEmpty);
      expect(await names(ProductStatus.active), isEmpty);

      // Its name and barcode can be used again.
      final again = await session.products.create(const ProductDraft(
        name: 'Coke Mismo 290ml',
        unit: ProductUnit.bottle,
        sellingPriceCentavos: 2000,
        barcode: '4801981118502',
      ));
      expect(again.isOk, isTrue);
      expect(await session.products.deleteForever(p.id), isA<Err>());
    });

    test('empty Trash deletes everything in it', () async {
      for (final n in ['A', 'B', 'C']) {
        await session.products.archive((await product(n)).id);
      }
      await product('Keep me');
      final r = await session.products.emptyTrash();
      expect((r as Ok<int>).value, 3);
      expect(await names(ProductStatus.archived), isEmpty);
      expect(await names(ProductStatus.active), ['Keep me']);
    });
  });

  group('backup file', () {
    late Directory dir;
    late BackupService backups;
    setUp(() {
      dir = Directory.systemTemp.createTempSync('tt_backups_');
      backups = BackupService(
        factory: testDbFactory(),
        backupsDir: () async => dir,
        tempDir: () async => dir,
        now: () => DateTime(2026, 11, 26, 14, 5),
      );
    });

    test('save, check, and refuse wrong or broken files', () async {
      final s = await openTestSession();
      await s.settings.createStore('Tindahan ni Aling Nena');
      final file = await backups.create(s.database);
      await s.close();

      expect(p.basename(file.path), 'tindahantrack-backup-20261126-1405.db');
      expect(await backups.check(file.path, testOwner.userId), isNull);
      expect(await backups.check(file.path, 'someone-else'),
          BackupProblem.wrongAccount);

      final text = File(p.join(dir.path, 'notes.txt'))
        ..writeAsStringSync('hello, this is not a database');
      expect(await backups.check(text.path, testOwner.userId),
          BackupProblem.notBackup);

      final future = File(p.join(dir.path, 'future.db'));
      await file.copy(future.path);
      final db = await testDbFactory().openDatabase(future.path);
      await db.execute('PRAGMA user_version = 99');
      await db.close();
      expect(await backups.check(future.path, testOwner.userId),
          BackupProblem.tooNew);
    });

    test('restore replaces the data and keeps a safety copy', () async {
      final app = TestApp.create();
      await app.init();
      await app.auth.signIn('mila.santos@example.com', 'pw12345678');
      for (var i = 0; i < 200 && app.session.state != SessionState.ready; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 5));
      }
      await app.session.createStore('Tindahan ni Aling Nena');
      final products = app.session.session.products;
      await products.create(const ProductDraft(
        name: 'Coke Mismo 290ml',
        unit: ProductUnit.bottle,
        sellingPriceCentavos: 2000,
      ));
      final backup = await backups.create(app.session.session.database);

      // After the backup, a product is added that the backup doesn't have.
      await app.session.session.products.create(const ProductDraft(
        name: 'Added later',
        unit: ProductUnit.bottle,
        sellingPriceCentavos: 1000,
      ));

      final problem = await app.session.restoreFromFile(backup.path, backups);
      expect(problem, isNull);
      expect(app.session.state, SessionState.ready);
      final names = [
        for (final i in await app.session.session.products
            .list(const ProductQuery()))
          i.product.name,
      ];
      expect(names, ['Coke Mismo 290ml']);
      expect(app.session.settings?.storeName, 'Tindahan ni Aling Nena');
      // The data from before the restore was saved first.
      expect(
        dir.listSync().any(
          (f) => p.basename(f.path).startsWith('tindahantrack-before-restore'),
        ),
        isTrue,
      );
      await app.session.session.close();
    });
  });
}
