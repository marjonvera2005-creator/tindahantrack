import 'package:flutter_test/flutter_test.dart';
import 'package:tindahantrack/core/database/app_database.dart';
import 'package:tindahantrack/core/database/daos/product_dao.dart';
import 'package:tindahantrack/core/utils/result.dart';
import 'package:tindahantrack/models/category.dart';
import 'package:tindahantrack/models/enums.dart';
import 'package:tindahantrack/models/product.dart';
import 'package:tindahantrack/models/sync_fields.dart';
import 'package:tindahantrack/session/owner_session.dart';

import '../helpers/db.dart';

void main() {
  late OwnerSession session;
  final t0 = DateTime.utc(2026, 11, 25, 8);

  setUp(() async => session = await openTestSession(now: () => t0));
  tearDown(() => session.close());

  Future<Category> make(String name) async =>
      (await session.categories.create(name) as Ok<Category>).value;

  Future<void> addProduct(String id, String categoryId) =>
      const ProductDao().insert(
        session.database.db,
        Product(
          id: id,
          ownerId: session.ownerId,
          categoryId: categoryId,
          name: 'Product $id',
          unit: ProductUnit.piece,
          sellingPriceCentavos: 1000,
          createdAt: t0,
          updatedAt: t0,
          // Pretend it was already uploaded, to check it becomes pending.
          sync: const SyncFields(status: SyncStatus.synced),
        ),
      );

  test('creates and lists categories A to Z with product counts', () async {
    final drinks = await make('Drinks');
    await make('canned goods');
    await addProduct('p1', drinks.id);

    final list = await session.categories.list();
    expect(list.map((c) => c.category.name), ['canned goods', 'Drinks']);
    expect(list.last.productCount, 1);
  });

  test('names are unique ignoring case and extra spaces', () async {
    await make('Drinks');
    final dup = await session.categories.create('  drinks ');
    expect((dup as Err).failure, AppFailure.duplicateName);
  });

  test('empty and too-long names are refused', () async {
    expect((await session.categories.create(' ') as Err).failure,
        AppFailure.invalidInput);
    expect((await session.categories.create('x' * 41) as Err).failure,
        AppFailure.invalidInput);
  });

  test('rename checks duplicates and bumps the version', () async {
    final a = await make('Drinks');
    await make('Snacks');
    expect((await session.categories.rename(a.id, 'snacks') as Err).failure,
        AppFailure.duplicateName);

    final renamed =
        (await session.categories.rename(a.id, 'Softdrinks') as Ok).value;
    expect(renamed.name, 'Softdrinks');
    expect(renamed.sync.version, 2);
  });

  test('delete is soft, moves products out, and is one transaction',
      () async {
    final drinks = await make('Drinks');
    await addProduct('p1', drinks.id);
    await addProduct('p2', drinks.id);

    final changed = <Set<AppTable>>[];
    final sub = session.changes.changes.listen(changed.add);

    final moved = await session.categories.delete(drinks.id);
    expect((moved as Ok).value, 2);

    // Still in the table (soft delete), but hidden from the list.
    final row = (await session.database.db
            .query('categories', where: 'id = ?', whereArgs: [drinks.id]))
        .single;
    expect(row['deleted_at'], isNotNull);
    expect(row['version'], 2);
    expect(row['sync_status'], 'pending');
    expect(await session.categories.list(), isEmpty);

    // Products are uncategorized and marked for upload.
    final p1 = await const ProductDao().findById(session.database.db, 'p1');
    expect(p1!.categoryId, isNull);
    expect(p1.sync.version, 2);
    expect(p1.sync.status, SyncStatus.pending);

    // The same name can be used again after deletion.
    expect(await session.categories.create('Drinks'), isA<Ok<Category>>());

    await Future<void>.delayed(Duration.zero);
    expect(changed.first, {AppTable.categories, AppTable.products});
    await sub.cancel();
  });

  test('deleting twice reports notFound', () async {
    final c = await make('Drinks');
    await session.categories.delete(c.id);
    expect((await session.categories.delete(c.id) as Err).failure,
        AppFailure.notFound);
  });
}
