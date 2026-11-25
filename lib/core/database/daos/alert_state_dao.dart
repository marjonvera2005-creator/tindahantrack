import 'package:sqflite/sqflite.dart';

import '../../../models/enums.dart';
import '../db_values.dart';

/// Last stock state seen per product (local only, never synced). Used by
/// StockAlertService so an alert fires once per worsening change, not on
/// every sale.
class AlertStateDao {
  const AlertStateDao();

  static String _code(StockState s) => switch (s) {
        StockState.available => 'AVAILABLE',
        StockState.low => 'LOW',
        StockState.out => 'OUT',
      };

  static StockState _state(String code) => switch (code) {
        'LOW' => StockState.low,
        'OUT' => StockState.out,
        _ => StockState.available,
      };

  Future<StockState?> get(DatabaseExecutor db, String productId) async {
    final rows = await db.query(
      'product_alert_state',
      where: 'product_id = ?',
      whereArgs: [productId],
    );
    return rows.isEmpty ? null : _state(rows.first['state']! as String);
  }

  /// Every saved state, by product id.
  Future<Map<String, StockState>> all(DatabaseExecutor db) async {
    final rows = await db.query('product_alert_state');
    return {
      for (final r in rows)
        r['product_id']! as String: _state(r['state']! as String),
    };
  }

  /// INSERT OR REPLACE works on SQLite 3.8 (UPSERT needs 3.24).
  Future<void> set(
    DatabaseExecutor db,
    String productId,
    StockState state,
    DateTime now,
  ) =>
      db.rawInsert(
        'INSERT OR REPLACE INTO product_alert_state '
        '(product_id, state, changed_at) VALUES (?, ?, ?)',
        [productId, _code(state), DbValues.ms(now)],
      );
}
