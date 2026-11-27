import 'dart:convert';

import 'package:sqflite/sqflite.dart';
import 'package:uuid/uuid.dart';

import '../core/database/app_database.dart';
import '../core/database/daos/meta_dao.dart';
import '../repositories/transaction_numbers.dart';
import 'sync_tables.dart';

/// A row the server and this phone disagree on, waiting for the owner.
class SyncConflict {
  const SyncConflict({
    required this.id,
    required this.table,
    required this.recordId,
    required this.local,
    required this.remote,
    required this.detectedAt,
  });

  final String id;
  final SyncTable table;
  final String recordId;

  /// Phone row (phone format).
  final Map<String, Object?> local;

  /// Server row (server format).
  final Map<String, Object?> remote;
  final DateTime detectedAt;

  static SyncConflict fromRow(Map<String, Object?> r) => SyncConflict(
    id: r['id']! as String,
    table: SyncTable.byName(r['table_name']! as String),
    recordId: r['record_id']! as String,
    local: (jsonDecode(r['local_json']! as String) as Map)
        .cast<String, Object?>(),
    remote: (jsonDecode(r['remote_json']! as String) as Map)
        .cast<String, Object?>(),
    detectedAt: DateTime.fromMillisecondsSinceEpoch(
      r['detected_at']! as int,
      isUtc: true,
    ),
  );
}

/// A row the server refused, with the reason.
class FailedRow {
  const FailedRow(this.table, this.key, this.label, this.error);
  final SyncTable table;
  final String key;
  final String label;
  final String error;
}

/// Database work for sync. Every write to synced rows keeps the version
/// rule: a row is marked synced only if it did not change meanwhile.
class SyncStore {
  SyncStore(
    this.database,
    this.ownerId, {
    String Function()? newId,
    this.deviceCode,
  }) : _newId = newId ?? const Uuid().v4;

  final AppDatabase database;
  final String ownerId;

  /// This phone's code in receipt numbers.
  final String? deviceCode;
  final String Function() _newId;
  final Map<String, Set<String>> _columns = {};

  static const _meta = MetaDao();
  static const String lastBackupKey = MetaDao.lastSyncAt;

  Database get _db => database.db;

  Future<Set<String>> columnsOf(String table) async =>
      _columns[table] ??= {
        for (final r in await _db.rawQuery('PRAGMA table_info($table)'))
          r['name']! as String,
      };

  // ---- push ----

  /// Rows waiting for upload, oldest changes first, skipping rows that
  /// have an open conflict (the owner decides those).
  Future<List<Map<String, Object?>>> pending(
    SyncTable t, {
    int limit = 500,
  }) => _db.rawQuery(
    '''
    SELECT * FROM ${t.name}
    WHERE sync_status IN ('pending','failed')
      AND ${t.key} NOT IN (
        SELECT record_id FROM sync_conflicts
        WHERE table_name = ? AND resolved_at IS NULL)
    ORDER BY rowid
    LIMIT ?
    ''',
    [t.name, limit],
  );

  Future<List<Map<String, Object?>>> saleItems(String saleId) =>
      _db.query('sale_items', where: 'sale_id = ?', whereArgs: [saleId]);

  /// Marks a row synced only if it is still the version that was sent.
  Future<void> markSynced(SyncTable t, Map<String, Object?> sent) {
    final where = StringBuffer('${t.key} = ?');
    final args = <Object?>[sent[t.key]];
    if (t.versioned) {
      where.write(' AND version = ?');
      args.add(sent['version']);
    }
    return _db.rawUpdate(
      "UPDATE ${t.name} SET sync_status = 'synced', sync_error = NULL "
      'WHERE $where',
      args,
    );
  }

  Future<void> markFailed(SyncTable t, String key, String error) =>
      _db.rawUpdate(
        "UPDATE ${t.name} SET sync_status = 'failed', sync_error = ? "
        'WHERE ${t.key} = ?',
        [_short(error), key],
      );

  static String _short(String s) => s.length > 300 ? s.substring(0, 300) : s;

  /// Gives a sale that was never uploaded the next free number on this
  /// phone (another phone already used its number). Returns the updated
  /// row, or null if the sale is gone or already on the server.
  Future<Map<String, Object?>?> renumberSale(String id) =>
      database.transaction((txn) async {
        final rows = await txn.query('sales', where: 'id = ?', whereArgs: [id]);
        if (rows.isEmpty || rows.first['sync_status'] == 'synced') return null;
        await _renumberIn(txn, rows.first);
        return (await txn.query('sales', where: 'id = ?', whereArgs: [id]))
            .first;
      });

  Future<void> _renumberIn(Transaction txn, Map<String, Object?> sale) async {
    final no = await TransactionNumbers.next(
      txn,
      ownerId: ownerId,
      at: DateTime.fromMillisecondsSinceEpoch(
        sale['transaction_at']! as int,
        isUtc: true,
      ),
      deviceCode: deviceCode,
    );
    await txn.rawUpdate(
      "UPDATE sales SET transaction_no = ?, version = version + 1, "
      "sync_status = 'pending', sync_error = NULL WHERE id = ?",
      [no, sale['id']],
    );
  }

  // ---- conflicts ----

  Future<void> saveConflict(
    SyncTable t,
    Map<String, Object?> local,
    Map<String, Object?> remote,
    DateTime now,
  ) async {
    final key = local[t.key]! as String;
    final open = await _db.query(
      'sync_conflicts',
      where: 'table_name = ? AND record_id = ? AND resolved_at IS NULL',
      whereArgs: [t.name, key],
    );
    if (open.isNotEmpty) {
      await _db.update(
        'sync_conflicts',
        {'local_json': jsonEncode(local), 'remote_json': jsonEncode(remote)},
        where: 'id = ?',
        whereArgs: [open.first['id']],
      );
      return;
    }
    await _db.insert('sync_conflicts', {
      'id': _newId(),
      'table_name': t.name,
      'record_id': key,
      'local_json': jsonEncode(local),
      'remote_json': jsonEncode(remote),
      'detected_at': now.millisecondsSinceEpoch,
    });
  }

  Future<List<SyncConflict>> openConflicts() async => [
    for (final r in await _db.query(
      'sync_conflicts',
      where: 'resolved_at IS NULL',
      orderBy: 'detected_at',
    ))
      SyncConflict.fromRow(r),
  ];

  /// "Keep this phone's version": newer than the server's, so it wins the
  /// next upload.
  Future<void> keepLocal(SyncConflict c, DateTime now) =>
      database.transaction((txn) async {
        final remoteVersion = (c.remote['version'] as num?)?.toInt() ?? 1;
        await txn.rawUpdate(
          'UPDATE ${c.table.name} SET version = MAX(version, ?) + 1, '
          "sync_status = 'pending', sync_error = NULL WHERE ${c.table.key} = ?",
          [remoteVersion, c.recordId],
        );
        await _resolve(txn, c, 'keep_local', now);
      });

  /// "Keep cloud version": the phone row becomes the server's.
  Future<void> keepRemote(SyncConflict c, DateTime now) async {
    final columns = await columnsOf(c.table.name);
    await database.transaction((txn) async {
      final row = SyncFormat.fromRemote(c.remote, c.table, columns);
      row.remove(c.table.key);
      await txn.update(
        c.table.name,
        row,
        where: '${c.table.key} = ?',
        whereArgs: [c.recordId],
      );
      await _resolve(txn, c, 'keep_remote', now);
    });
  }

  Future<void> _resolve(
    Transaction txn,
    SyncConflict c,
    String resolution,
    DateTime now,
  ) => txn.update(
    'sync_conflicts',
    {'resolved_at': now.millisecondsSinceEpoch, 'resolution': resolution},
    where: 'id = ?',
    whereArgs: [c.id],
  );

  // ---- pull ----

  String _cursorKey(SyncTable t) => 'last_pull_at:${t.name}';

  /// Server time and key of the last row downloaded for [t].
  Future<({String? time, String? key})> cursor(SyncTable t) async {
    final raw = await _meta.get(_db, _cursorKey(t));
    if (raw == null) return (time: null, key: null);
    final i = raw.indexOf('|');
    return i < 0
        ? (time: raw, key: null)
        : (time: raw.substring(0, i), key: raw.substring(i + 1));
  }

  Future<void> saveCursor(SyncTable t, String time, String key) =>
      _meta.set(_db, _cursorKey(t), '$time|$key');

  /// Applies downloaded rows (docs section 10.5). Returns true if the
  /// phone changed.
  ///
  /// - Not on the phone: inserted as synced.
  /// - Synced here and newer on the server: overwritten.
  /// - Changed here (pending) and newer on the server: conflict.
  /// - Otherwise ignored (usually our own upload coming back).
  Future<bool> applyRemote(
    SyncTable t,
    List<Map<String, Object?>> rows,
    DateTime now,
  ) async {
    final columns = await columnsOf(t.name);
    var changed = false;
    await database.transaction((txn) async {
      for (final json in rows) {
        final row = SyncFormat.fromRemote(json, t, columns);
        final key = row[t.key];
        final existing = await txn.query(
          t.name,
          where: '${t.key} = ?',
          whereArgs: [key],
        );
        if (existing.isEmpty) {
          if (t == SyncTable.sales && !await _freeNumberFor(txn, row)) {
            continue;
          }
          await txn.insert(t.name, row);
          changed = true;
          continue;
        }
        if (!t.versioned) continue; // ledger rows never change
        final local = existing.first;
        final localVersion = local['version']! as int;
        final remoteVersion = row['version']! as int;
        if (remoteVersion <= localVersion) continue;
        if (local['sync_status'] != 'synced' &&
            _stockOnlyDifference(t, local, row)) {
          await _takeRemoteKeepStock(txn, t, local, row);
          changed = true;
          continue;
        }
        if (local['sync_status'] == 'synced') {
          final update = Map.of(row)..remove(t.key);
          await txn.update(
            t.name,
            update,
            where: '${t.key} = ?',
            whereArgs: [key],
          );
          changed = true;
        } else {
          await _saveConflictIn(txn, t, local, json, now);
        }
      }
    });
    return changed;
  }

  // ---- stock from two phones ----

  /// Columns that may differ without it being a real disagreement: stock
  /// is worked out from stock movements (every phone gets all of them),
  /// and the rest is bookkeeping.
  static const _stockColumns = {
    'stock_qty_milli',
    'updated_at',
    'version',
    'sync_status',
    'sync_error',
  };

  /// True when a product differs between this phone and the server only
  /// in stock (both phones sold or restocked it). That is not a conflict:
  /// stock is recalculated from the movements after the pull.
  bool _stockOnlyDifference(
    SyncTable t,
    Map<String, Object?> local,
    Map<String, Object?> remote,
  ) {
    if (t != SyncTable.products) return false;
    for (final MapEntry(:key, :value) in remote.entries) {
      if (_stockColumns.contains(key) || !local.containsKey(key)) continue;
      if (local[key] != value) return false;
    }
    return true;
  }

  /// Takes the server's product (newer version) but keeps it waiting for
  /// upload, so the recalculated stock is sent next.
  Future<void> _takeRemoteKeepStock(
    DatabaseExecutor db,
    SyncTable t,
    Map<String, Object?> local,
    Map<String, Object?> remote,
  ) async {
    final update = Map.of(remote)
      ..remove(t.key)
      ..remove('stock_qty_milli')
      ..['version'] =
          [local['version']! as int, remote['version']! as int].reduce(
            (a, b) => a > b ? a : b,
          ) +
          1
      ..['sync_status'] = 'pending'
      ..['sync_error'] = null;
    await db.update(
      t.name,
      update,
      where: '${t.key} = ?',
      whereArgs: [local[t.key]],
    );
  }

  /// After an upload is refused as a conflict: if only the stock differs,
  /// takes the server's row and returns true (no question for the owner).
  Future<bool> absorbStockConflict(
    SyncTable t,
    Map<String, Object?> sent,
    Map<String, Object?> serverJson,
  ) async {
    if (t != SyncTable.products) return false;
    final columns = await columnsOf(t.name);
    final remote = SyncFormat.fromRemote(serverJson, t, columns);
    final rows = await _db.query(
      t.name,
      where: '${t.key} = ?',
      whereArgs: [sent[t.key]],
    );
    if (rows.isEmpty || !_stockOnlyDifference(t, rows.first, remote)) {
      return false;
    }
    await _takeRemoteKeepStock(_db, t, rows.first, remote);
    return true;
  }

  /// Sets every product's stock to the sum of its movements (the stock
  /// rule). Needed when two phones changed the same product: each phone
  /// has all movements after a pull. Changed products wait for upload.
  /// Returns true if any product changed.
  Future<bool> recalculateStock() => database.transaction((txn) async {
    final rows = await txn.rawQuery('''
      SELECT p.id, p.stock_qty_milli AS stock,
        MAX(0, COALESCE((SELECT SUM(m.quantity_change_milli)
          FROM stock_movements m WHERE m.product_id = p.id), 0)) AS sum
      FROM products p
    ''');
    var changed = false;
    for (final r in rows) {
      if (r['stock'] == r['sum']) continue;
      await txn.rawUpdate(
        "UPDATE products SET stock_qty_milli = ?, version = version + 1, "
        "sync_status = 'pending', sync_error = NULL WHERE id = ?",
        [r['sum'], r['id']],
      );
      changed = true;
    }
    return changed;
  });

  /// Another phone's sale may carry a number this phone also used for a
  /// sale not uploaded yet: this phone's sale gets a new number. Returns
  /// false if the number belongs to an uploaded sale here (cannot happen
  /// while the server keeps numbers unique; the row is skipped).
  Future<bool> _freeNumberFor(Transaction txn, Map<String, Object?> sale) async {
    final clash = await txn.query(
      'sales',
      where: 'owner_id = ? AND transaction_no = ? AND id != ?',
      whereArgs: [sale['owner_id'], sale['transaction_no'], sale['id']],
    );
    if (clash.isEmpty) return true;
    if (clash.first['sync_status'] == 'synced') return false;
    await _renumberIn(txn, clash.first);
    return true;
  }

  Future<void> _saveConflictIn(
    Transaction txn,
    SyncTable t,
    Map<String, Object?> local,
    Map<String, Object?> remote,
    DateTime now,
  ) async {
    final key = local[t.key]! as String;
    await txn.delete(
      'sync_conflicts',
      where: 'table_name = ? AND record_id = ? AND resolved_at IS NULL',
      whereArgs: [t.name, key],
    );
    await txn.insert('sync_conflicts', {
      'id': _newId(),
      'table_name': t.name,
      'record_id': key,
      'local_json': jsonEncode(local),
      'remote_json': jsonEncode(remote),
      'detected_at': now.millisecondsSinceEpoch,
    });
  }

  /// After restoring a backup file: everything is offered to the cloud
  /// again. Rows the cloud already has come back as duplicates; rows that
  /// differ become conflicts for the owner to choose.
  Future<void> markAllPending() => database.transaction((txn) async {
    for (final t in SyncTable.withStatus) {
      await txn.rawUpdate(
        "UPDATE ${t.name} SET sync_status = 'pending' "
        "WHERE sync_status = 'synced'",
      );
    }
  });

  // ---- status ----

  Future<({int waiting, int failed, int conflicts})> counts() async {
    var waiting = 0, failed = 0;
    for (final t in SyncTable.withStatus) {
      final r = (await _db.rawQuery(
        "SELECT SUM(sync_status != 'synced') AS w, "
        "SUM(sync_status = 'failed') AS f FROM ${t.name}",
      )).first;
      waiting += (r['w'] as int?) ?? 0;
      failed += (r['f'] as int?) ?? 0;
    }
    final c = (await _db.rawQuery(
      'SELECT COUNT(*) AS n FROM sync_conflicts WHERE resolved_at IS NULL',
    )).first;
    return (waiting: waiting, failed: failed, conflicts: c['n']! as int);
  }

  Future<List<FailedRow>> failedRows() async {
    final out = <FailedRow>[];
    for (final t in SyncTable.withStatus) {
      for (final r in await _db.query(
        t.name,
        where: "sync_status = 'failed'",
        limit: 50,
      )) {
        out.add(FailedRow(
          t,
          r[t.key]! as String,
          _label(t, r),
          (r['sync_error'] as String?) ?? '',
        ));
      }
    }
    return out;
  }

  static String _label(SyncTable t, Map<String, Object?> r) =>
      switch (t.name) {
        'settings' => r['store_name']! as String,
        'categories' || 'products' || 'customers' || 'staff' => r['name']! as String,
        'customer_payments' => 'Payment ${r['amount_centavos']}',
        'sales' => r['transaction_no']! as String,
        'notifications' => r['message']! as String,
        _ => (r['reason'] as String?) ?? r['movement_type']! as String,
      };

  Future<DateTime?> lastBackup() async {
    final v = await _meta.get(_db, lastBackupKey);
    final ms = v == null ? null : int.tryParse(v);
    return ms == null
        ? null
        : DateTime.fromMillisecondsSinceEpoch(ms, isUtc: true);
  }

  Future<void> setLastBackup(DateTime at) =>
      _meta.set(_db, lastBackupKey, '${at.millisecondsSinceEpoch}');
}
