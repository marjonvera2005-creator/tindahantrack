import 'package:sqflite/sqflite.dart';

import '../../../models/enums.dart';
import '../../../models/product_query.dart';
import '../../../models/stock_movement.dart';

/// Stock movements are append-only: there is no update or delete here.
class StockMovementDao {
  const StockMovementDao();

  Future<void> insert(DatabaseExecutor db, StockMovement movement) =>
      db.insert(
        'stock_movements',
        movement.toRow(),
        conflictAlgorithm: ConflictAlgorithm.abort,
      );

  /// Newest first.
  Future<List<StockMovement>> forProduct(
    DatabaseExecutor db,
    String productId, {
    int limit = 20,
    int offset = 0,
  }) async {
    final rows = await db.query(
      'stock_movements',
      where: 'product_id = ?',
      whereArgs: [productId],
      orderBy: 'created_at DESC, rowid DESC',
      limit: limit,
      offset: offset,
    );
    return rows.map(StockMovement.fromRow).toList();
  }

  /// Latest movements across all products, newest first.
  Future<List<MovementListItem>> recent(
    DatabaseExecutor db,
    String ownerId, {
    int limit = 5,
  }) async {
    final rows = await db.rawQuery(
      '''
      SELECT m.*, p.name AS product_name, p.unit AS product_unit
      FROM stock_movements m
      JOIN products p ON p.id = m.product_id
      WHERE m.owner_id = ?
      ORDER BY m.created_at DESC, m.rowid DESC
      LIMIT ?
      ''',
      [ownerId, limit],
    );
    return [
      for (final r in rows)
        MovementListItem(
          StockMovement.fromRow(r),
          r['product_name']! as String,
          ProductUnit.fromCode(r['product_unit']! as String),
        ),
    ];
  }
}
