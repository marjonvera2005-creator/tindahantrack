import '../core/database/app_database.dart';

/// A product whose stock does not match its movement history.
class StockMismatch {
  const StockMismatch({
    required this.productId,
    required this.name,
    required this.stockQtyMilli,
    required this.movementSumMilli,
  });

  final String productId;
  final String name;
  final int stockQtyMilli;

  /// Sum of every movement's change (opening stock is a movement too).
  final int movementSumMilli;

  @override
  String toString() => '$name: stock=$stockQtyMilli movements=$movementSumMilli';
}

/// Checks the rule from docs section 7: stock is only changed together with
/// a stock movement, so every product's stock equals the sum of all its
/// movement changes.
///
/// The sum is used instead of "the newest movement's new_qty" because
/// "newest" depends on the phone clock (which owners can change) and on the
/// order rows came back from the cloud. Each movement already must satisfy
/// new = previous + change (a table rule), so the two agree when history
/// is whole.
class IntegrityCheck {
  const IntegrityCheck(this.database);

  final AppDatabase database;

  Future<List<StockMismatch>> stockMismatches() async {
    final rows = await database.db.rawQuery('''
      SELECT p.id, p.name, p.stock_qty_milli,
        COALESCE(m.total, 0) AS sum_change
      FROM products p
      LEFT JOIN (
        SELECT product_id, SUM(quantity_change_milli) AS total
        FROM stock_movements GROUP BY product_id
      ) m ON m.product_id = p.id
      WHERE p.stock_qty_milli != COALESCE(m.total, 0)
    ''');
    return [
      for (final r in rows)
        StockMismatch(
          productId: r['id']! as String,
          name: r['name']! as String,
          stockQtyMilli: r['stock_qty_milli']! as int,
          movementSumMilli: r['sum_change']! as int,
        ),
    ];
  }
}
