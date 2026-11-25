import 'package:sqflite/sqflite.dart';

import '../../../models/category.dart';

class CategoryDao {
  const CategoryDao();

  Future<Category?> findById(DatabaseExecutor db, String id) async {
    final rows =
        await db.query('categories', where: 'id = ?', whereArgs: [id]);
    return rows.isEmpty ? null : Category.fromRow(rows.first);
  }

  /// Categories not deleted, A to Z, with their active product counts.
  Future<List<CategoryWithCount>> listActiveWithCounts(
    DatabaseExecutor db,
    String ownerId,
  ) async {
    final rows = await db.rawQuery(
      '''
      SELECT c.*,
        (SELECT COUNT(*) FROM products p
          WHERE p.category_id = c.id
            AND p.status = 'active' AND p.deleted_at IS NULL) AS product_count
      FROM categories c
      WHERE c.owner_id = ? AND c.deleted_at IS NULL
      ORDER BY c.name COLLATE NOCASE
      ''',
      [ownerId],
    );
    return [
      for (final r in rows)
        CategoryWithCount(Category.fromRow(r), r['product_count']! as int),
    ];
  }

  /// True if an active category already uses [name] (case-insensitive).
  Future<bool> activeNameExists(
    DatabaseExecutor db,
    String ownerId,
    String name, {
    String? excludeId,
  }) async {
    final rows = await db.rawQuery(
      '''
      SELECT 1 FROM categories
      WHERE owner_id = ? AND deleted_at IS NULL
        AND name = ? COLLATE NOCASE
        AND (? IS NULL OR id <> ?)
      LIMIT 1
      ''',
      [ownerId, name, excludeId, excludeId],
    );
    return rows.isNotEmpty;
  }

  Future<void> insert(DatabaseExecutor db, Category category) => db.insert(
        'categories',
        category.toRow(),
        conflictAlgorithm: ConflictAlgorithm.abort,
      );

  Future<int> update(DatabaseExecutor db, Category category) => db.update(
        'categories',
        category.toRow(),
        where: 'id = ?',
        whereArgs: [category.id],
      );
}
