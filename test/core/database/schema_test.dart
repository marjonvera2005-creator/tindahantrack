import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:tindahantrack/core/database/app_database.dart';
import 'package:tindahantrack/core/database/daos/product_dao.dart';
import 'package:tindahantrack/core/database/daos/sale_dao.dart';
import 'package:tindahantrack/core/database/daos/stock_movement_dao.dart';
import 'package:tindahantrack/models/enums.dart';
import 'package:tindahantrack/models/product.dart';
import 'package:tindahantrack/models/sale.dart';
import 'package:tindahantrack/models/stock_movement.dart';
import 'package:tindahantrack/session/owner_session.dart';

import '../../helpers/db.dart';

final t0 = DateTime.utc(2026, 11, 25, 8);
const owner = '11111111-1111-4111-8111-111111111111';

Product product({
  String id = 'p-coke',
  ProductUnit unit = ProductUnit.bottle,
  int stock = 10000,
  int min = 2000,
  int price = 2000,
  String? categoryId,
}) =>
    Product(
      id: id,
      ownerId: owner,
      categoryId: categoryId,
      name: 'Coke Mismo 290ml',
      unit: unit,
      purchasePriceCentavos: 1500,
      sellingPriceCentavos: price,
      stockQtyMilli: stock,
      minStockMilli: min,
      createdAt: t0,
      updatedAt: t0,
    );

Sale sale({
  String id = 's-1',
  String no = '261125-001',
  int total = 6000,
  int? received,
  int? change,
  int items = 1,
}) =>
    Sale(
      id: id,
      ownerId: owner,
      transactionNo: no,
      transactionAt: t0,
      totalCentavos: total,
      amountReceivedCentavos: received,
      changeCentavos: change,
      itemCount: items,
      createdAt: t0,
      updatedAt: t0,
    );

SaleItem item({
  String id = 'i-1',
  String saleId = 's-1',
  String productId = 'p-coke',
  int qty = 3000,
  int price = 2000,
  int? subtotal,
}) =>
    SaleItem(
      id: id,
      saleId: saleId,
      ownerId: owner,
      productId: productId,
      productNameSnapshot: 'Coke Mismo 290ml',
      unitSnapshot: ProductUnit.bottle,
      quantityMilli: qty,
      unitPriceCentavos: price,
      unitCostCentavos: 1500,
      subtotalCentavos: subtotal ?? (price * qty + 500) ~/ 1000,
      createdAt: t0,
    );

StockMovement movement({
  String id = 'm-1',
  MovementType type = MovementType.restock,
  int change = 24000,
  int previous = 6000,
  int? next,
  String? saleId,
}) =>
    StockMovement(
      id: id,
      ownerId: owner,
      productId: 'p-coke',
      type: type,
      quantityChangeMilli: change,
      previousQtyMilli: previous,
      newQtyMilli: next ?? previous + change,
      saleId: saleId,
      createdAt: t0,
    );

Matcher get rejectedByDatabase => throwsA(isA<DatabaseException>());

void main() {
  late OwnerSession session;
  late Database db;
  const products = ProductDao();
  const sales = SaleDao();
  const movements = StockMovementDao();

  setUp(() async {
    session = await openTestSession();
    db = session.database.db;
  });

  tearDown(() => session.close());

  group('schema', () {
    test('creates every table at version 1 with foreign keys on', () async {
      final rows = await db.rawQuery(
        "SELECT name FROM sqlite_master WHERE type = 'table'",
      );
      final names = rows.map((r) => r['name']).toSet();
      for (final t in AppTable.values) {
        expect(names, contains(t.sqlName));
      }
      expect(await db.getVersion(), AppDatabase.schemaVersion);
      final fk = await db.rawQuery('PRAGMA foreign_keys');
      expect(fk.first.values.first, 1);
    });

    test('session creates the profile and a device id once', () async {
      final profile = await db.query('profiles');
      expect(profile, hasLength(1));
      expect(profile.first['email'], 'mila.santos@example.com');
      expect(session.deviceId, isNotEmpty);

      final path = session.database.path;
      final id = session.deviceId;
      await session.close();
      session = await openTestSession(path: path);
      db = session.database.db;
      expect(session.deviceId, id);
      expect(await db.query('profiles'), hasLength(1));
    });
  });

  group('products', () {
    test('valid product saves', () async {
      await products.insert(db, product());
      expect((await products.findById(db, 'p-coke'))?.stockQtyMilli, 10000);
    });

    test('stock can never be negative', () async {
      expect(() => products.insert(db, product(stock: -1000)),
          rejectedByDatabase);
    });

    test('pcs-type units cannot hold fractions; kg and g can', () async {
      expect(() => products.insert(db, product(stock: 1500)),
          rejectedByDatabase);
      expect(() => products.insert(db, product(min: 500)), rejectedByDatabase);
      await products.insert(
          db, product(id: 'p-rice', unit: ProductUnit.kilogram, stock: 1250));
      await products.insert(
          db, product(id: 'p-salt', unit: ProductUnit.gram, stock: 250500));
    });

    test('selling price must be more than zero', () async {
      expect(() => products.insert(db, product(price: 0)), rejectedByDatabase);
    });

    test('category must exist', () async {
      expect(() => products.insert(db, product(categoryId: 'missing')),
          rejectedByDatabase);
    });
  });

  group('stock movements', () {
    setUp(() => products.insert(db, product()));

    test('restock saves', () async {
      await movements.insert(db, movement());
      expect(await movements.forProduct(db, 'p-coke'), hasLength(1));
    });

    test('new stock must equal previous plus change', () async {
      expect(() => movements.insert(db, movement(next: 99000)),
          rejectedByDatabase);
    });

    test('a movement cannot leave stock below zero', () async {
      expect(
        () => movements.insert(
          db,
          movement(type: MovementType.adjustment, change: -7000, previous: 6000),
        ),
        rejectedByDatabase,
      );
    });

    test('direction must match the type', () async {
      expect(() => movements.insert(db, movement(change: -1000)),
          rejectedByDatabase);
      await sales.insert(db, sale());
      expect(
        () => movements.insert(
          db,
          movement(type: MovementType.sale, change: 1000, saleId: 's-1'),
        ),
        rejectedByDatabase,
      );
    });

    test('SALE needs a sale; RESTOCK must not have one', () async {
      expect(
        () => movements.insert(
            db, movement(type: MovementType.sale, change: -1000)),
        rejectedByDatabase,
      );
      await sales.insert(db, sale());
      expect(() => movements.insert(db, movement(saleId: 's-1')),
          rejectedByDatabase);
    });
  });

  group('sales', () {
    setUp(() => products.insert(db, product()));

    test('valid sale with cash and change saves', () async {
      await sales.insert(db, sale(received: 10000, change: 4000));
      await sales.insertItem(db, item());
      expect(await sales.itemsFor(db, 's-1'), hasLength(1));
    });

    test('change must equal cash received minus total', () async {
      expect(() => sales.insert(db, sale(received: 10000, change: 5000)),
          rejectedByDatabase);
    });

    test('cash received cannot be less than the total', () async {
      expect(() => sales.insert(db, sale(received: 5000, change: -1000)),
          rejectedByDatabase);
    });

    test('transaction numbers are unique', () async {
      await sales.insert(db, sale());
      expect(() => sales.insert(db, sale(id: 's-2')), rejectedByDatabase);
    });

    test('line subtotal must match price x quantity (rounded)', () async {
      await sales.insert(db, sale());
      expect(() => sales.insertItem(db, item(subtotal: 5999)),
          rejectedByDatabase);
    });

    test('kg line rounds half up like the app', () async {
      await products.insert(
          db, product(id: 'p-rice', unit: ProductUnit.kilogram, price: 5400));
      await sales.insert(db, sale(total: 1798));
      // 54.00/kg x 0.333 kg = 17.982 -> 17.98
      await sales.insertItem(
          db, item(productId: 'p-rice', qty: 333, price: 5400));
    });

    test('the same product appears once per sale', () async {
      await sales.insert(db, sale(total: 12000, items: 2));
      await sales.insertItem(db, item());
      expect(() => sales.insertItem(db, item(id: 'i-2')), rejectedByDatabase);
    });
  });

  group('transactions', () {
    setUp(() => products.insert(db, product()));

    test('a failure inside a transaction undoes everything in it', () async {
      Future<void> brokenSale() => session.database.transaction((txn) async {
            await sales.insert(txn, sale());
            await sales.insertItem(txn, item());
            await products.update(
              txn,
              product().copyWith(stockQtyMilli: 7000),
            );
            // Bad line: subtotal does not match, so the database refuses it.
            await sales.insertItem(
                txn, item(id: 'i-2', productId: 'p-coke', subtotal: 1));
          });

      await expectLater(brokenSale(), rejectedByDatabase);

      expect(await sales.findById(db, 's-1'), isNull);
      expect(await sales.itemsFor(db, 's-1'), isEmpty);
      expect((await products.findById(db, 'p-coke'))!.stockQtyMilli, 10000);
    });
  });
}
