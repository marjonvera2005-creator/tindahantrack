import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:tindahantrack/core/database/app_database.dart';
import 'package:tindahantrack/core/database/migrations/migration_v1.dart';
import 'package:tindahantrack/core/utils/result.dart';
import 'package:tindahantrack/features/products/product_form_logic.dart';
import 'package:tindahantrack/models/enums.dart';
import 'package:tindahantrack/models/product.dart';
import 'package:tindahantrack/models/product_query.dart';
import 'package:tindahantrack/repositories/product_repository.dart';
import 'package:tindahantrack/session/owner_session.dart';

import '../helpers/db.dart';

void main() {
  group('database upgrade 1 -> 2', () {
    test('keeps existing products and adds an empty barcode', () async {
      final path = tempDbPath();
      final factory = testDbFactory();
      // A phone that still has the Phase 1-8 database (version 1).
      final old = await factory.openDatabase(
        path,
        options: OpenDatabaseOptions(
          version: 1,
          onCreate: (db, _) async {
            for (final sql in migrationV1) {
              await db.execute(sql);
            }
          },
        ),
      );
      await old.insert('profiles', {
        'id': testOwner.userId,
        'email': testOwner.email,
        'created_at': 0,
        'updated_at': 0,
      });
      await old.insert('products', {
        'id': 'p-coke',
        'owner_id': testOwner.userId,
        'name': 'Coke Mismo 290ml',
        'unit': 'bottle',
        'selling_price_centavos': 2000,
        'stock_qty_milli': 24000,
        'created_at': 0,
        'updated_at': 0,
      });
      await old.close();

      final upgraded =
          await AppDatabase.open(testOwner.userId, factory: factory, path: path);
      expect(await upgraded.db.getVersion(), AppDatabase.schemaVersion);
      final row = (await upgraded.db.query('products')).single;
      expect(row['name'], 'Coke Mismo 290ml');
      expect(row['stock_qty_milli'], 24000);
      expect(row.containsKey('barcode'), isTrue);
      expect(row['barcode'], isNull);
      await upgraded.close();
    });
  });

  group('product barcodes', () {
    late OwnerSession session;
    setUp(() async => session = await openTestSession());
    tearDown(() => session.close());

    Future<Result<Product>> create(String name, {String? barcode}) =>
        session.products.create(ProductDraft(
          name: name,
          unit: ProductUnit.bottle,
          sellingPriceCentavos: 2000,
          openingStockMilli: 10000,
          barcode: barcode,
        ));

    test('saved trimmed, found by scan and by search', () async {
      final p =
          (await create('Coke Mismo 290ml', barcode: ' 4801981118502 ')
              as Ok<Product>)
              .value;
      expect(p.barcode, '4801981118502');

      final found = await session.products.findByBarcode('4801981118502');
      expect(found!.id, p.id);
      expect(await session.products.findByBarcode('0000'), isNull);

      final search = await session.products
          .list(const ProductQuery(search: '4801981118502'));
      expect(search.single.product.id, p.id);
    });

    test('a barcode belongs to one product, even an archived one', () async {
      final coke =
          (await create('Coke Mismo 290ml', barcode: '4801981118502')
              as Ok<Product>)
              .value;
      final dup = await create('Sprite 290ml', barcode: '4801981118502');
      expect((dup as Err).detail, ProductRule.barcodeInUse);

      await session.products.archive(coke.id);
      final still = await create('Sprite 290ml', barcode: '4801981118502');
      expect((still as Err).detail, ProductRule.barcodeInUse);
    });

    test('editing keeps, changes or clears the barcode', () async {
      final p = (await create('Coke Mismo 290ml', barcode: '111')
              as Ok<Product>)
          .value;
      ProductDraft draft(String? code) => ProductDraft(
            name: p.name,
            unit: p.unit,
            sellingPriceCentavos: p.sellingPriceCentavos,
            barcode: code,
          );
      // Saving the same product with its own barcode is fine.
      expect(await session.products.update(p.id, draft('111')),
          isA<Ok<Product>>());
      final changed =
          (await session.products.update(p.id, draft('222')) as Ok<Product>)
              .value;
      expect(changed.barcode, '222');
      final cleared =
          (await session.products.update(p.id, draft('  ')) as Ok<Product>)
              .value;
      expect(cleared.barcode, isNull);
    });

    test('spaces inside a barcode are refused', () async {
      final r = await create('Coke Mismo 290ml', barcode: '4801 9811');
      expect((r as Err).detail, ProductRule.barcode);
    });
  });

  group('form check', () {
    test('a bad barcode shows on the barcode field', () {
      final check = checkProductForm(
        const ProductFormInput(
          name: 'Coke Mismo 290ml',
          unit: ProductUnit.bottle,
          sellingPrice: '20',
          barcode: 'abc def',
        ),
        creating: true,
      );
      expect(check.errors.keys, contains(ProductField.barcode));
    });

    test('an empty barcode is fine and saves as none', () {
      final check = checkProductForm(
        const ProductFormInput(
          name: 'Coke Mismo 290ml',
          unit: ProductUnit.bottle,
          sellingPrice: '20',
          barcode: '  ',
        ),
        creating: true,
      );
      expect(check.isValid, isTrue);
      expect(check.draft!.barcode, isNull);
    });
  });
}
