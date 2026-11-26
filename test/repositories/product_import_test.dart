import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:tindahantrack/core/utils/result.dart';
import 'package:tindahantrack/models/enums.dart';
import 'package:tindahantrack/models/product.dart';
import 'package:tindahantrack/models/product_query.dart';
import 'package:tindahantrack/repositories/integrity_check.dart';
import 'package:tindahantrack/repositories/product_import.dart';
import 'package:tindahantrack/repositories/product_repository.dart';

import '../helpers/db.dart';

void main() {
  group('parse', () {
    test('reads columns by name, quotes, BOM and units', () {
      final preview = ProductImport.parse(
        '﻿Name,Unit,Price,Category,Stock,Alert,Barcode,Cost\r\n'
        '"Head & Shoulders, Cool",sachets,9,Personal Care,24,5,,7.50\r\n'
        'Rice,kg,55,"Rice & Sugar",12.5,2,,\r\n'
        '\r\n'
        '"Coke ""Mismo""",bottles,"1,020",,,,4801981118502,\n',
      );
      expect(preview.problems, isEmpty);
      expect(preview.rows.length, 3);
      final hs = preview.rows[0];
      expect(hs.name, 'Head & Shoulders, Cool');
      expect(hs.unit, ProductUnit.sachet);
      expect(hs.sellingPriceCentavos, 900);
      expect(hs.purchasePriceCentavos, 750);
      expect(hs.stockMilli, 24000);
      expect(hs.minStockMilli, 5000);
      expect(preview.rows[1].stockMilli, 12500);
      expect(preview.rows[2].name, 'Coke "Mismo"');
      expect(preview.rows[2].sellingPriceCentavos, 102000);
      expect(preview.rows[2].barcode, '4801981118502');
      expect(preview.categories, {'Personal Care', 'Rice & Sugar'});
    });

    test('bad lines become problems with line numbers', () {
      final preview = ProductImport.parse(
        'name,unit,price\n'
        'Good,pcs,5\n'
        ',pcs,5\n'
        'Odd unit,liters,5\n'
        'No price,pcs,\n'
        'Half piece,pcs,5,\n',
      );
      expect(preview.rows.map((r) => r.name), ['Good', 'Half piece']);
      expect(preview.problems.map((e) => e.line), [3, 4, 5]);
    });

    test('a file without the header is refused', () {
      final preview = ProductImport.parse('Coke,bottles,20\n');
      expect(preview.rows, isEmpty);
      expect(preview.problems.single.line, 1);
    });

    test("the owner's product list reads cleanly", () {
      final file = File(p.join(
        Platform.environment['USERPROFILE'] ?? '',
        'TindahanTrack-backups',
        'kerlyn-products.csv',
      ));
      if (!file.existsSync()) return; // only on the developer's computer
      final preview = ProductImport.parse(file.readAsStringSync());
      expect(preview.problems, isEmpty);
      expect(preview.rows.length, 116);
      expect(preview.categories.length, 11);
    });
  });

  test('run: creates categories, keeps existing products, sets missing '
      'categories', () async {
    final s = await openTestSession();
    await s.settings.createStore('Tindahan ni Aling Nena');
    final milo = (await s.products.create(const ProductDraft(
      name: 'Milo',
      unit: ProductUnit.piece,
      sellingPriceCentavos: 1200,
      openingStockMilli: 19000,
    )) as Ok<Product>)
        .value;
    await s.categories.create('Drinks');

    final preview = ProductImport.parse(
      'name,category,unit,price,stock,barcode\n'
      'milo,Coffee & Milk,sachets,10,,\n'
      'Coca-Cola,Drinks,bottles,20,12,4801981118502\n'
      'Pepsi,drinks,bottles,20,,4801981118502\n'
      'Piattos,Snacks & Biscuits,packs,20,,\n',
    );
    var progress = 0;
    final result = await ProductImport(
      products: s.products,
      categories: s.categories,
    ).run(preview.rows, onProgress: (n) => progress = n);

    expect(progress, 4);
    expect(result.added, 2); // Coca-Cola, Piattos
    expect(result.categorized, 1); // Milo
    expect(result.problems.single.message, contains('barcode already used'));

    final cats = {
      for (final c in await s.categories.list()) c.category.name,
    };
    expect(cats, {'Drinks', 'Coffee & Milk', 'Snacks & Biscuits'});

    final miloNow = (await s.products.find(milo.id))!;
    expect(miloNow.categoryName, 'Coffee & Milk');
    expect(miloNow.product.sellingPriceCentavos, 1200); // price kept
    expect(miloNow.product.stockQtyMilli, 19000);

    final all = await s.products.list(const ProductQuery());
    expect(all.length, 3);
    final coke = all.firstWhere((i) => i.product.name == 'Coca-Cola');
    expect(coke.categoryName, 'Drinks');
    expect(coke.product.stockQtyMilli, 12000);
    expect(await IntegrityCheck(s.database).stockMismatches(), isEmpty);

    // Importing the same file again adds nothing.
    final again = await ProductImport(
      products: s.products,
      categories: s.categories,
    ).run(preview.rows);
    expect(again.added, 0);
    expect(again.skipped, containsAll(['Milo', 'Coca-Cola', 'Piattos']));
    await s.close();
  });
}
