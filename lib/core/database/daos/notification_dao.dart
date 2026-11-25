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

  Future<int> unreadCount(DatabaseExecutor db, String ownerId) async {
    final rows = await db.rawQuery(
      'SELECT COUNT(*) AS n FROM notifications '
      'WHERE owner_id = ? AND is_read = 0',
      [ownerId],
    );
    return rows.first['n']! as int;
  }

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
