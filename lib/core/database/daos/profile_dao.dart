import 'package:sqflite/sqflite.dart';

import '../../../models/profile.dart';

class ProfileDao {
  const ProfileDao();

  Future<Profile?> findById(DatabaseExecutor db, String id) async {
    final rows = await db.query('profiles', where: 'id = ?', whereArgs: [id]);
    return rows.isEmpty ? null : Profile.fromRow(rows.first);
  }

  /// Inserts the profile only if this owner has none yet.
  Future<void> insertIfMissing(DatabaseExecutor db, Profile profile) =>
      db.insert(
        'profiles',
        profile.toRow(),
        conflictAlgorithm: ConflictAlgorithm.ignore,
      );
}
