import 'package:sqflite/sqflite.dart';

import '../../../models/store_settings.dart';

class SettingsDao {
  const SettingsDao();

  Future<StoreSettings?> find(DatabaseExecutor db, String ownerId) async {
    final rows = await db
        .query('settings', where: 'owner_id = ?', whereArgs: [ownerId]);
    return rows.isEmpty ? null : StoreSettings.fromRow(rows.first);
  }

  Future<void> insert(DatabaseExecutor db, StoreSettings settings) =>
      db.insert('settings', settings.toRow(),
          conflictAlgorithm: ConflictAlgorithm.abort);

  Future<int> update(DatabaseExecutor db, StoreSettings settings) => db.update(
        'settings',
        settings.toRow(),
        where: 'owner_id = ?',
        whereArgs: [settings.ownerId],
      );
}
