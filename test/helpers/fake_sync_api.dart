import 'package:tindahantrack/sync/sync_api.dart';

/// In-memory Supabase with the same rules as the push_* functions in
/// supabase/migrations/0001_init.sql (applied / duplicate / conflict).
class FakeSyncApi implements SyncApi {
  /// Server rows per table, in server format, by key.
  final Map<String, Map<String, Map<String, Object?>>> tables = {};

  bool session = true;

  /// After this many more calls, every call fails as offline.
  int? callsUntilOffline;

  /// The next call fails with "session expired" this many times.
  int expiredCalls = 0;
  bool refreshWorks = true;
  int refreshCalls = 0;

  /// Tables this server does not have yet (SQL update not run).
  final Set<String> missingTables = {};

  /// Rows the server refuses (by key), like a broken rule.
  final Set<String> rejectKeys = {};

  /// Runs after a push is saved on the server but before the phone hears
  /// back (to change local data mid-sync).
  Future<void> Function(String table)? afterPush;

  int calls = 0;
  int _clock = 0;

  Map<String, Map<String, Object?>> table(String name) =>
      tables.putIfAbsent(name, () => {});

  String _stamp() {
    _clock++;
    return DateTime.utc(2026, 11, 26, 2)
        .add(Duration(microseconds: _clock))
        .toIso8601String();
  }

  void _tick() {
    calls++;
    final left = callsUntilOffline;
    if (left != null) {
      if (left <= 0) throw const SyncOffline('no internet');
      callsUntilOffline = left - 1;
    }
    if (expiredCalls > 0) {
      expiredCalls--;
      throw const SyncSignInNeeded('JWT expired');
    }
  }

  @override
  bool get hasSession => session;

  @override
  Future<bool> refreshSession() async {
    refreshCalls++;
    return refreshWorks;
  }

  @override
  Future<List<PushResult>> pushRows(
    String name,
    List<Map<String, Object?>> rows,
  ) async {
    _tick();
    if (missingTables.contains(name)) {
      throw SyncNotSetUp('Could not find the function push_$name');
    }
    final key = name == 'settings' ? 'owner_id' : 'id';
    for (final r in rows) {
      if (rejectKeys.contains(r[key])) {
        throw SyncRejected('new row violates check constraint (${r[key]})');
      }
    }
    final results = <PushResult>[];
    for (final r in rows) {
      final k = r[key]! as String;
      if (name == 'stock_movements') {
        final had = table(name).containsKey(k);
        if (!had) table(name)[k] = {...r, 'server_updated_at': _stamp()};
        results.add(PushResult(k, had ? 'duplicate' : 'applied'));
        continue;
      }
      results.add(_versioned(name, k, r));
    }
    await afterPush?.call(name);
    return results;
  }

  PushResult _versioned(String name, String k, Map<String, Object?> r) {
    final cur = table(name)[k];
    if (cur == null ||
        (r['version']! as int) > (cur['version']! as int)) {
      table(name)[k] = {...r, 'server_updated_at': _stamp()};
      return PushResult(k, 'applied');
    }
    if (r['version'] == cur['version'] &&
        r['updated_at'] == cur['updated_at']) {
      return PushResult(k, 'duplicate');
    }
    return PushResult(k, 'conflict', Map.of(cur));
  }

  @override
  Future<PushResult> pushSale(
    Map<String, Object?> sale,
    List<Map<String, Object?>> items,
  ) async {
    _tick();
    final k = sale['id']! as String;
    if (rejectKeys.contains(k)) throw const SyncRejected('bad sale');
    final isNew = !table('sales').containsKey(k);
    // Same rule as unique (owner_id, transaction_no) in 0001_init.sql.
    if (isNew &&
        table('sales').values.any(
          (s) => s['transaction_no'] == sale['transaction_no'],
        )) {
      throw const SyncRejected(
        'duplicate key value violates unique constraint '
        '"sales_owner_id_transaction_no_key"',
      );
    }
    final result = _versioned('sales', k, sale);
    if (isNew) {
      for (final i in items) {
        table('sale_items')[i['id']! as String] = {
          ...i,
          'server_updated_at': _stamp(),
        };
      }
    }
    await afterPush?.call('sales');
    return result;
  }

  @override
  Future<List<Map<String, Object?>>> pull(
    String name, {
    String? afterTime,
    String? afterKey,
    int limit = 500,
  }) async {
    _tick();
    if (missingTables.contains(name)) {
      throw SyncNotSetUp('relation "public.$name" does not exist');
    }
    final key = name == 'settings' ? 'owner_id' : 'id';
    final rows = table(name).values.toList()
      ..sort((a, b) {
        final t = (a['server_updated_at']! as String)
            .compareTo(b['server_updated_at']! as String);
        return t != 0 ? t : (a[key]! as String).compareTo(b[key]! as String);
      });
    bool after(Map<String, Object?> r) {
      if (afterTime == null) return true;
      final t = (r['server_updated_at']! as String).compareTo(afterTime);
      if (t != 0) return t > 0;
      return afterKey != null && (r[key]! as String).compareTo(afterKey) > 0;
    }

    return rows.where(after).take(limit).map(Map.of).toList();
  }
}
