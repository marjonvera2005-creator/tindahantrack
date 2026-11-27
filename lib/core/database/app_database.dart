import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

import 'migrations/migration_v1.dart';
import 'migrations/migration_v2.dart';
import 'migrations/migration_v3.dart';
import 'migrations/migration_v4.dart';
import 'migrations/migration_v5.dart';

/// Table names, also used as keys for change notifications.
enum AppTable {
  profiles('profiles'),
  settings('settings'),
  categories('categories'),
  products('products'),
  sales('sales'),
  saleItems('sale_items'),
  stockMovements('stock_movements'),
  notifications('notifications'),
  customers('customers'),
  customerPayments('customer_payments'),
  staff('staff'),
  productAlertState('product_alert_state'),
  appMeta('app_meta'),
  syncConflicts('sync_conflicts');

  const AppTable(this.sqlName);
  final String sqlName;
}

/// Opens the phone's SQLite database for one owner.
///
/// Each account gets its own file (`tindahantrack_<userId>.db`). Signing out
/// keeps the file; signing back in with the same account opens it again,
/// and a different account never sees or mixes with it.
class AppDatabase {
  AppDatabase._(this.db, this.path);

  final Database db;
  final String path;

  /// Newest schema version. Add a migration list and bump this to change it.
  static const int schemaVersion = 5;

  /// Schema steps by version: index 0 creates version 1, and so on.
  static const List<List<String>> migrations = [
    migrationV1,
    migrationV2,
    migrationV3,
    migrationV4,
    migrationV5,
  ];

  static String fileNameFor(String ownerId) => 'tindahantrack_$ownerId.db';

  /// Opens (creating or upgrading if needed) the database for [ownerId].
  ///
  /// Tests pass [factory] and [path] (for example an in-memory database).
  static Future<AppDatabase> open(
    String ownerId, {
    DatabaseFactory? factory,
    String? path,
  }) async {
    final f = factory ?? databaseFactory;
    final dbPath =
        path ?? p.join(await f.getDatabasesPath(), fileNameFor(ownerId));

    final db = await f.openDatabase(
      dbPath,
      options: OpenDatabaseOptions(
        version: schemaVersion,
        singleInstance: false,
        onConfigure: (db) async {
          // Off by default in SQLite; every connection must turn it on.
          await db.execute('PRAGMA foreign_keys = ON');
        },
        onCreate: (db, version) => _migrate(db, 0, version),
        onUpgrade: _migrate,
      ),
    );
    return AppDatabase._(db, dbPath);
  }

  static Future<void> _migrate(Database db, int from, int to) async {
    for (var v = from; v < to; v++) {
      final batch = db.batch();
      for (final statement in migrations[v]) {
        batch.execute(statement);
      }
      await batch.commit(noResult: true);
    }
  }

  Future<T> transaction<T>(Future<T> Function(Transaction txn) action) =>
      db.transaction(action);

  Future<void> close() => db.close();
}
