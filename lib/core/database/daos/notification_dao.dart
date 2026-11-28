import 'package:sqflite/sqflite.dart';

import '../../../models/app_notification.dart';
import '../../../models/enums.dart';
import '../db_values.dart';

/// In-app alert history (synced).
class NotificationDao {
  const NotificationDao();

  Future<void> insert(DatabaseExecutor db, AppNotification n) => db.insert(
        'notifications',
        n.toRow(),
        conflictAlgorithm: ConflictAlgorithm.abort,
      );

  Future<AppNotification?> findById(DatabaseExecutor db, String id) async {
    final rows =
        await db.query('notifications', where: 'id = ?', whereArgs: [id]);
    return rows.isEmpty ? null : AppNotification.fromRow(rows.first);
  }

  /// Newest first.
  Future<List<AppNotification>> recent(
    DatabaseExecutor db,
    String ownerId, {
    int limit = 100,
  }) async {
    final rows = await db.query(
      'notifications',
      where: 'owner_id = ?',
      whereArgs: [ownerId],
      orderBy: 'created_at DESC',
      limit: limit,
    );
    return rows.map(AppNotification.fromRow).toList();
  }

  /// Alerts that still need attention, newest first: only the latest
  /// alert of each product that is still low or out of stock (and not in
  /// the Trash). Once stock is added above the alert level, its alerts
  /// leave this list.
  Future<List<AppNotification>> open(
    DatabaseExecutor db,
    String ownerId, {
    int limit = 100,
  }) async {
    final rows = await db.rawQuery(
      'SELECT n.* FROM notifications n $_stillNeeded '
      'ORDER BY n.created_at DESC LIMIT ?',
      [ownerId, limit],
    );
    return rows.map(AppNotification.fromRow).toList();
  }

  /// Unread among [open] alerts (the bell's number).
  Future<int> unreadCount(DatabaseExecutor db, String ownerId) async {
    final rows = await db.rawQuery(
      'SELECT COUNT(*) AS n FROM notifications n $_stillNeeded '
      'AND n.is_read = 0',
      [ownerId],
    );
    return rows.first['n']! as int;
  }

  static const String _stillNeeded = '''
    JOIN products p ON p.id = n.product_id
    WHERE n.owner_id = ?
      AND p.status = 'active' AND p.deleted_at IS NULL
      AND (p.stock_qty_milli = 0 OR p.stock_qty_milli <= p.min_stock_milli)
      AND n.rowid = (SELECT n2.rowid FROM notifications n2
                     WHERE n2.product_id = n.product_id
                     ORDER BY n2.created_at DESC, n2.rowid DESC LIMIT 1)
  ''';

  /// Stock was added: this product's alerts are done. Returns how many
  /// changed.
  Future<int> markReadForProduct(
    DatabaseExecutor db,
    String productId,
    DateTime now,
  ) =>
      db.rawUpdate(
        '$_markReadSql WHERE product_id = ? AND is_read = 0',
        [DbValues.ms(now), SyncStatus.pending.code, productId],
      );

  /// Marks one alert read. Bumps the version so the change is uploaded.
  /// Returns the number of rows changed (0 if it was already read).
  Future<int> markRead(DatabaseExecutor db, String id, DateTime now) =>
      db.rawUpdate(
        '$_markReadSql WHERE id = ? AND is_read = 0',
        [DbValues.ms(now), SyncStatus.pending.code, id],
      );

  Future<int> markAllRead(DatabaseExecutor db, String ownerId, DateTime now) =>
      db.rawUpdate(
        '$_markReadSql WHERE owner_id = ? AND is_read = 0',
        [DbValues.ms(now), SyncStatus.pending.code, ownerId],
      );

  static const String _markReadSql =
      'UPDATE notifications SET is_read = 1, updated_at = ?, '
      'version = version + 1, sync_status = ?, sync_error = NULL';
}
