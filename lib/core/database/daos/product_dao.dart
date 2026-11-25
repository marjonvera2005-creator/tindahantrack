import 'package:sqflite/sqflite.dart';

import '../../../models/enums.dart';
import '../../../models/product.dart';
import '../../../models/product_query.dart';
import '../db_values.dart';

/// Product queries.
class ProductDao {
  const ProductDao();

  // Shared SQL piece: 0 = out, 1 = low, 2 = available.
  static const String _stateOrder = '''
    CASE WHEN p.stock_qty_milli = 0 THEN 0
         WHEN p.stock_qty_milli <= p.min_stock_milli THEN 1
         ELSE 2 END''';

  Future<Product?> findById(DatabaseExecutor db, String id) async {
    final rows = await db.query('products', where: 'id = ?', whereArgs: [id]);
    return rows.isEmpty ? null : Product.fromRow(rows.first);
  }

  Future<ProductListItem?> findItem(DatabaseExecutor db, String id) async {
    final rows = await db.rawQuery(
      '''
      SELECT p.*, c.name AS category_name
      FROM products p
      LEFT JOIN categories c ON c.id = p.category_id AND c.deleted_at IS NULL
      WHERE p.id = ?
      ''',
      [id],
    );
    if (rows.isEmpty) return null;
    return ProductListItem(
      Product.fromRow(rows.first),
      rows.first['category_name'] as String?,
    );
  }

  Future<void> insert(DatabaseExecutor db, Product product) => db.insert(
        'products',
        product.toRow(),
        conflictAlgorithm: ConflictAlgorithm.abort,
      );

  Future<int> update(DatabaseExecutor db, Product product) => db.update(
        'products',
        product.toRow(),
        where: 'id = ?',
        whereArgs: [product.id],
      );

  /// Products matching [query]. Active lists put out-of-stock first, then
  /// low stock, then A to Z; archived lists are A to Z.
  Future<List<ProductListItem>> list(
    DatabaseExecutor db,
    String ownerId,
    ProductQuery query,
  ) async {
    final where = <String>[
      'p.owner_id = ?',
      'p.deleted_at IS NULL',
      'p.status = ?',
    ];
    final args = <Object?>[ownerId, query.status.code];

    final search = query.search.trim();
    if (search.isNotEmpty) {
      // Typing (or pasting) a barcode also finds its product.
      where.add(r"(p.name LIKE ? ESCAPE '\' OR p.barcode = ?)");
      args.add('%${_escapeLike(search)}%');
      args.add(search);
    }

    switch (query.category) {
      case AnyCategory():
        break;
      case InCategory(:final categoryId):
        where.add('p.category_id = ?');
        args.add(categoryId);
      case Uncategorized():
        where.add('p.category_id IS NULL');
    }

    switch (query.stock) {
      case StockFilter.all:
        break;
      case StockFilter.out:
        where.add('p.stock_qty_milli = 0');
      case StockFilter.low:
        where.add('p.stock_qty_milli > 0 '
            'AND p.stock_qty_milli <= p.min_stock_milli');
      case StockFilter.available:
        where.add('p.stock_qty_milli > p.min_stock_milli');
    }

    final order = query.status == ProductStatus.active
        ? '$_stateOrder, p.name COLLATE NOCASE'
        : 'p.name COLLATE NOCASE';

    final rows = await db.rawQuery(
      '''
      SELECT p.*, c.name AS category_name
      FROM products p
      LEFT JOIN categories c ON c.id = p.category_id AND c.deleted_at IS NULL
      WHERE ${where.join(' AND ')}
      ORDER BY $order
      ''',
      args,
    );
    return [
      for (final r in rows)
        ProductListItem(Product.fromRow(r), r['category_name'] as String?),
    ];
  }

  /// The product (active or archived) with this barcode, if any.
  Future<Product?> findByBarcode(
    DatabaseExecutor db,
    String ownerId,
    String barcode,
  ) async {
    final rows = await db.query(
      'products',
      where: 'owner_id = ? AND barcode = ? AND deleted_at IS NULL',
      whereArgs: [ownerId, barcode],
      limit: 1,
    );
    return rows.isEmpty ? null : Product.fromRow(rows.first);
  }

  /// Every active product, for stock alert checks.
  Future<List<Product>> active(DatabaseExecutor db, String ownerId) async {
    final rows = await db.query(
      'products',
      where: "owner_id = ? AND status = 'active' AND deleted_at IS NULL",
      whereArgs: [ownerId],
    );
    return rows.map(Product.fromRow).toList();
  }

  /// Active product counts: total, low stock, out of stock.
  Future<({int total, int low, int out})> stockCounts(
    DatabaseExecutor db,
    String ownerId,
  ) async {
    final row = (await db.rawQuery(
      '''
      SELECT COUNT(*) AS total,
        COALESCE(SUM(CASE WHEN stock_qty_milli = 0 THEN 1 ELSE 0 END), 0) AS out_count,
        COALESCE(SUM(CASE WHEN stock_qty_milli > 0
                           AND stock_qty_milli <= min_stock_milli
                          THEN 1 ELSE 0 END), 0) AS low_count
      FROM products
      WHERE owner_id = ? AND status = 'active' AND deleted_at IS NULL
      ''',
      [ownerId],
    ))
        .first;
    return (
      total: row['total']! as int,
      low: row['low_count']! as int,
      out: row['out_count']! as int,
    );
  }

  /// True if another active product already uses [name] (ignoring case).
  Future<bool> activeNameExists(
    DatabaseExecutor db,
    String ownerId,
    String name, {
    String? excludeId,
  }) async {
    final rows = await db.rawQuery(
      '''
      SELECT 1 FROM products
      WHERE owner_id = ? AND deleted_at IS NULL AND status = 'active'
        AND name = ? COLLATE NOCASE
        AND (? IS NULL OR id <> ?)
      LIMIT 1
      ''',
      [ownerId, name, excludeId, excludeId],
    );
    return rows.isNotEmpty;
  }

  /// Moves every product out of [categoryId] (to "Uncategorized"),
  /// marking each one edited so the change uploads. Returns rows changed.
  Future<int> clearCategory(
    DatabaseExecutor db,
    String categoryId,
    DateTime now,
  ) =>
      db.rawUpdate(
        '''
        UPDATE products
        SET category_id = NULL,
            updated_at = ?,
            version = version + 1,
            sync_status = 'pending',
            sync_error = NULL
        WHERE category_id = ?
        ''',
        [DbValues.ms(now), categoryId],
      );

  static String _escapeLike(String s) => s
      .replaceAll(r'\', r'\\')
      .replaceAll('%', r'\%')
      .replaceAll('_', r'\_');
}
