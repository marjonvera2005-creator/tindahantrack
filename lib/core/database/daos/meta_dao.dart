import 'package:sqflite/sqflite.dart';

/// Small local key-value values: device id, last sync time, sale counter.
class MetaDao {
  const MetaDao();

  static const String deviceId = 'device_id';
  static const String lastSyncAt = 'last_sync_at';

  Future<String?> get(DatabaseExecutor db, String key) async {
    final rows =
        await db.query('app_meta', where: 'key = ?', whereArgs: [key]);
    return rows.isEmpty ? null : rows.first['value']! as String;
  }

  Future<void> set(DatabaseExecutor db, String key, String value) =>
      db.rawInsert(
        'INSERT OR REPLACE INTO app_meta (key, value) VALUES (?, ?)',
        [key, value],
      );
}
