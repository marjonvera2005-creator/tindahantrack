import 'package:flutter_test/flutter_test.dart';
import 'package:tindahantrack/core/database/app_database.dart';
import 'package:tindahantrack/core/utils/result.dart';
import 'package:tindahantrack/models/category.dart';
import 'package:tindahantrack/models/enums.dart';
import 'package:tindahantrack/models/product.dart';
import 'package:tindahantrack/models/product_query.dart';
import 'package:tindahantrack/repositories/product_repository.dart';
import 'package:tindahantrack/session/owner_session.dart';

import '../helpers/db.dart';

void main() {
  late OwnerSession session;
  var clock = DateTime.utc(2026, 11, 26, 1);

  setUp(() async {
    clock = DateTime.utc(2026, 11, 26, 1);
    session = await openTestSession(now: () => clock);
  });
  tearDown(() => session.close());

  ProductDraft draft({
    String name = 'Coke Mismo 290ml',
    ProductUnit unit = ProductUnit.bottle,
    int selling = 2000,
    int purchase = 1500,
    int opening = 0,
    int min = 0,
    String? categoryId,
  }) =>
      ProductDraft(
        name: name,
        unit: unit,
        sellingPriceCentavos: selling,
        purchasePriceCentavos: purchase,
        openingStockMilli: opening,
        minStockMilli: min,
        categoryId: categoryId,
      );

  Future<Product> create(ProductDraft d) async =>
      (await session.products.create(d) as Ok<Product>).value;

  test('create with opening stock saves product and one movement together',
      () async {
    final changes = <Set<AppTable>>[];
    final sub = session.changes.changes.listen(changes.add);

    final p = await create(draft(opening: 24000, min: 6000));
    expect(p.stockQtyMilli, 24000);
    expect(p.sync.status, SyncStatus.pending);

    final moves = await session.products.movements(p.id);
    expect(moves, hasLength(1));
    expect(moves.single.type, MovementType.adjustment);
    expect(moves.single.reason, ProductRepository.openingStockReason);
    expect(moves.single.previousQtyMilli, 0);
    expect(moves.single.newQtyMilli, 24000);
    expect(moves.single.unitCostCentavos, 1500);

    await Future<void>.delayed(Duration.zero);
    expect(changes.single, {AppTable.products, AppTable.stockMovements});
    await sub.cancel();
  });

  test('zero opening stock records no movement', () async {
    final p = await create(draft());
    expect(await session.products.movements(p.id), isEmpty);
  });

  test('refuses bad drafts with the broken rule', () async {
    Future<String?> rule(ProductDraft d) async =>
        (await session.products.create(d) as Err).detail;

    expect(await rule(draft(name: '  ')), ProductRule.name);
    expect(await rule(draft(name: 'x' * 81)), ProductRule.name);
    expect(await rule(draft(selling: 0)), ProductRule.sellingPrice);
    expect(await rule(draft(purchase: -1)), ProductRule.purchasePrice);
    expect(await rule(draft(opening: 1500)), ProductRule.quantity); // 1.5 bottles
    expect(await rule(draft(min: 500)), ProductRule.quantity);
    expect(await rule(draft(categoryId: 'missing')), ProductRule.category);
    expect(await session.products.list(const ProductQuery()), isEmpty);
  });

  test('kg products accept decimal stock', () async {
    final rice = await create(draft(
        name: 'Dinorado rice', unit: ProductUnit.kilogram, opening: 12500));
    expect(rice.stockQtyMilli, 12500);
  });

  test('update edits details, never stock, and bumps the version', () async {
    final p = await create(draft(opening: 24000));
    clock = clock.add(const Duration(hours: 1));
    final updated = (await session.products.update(
      p.id,
      draft(name: 'Coke Mismo', selling: 2200, opening: 99000, min: 5000),
    ) as Ok<Product>)
        .value;
    expect(updated.name, 'Coke Mismo');
    expect(updated.sellingPriceCentavos, 2200);
    expect(updated.minStockMilli, 5000);
    expect(updated.stockQtyMilli, 24000); // unchanged
    expect(updated.sync.version, 2);
    expect(updated.updatedAt, clock);
  });

  test('a fractional stock blocks switching to a whole-number unit', () async {
    final rice = await create(draft(
        name: 'Dinorado rice', unit: ProductUnit.kilogram, opening: 1500));
    final result = await session.products
        .update(rice.id, draft(name: 'Dinorado rice', unit: ProductUnit.pack));
    expect((result as Err).detail, ProductRule.unitHasFraction);
  });

  test('archive hides from active list and counts; restore brings it back',
      () async {
    final p = await create(draft(opening: 24000));
    await session.products.archive(p.id);

    expect(await session.products.list(const ProductQuery()), isEmpty);
    final archived = await session.products
        .list(const ProductQuery(status: ProductStatus.archived));
    expect(archived.single.product.id, p.id);
    expect((await session.dashboard.load()).activeProducts, 0);
    // History is kept.
    expect(await session.products.movements(p.id), hasLength(1));

    await session.products.restore(p.id);
    expect(await session.products.list(const ProductQuery()), hasLength(1));
  });

  group('list', () {
    late Category drinks;

    setUp(() async {
      drinks = (await session.categories.create('Drinks') as Ok<Category>).value;
      await create(draft(name: 'Coke Mismo 290ml', opening: 30000, min: 6000,
          categoryId: drinks.id)); // available
      await create(draft(name: 'Royal 237ml', opening: 4000, min: 6000,
          categoryId: drinks.id)); // low
      await create(draft(name: 'Lucky Me Pancit Canton', unit: ProductUnit.pack,
          opening: 0, min: 10000)); // out
      await create(draft(name: '100% Pure Honey', opening: 2000)); // available
    });

    Future<List<String>> names(ProductQuery q) async =>
        (await session.products.list(q)).map((i) => i.product.name).toList();

    test('orders out of stock, then low, then A to Z', () async {
      expect(await names(const ProductQuery()), [
        'Lucky Me Pancit Canton',
        'Royal 237ml',
        '100% Pure Honey',
        'Coke Mismo 290ml',
      ]);
    });

    test('stock filters', () async {
      expect(await names(const ProductQuery(stock: StockFilter.out)),
          ['Lucky Me Pancit Canton']);
      expect(await names(const ProductQuery(stock: StockFilter.low)),
          ['Royal 237ml']);
      expect(await names(const ProductQuery(stock: StockFilter.available)),
          ['100% Pure Honey', 'Coke Mismo 290ml']);
    });

    test('search ignores case and treats % and _ as plain text', () async {
      expect(await names(const ProductQuery(search: 'COKE')),
          ['Coke Mismo 290ml']);
      expect(await names(const ProductQuery(search: '100%')),
          ['100% Pure Honey']);
      expect(await names(const ProductQuery(search: '%')),
          ['100% Pure Honey']);
      expect(await names(const ProductQuery(search: '_')), isEmpty);
    });

    test('category filters include Uncategorized', () async {
      expect(await names(ProductQuery(category: InCategory(drinks.id))),
          ['Royal 237ml', 'Coke Mismo 290ml']);
      expect(await names(const ProductQuery(category: Uncategorized())),
          ['Lucky Me Pancit Canton', '100% Pure Honey']);
    });

    test('list rows carry the category name', () async {
      final rows = await session.products
          .list(const ProductQuery(search: 'Royal'));
      expect(rows.single.categoryName, 'Drinks');
    });

    test('dashboard counts match the list', () async {
      final s = await session.dashboard.load();
      expect(s.activeProducts, 4);
      expect(s.lowStock, 1);
      expect(s.outOfStock, 1);
      expect(s.todaySalesCentavos, 0);
      expect(s.recentMovements, hasLength(3)); // three had opening stock
      expect(s.recentMovements.first.productName, isNotEmpty);
    });

    test('nameInUse ignores case and the product itself', () async {
      expect(await session.products.nameInUse('royal 237ML'), isTrue);
      final royal =
          (await session.products.list(const ProductQuery(search: 'Royal')))
              .single
              .product;
      expect(await session.products.nameInUse('Royal 237ml',
          excludeId: royal.id), isFalse);
    });
  });
}
