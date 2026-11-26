import 'package:sqflite/sqflite.dart';

import '../../../models/sale.dart';

/// Sales and their items.
class SaleDao {
  const SaleDao();

  Future<Sale?> findById(DatabaseExecutor db, String id) async {
    final rows = await db.query('sales', where: 'id = ?', whereArgs: [id]);
    return rows.isEmpty ? null : Sale.fromRow(rows.first);
  }

  Future<int> update(DatabaseExecutor db, Sale sale) => db.update(
        'sales',
        sale.toRow(),
        where: 'id = ?',
        whereArgs: [sale.id],
      );

  /// Sales (any status) with [startMs] <= time < [endMs], newest first.
  Future<List<Sale>> between(
    DatabaseExecutor db,
    String ownerId,
    int startMs,
    int endMs,
  ) async {
    final rows = await db.query(
      'sales',
      where: 'owner_id = ? AND transaction_at >= ? AND transaction_at < ?',
      whereArgs: [ownerId, startMs, endMs],
      orderBy: 'transaction_at DESC, transaction_no DESC',
    );
    return rows.map(Sale.fromRow).toList();
  }

  Future<void> insert(DatabaseExecutor db, Sale sale) => db.insert(
        'sales',
        sale.toRow(),
        conflictAlgorithm: ConflictAlgorithm.abort,
      );

  Future<void> insertItem(DatabaseExecutor db, SaleItem item) => db.insert(
        'sale_items',
        item.toRow(),
        conflictAlgorithm: ConflictAlgorithm.abort,
      );

  /// Latest sales (any status), newest first.
  Future<List<Sale>> recent(
    DatabaseExecutor db,
    String ownerId, {
    int limit = 5,
  }) async {
    final rows = await db.query(
      'sales',
      where: 'owner_id = ?',
      whereArgs: [ownerId],
      orderBy: 'transaction_at DESC',
      limit: limit,
    );
    return rows.map(Sale.fromRow).toList();
  }

  /// Completed sales between [startMs] and [endMs]: count, revenue, and
  /// product cost (same rounding as line totals).
  Future<({int count, int totalCentavos, int costCentavos})> totals(
    DatabaseExecutor db,
    String ownerId,
    int startMs,
    int endMs,
  ) async {
    final sales = (await db.rawQuery(
      '''
      SELECT COUNT(*) AS n, COALESCE(SUM(total_centavos), 0) AS total
      FROM sales
      WHERE owner_id = ? AND status = 'completed'
        AND transaction_at >= ? AND transaction_at < ?
      ''',
      [ownerId, startMs, endMs],
    ))
        .first;
    final cost = (await db.rawQuery(
      '''
      SELECT COALESCE(SUM((i.unit_cost_centavos * i.quantity_milli + 500) / 1000), 0)
        AS cost
      FROM sale_items i
      JOIN sales s ON s.id = i.sale_id
      WHERE s.owner_id = ? AND s.status = 'completed'
        AND s.transaction_at >= ? AND s.transaction_at < ?
      ''',
      [ownerId, startMs, endMs],
    ))
        .first;
    return (
      count: sales['n']! as int,
      totalCentavos: sales['total']! as int,
      costCentavos: cost['cost']! as int,
    );
  }

  Future<List<SaleItem>> itemsFor(DatabaseExecutor db, String saleId) async {
    final rows = await db.query(
      'sale_items',
      where: 'sale_id = ?',
      whereArgs: [saleId],
      orderBy: 'created_at, product_name_snapshot',
    );
    return rows.map(SaleItem.fromRow).toList();
  }
}
