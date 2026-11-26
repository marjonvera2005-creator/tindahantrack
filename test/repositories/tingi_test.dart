import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:tindahantrack/core/database/app_database.dart';
import 'package:tindahantrack/core/database/migrations/migration_v1.dart';
import 'package:tindahantrack/core/database/migrations/migration_v2.dart';
import 'package:tindahantrack/core/utils/result.dart';
import 'package:tindahantrack/features/products/product_form_logic.dart';
import 'package:tindahantrack/models/enums.dart';
import 'package:tindahantrack/models/product.dart';
import 'package:tindahantrack/models/sale.dart';
import 'package:tindahantrack/repositories/product_repository.dart';
import 'package:tindahantrack/repositories/sales_repository.dart';
import 'package:tindahantrack/session/owner_session.dart';

import '../helpers/db.dart';

void main() {
  late OwnerSession s;
  setUp(() async => s = await openTestSession());
  tearDown(() => s.close());

  ProductDraft marlboro({String? name = 'pack', int? size = 20000, int? price}) =>
      ProductDraft(
        name: 'Marlboro Red',
        unit: ProductUnit.piece,
        sellingPriceCentavos: 1000, // P10 per stick
        openingStockMilli: 40000,
        packName: name,
        packSizeMilli: size,
        packPriceCentavos: price,
      );

  test('a pack is saved and read back', () async {
    final p = (await s.products.create(marlboro(price: 18000)) as Ok<Product>)
        .value;
    final read = (await s.products.find(p.id))!.product;
    expect(read.hasPack, isTrue);
    expect(read.packName, 'pack');
    expect(read.packSizeMilli, 20000);
    expect(read.packUnitPriceCentavos, 900); // P180 / 20
  });

  test('pack rules', () async {
    Future<String?> refused(ProductDraft d) async =>
        switch (await s.products.create(d)) {
          Err(:final detail) => detail,
          Ok() => null,
        };
    expect(await refused(marlboro(size: 1000)), ProductRule.pack); // 1 stick
    expect(await refused(marlboro(size: 2500)), ProductRule.pack); // half
    expect(await refused(marlboro(name: null)), ProductRule.pack);
    // P100 for 3 does not split into whole centavos.
    expect(
      await refused(marlboro(size: 3000, price: 10000)),
      ProductRule.packPrice,
    );
    expect(await refused(marlboro(size: 3000, price: 9900)), isNull);
  });

  test('editing other fields keeps the pack; turning it off clears it',
      () async {
    final p = (await s.products.create(marlboro(price: 18000)) as Ok<Product>)
        .value;
    await s.products.setBarcode(p.id, '4801234567890');
    var now = (await s.products.find(p.id))!.product;
    expect(now.packSizeMilli, 20000);
    expect(now.packPriceCentavos, 18000);

    await s.products.update(
      p.id,
      ProductDraft(
        name: p.name,
        unit: p.unit,
        sellingPriceCentavos: p.sellingPriceCentavos,
      ),
    );
    now = (await s.products.find(p.id))!.product;
    expect(now.hasPack, isFalse);
    expect(now.packPriceCentavos, isNull);
  });

  test('two packs sold at the pack price: stock in sticks', () async {
    final p = (await s.products.create(marlboro(price: 18000)) as Ok<Product>)
        .value;
    final sale = (await s.sales.createSale(SaleDraft(
      id: s.sales.newSaleId(),
      lines: [
        SaleLineDraft(
          productId: p.id,
          quantityMilli: 2 * p.packSizeMilli!,
          unitPriceCentavos: p.packUnitPriceCentavos!,
        ),
      ],
    )) as Ok<Sale>)
        .value;
    expect(sale.totalCentavos, 36000); // exactly 2 x P180
    expect((await s.products.find(p.id))!.product.stockQtyMilli, 0);
  });

  test('form: pack price that does not split is caught before saving', () {
    final check = checkProductForm(
      const ProductFormInput(
        name: 'Candy',
        unit: ProductUnit.piece,
        sellingPrice: '1',
        hasPack: true,
        packName: 'box',
        packSize: '3',
        packPrice: '100',
      ),
      creating: true,
    );
    expect(check.errors.keys, [ProductField.packPrice]);
    final ok = checkProductForm(
      const ProductFormInput(
        name: 'Candy',
        unit: ProductUnit.piece,
        sellingPrice: '1',
        hasPack: true,
        packName: 'box',
        packSize: '50',
        packPrice: '45',
      ),
      creating: true,
    );
    expect(ok.draft!.packSizeMilli, 50000);
    expect(ok.draft!.packPriceCentavos, 4500);
  });

  test('a phone on database version 2 upgrades and keeps its products',
      () async {
    final path = tempDbPath();
    final f = testDbFactory();
    final old = await f.openDatabase(path,
        options: OpenDatabaseOptions(
          version: 2,
          onCreate: (db, _) async {
            for (final st in [...migrationV1, ...migrationV2]) {
              await db.execute(st);
            }
          },
        ));
    await old.close();
    final db = await AppDatabase.open('owner-1', path: path, factory: f);
    expect(await db.db.getVersion(), AppDatabase.schemaVersion);
    final cols = {
      for (final r in await db.db.rawQuery('PRAGMA table_info(products)'))
        r['name'],
    };
    expect(cols, containsAll(['pack_name', 'pack_size_milli',
        'pack_price_centavos']));
    await db.close();
  });
}
