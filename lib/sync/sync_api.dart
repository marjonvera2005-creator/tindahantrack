import 'dart:async';
import 'dart:io';

import 'package:http/http.dart' as http;
import 'package:supabase_flutter/supabase_flutter.dart';

/// Why a sync call failed.
sealed class SyncException implements Exception {
  const SyncException(this.message);
  final String message;

  @override
  String toString() => '$runtimeType: $message';
}

/// No internet, timeout or a temporary server problem: try again later.
class SyncOffline extends SyncException {
  const SyncOffline(super.message);
}

/// The cloud session expired and could not be refreshed.
class SyncSignInNeeded extends SyncException {
  const SyncSignInNeeded(super.message);
}

/// The server refused the data (a rule was broken). Retrying the same data
/// will not help, so the row is marked failed with this message.
/// The server has no table or function for this yet (a SQL update in
/// supabase/migrations was not run). Sync skips that table.
class SyncNotSetUp extends SyncException {
  const SyncNotSetUp(super.message);
}

class SyncRejected extends SyncException {
  const SyncRejected(super.message);
}

/// The server's answer for one uploaded row.
class PushResult {
  const PushResult(this.key, this.result, [this.serverRow]);

  /// The row's id (owner_id for settings).
  final String key;

  /// applied, duplicate or conflict.
  final String result;

  /// The server's copy, for conflicts.
  final Map<String, Object?>? serverRow;

  bool get saved => result == 'applied' || result == 'duplicate';
}

/// Talks to Supabase. Rows are sent and received in server format
/// (ISO timestamps, booleans). Behind an interface so tests use a fake.
abstract class SyncApi {
  /// True when a cloud session exists (it may still be expired).
  bool get hasSession;

  /// Tries to renew an expired session. False when the owner must sign in.
  Future<bool> refreshSession();

  /// settings, categories, products, stock_movements or notifications.
  Future<List<PushResult>> pushRows(
    String table,
    List<Map<String, Object?>> rows,
  );

  /// One sale and all its items, saved together on the server.
  Future<PushResult> pushSale(
    Map<String, Object?> sale,
    List<Map<String, Object?>> items,
  );

  /// Rows changed after the cursor, oldest first by
  /// (server_updated_at, key). Null cursor = from the beginning.
  Future<List<Map<String, Object?>>> pull(
    String table, {
    String? afterTime,
    String? afterKey,
    int limit = 500,
  });
}

class SupabaseSyncApi implements SyncApi {
  SupabaseSyncApi(this._client);

  final SupabaseClient _client;
  static const Duration _timeout = Duration(seconds: 30);

  static const Map<String, String> _rpc = {
    'settings': 'push_settings',
    'categories': 'push_categories',
    'products': 'push_products',
    'stock_movements': 'push_movements',
    'notifications': 'push_notifications',
    'customers': 'push_customers',
    'customer_payments': 'push_customer_payments',
    'staff': 'push_staff',
  };

  @override
  bool get hasSession => _client.auth.currentSession != null;

  @override
  Future<bool> refreshSession() async {
    if (_client.auth.currentSession == null) return false;
    try {
      await _client.auth.refreshSession().timeout(_timeout);
      return true;
    } on AuthException catch (e) {
      // A network failure while refreshing is not a reason to sign in again.
      if (_looksOffline(e.message)) throw SyncOffline(e.message);
      return false;
    } on Object catch (e) {
      throw _map(e);
    }
  }

  @override
  Future<List<PushResult>> pushRows(
    String table,
    List<Map<String, Object?>> rows,
  ) async {
    final keyName = table == 'settings' ? 'owner_id' : 'id';
    final data = await _call(
      () => _client.rpc(_rpc[table]!, params: {'p_rows': rows}),
    );
    return [
      for (final r in (data as List).cast<Map<String, dynamic>>())
        PushResult(
          r[keyName] as String,
          r['result'] as String,
          (r['server_row'] as Map?)?.cast<String, Object?>(),
        ),
    ];
  }

  @override
  Future<PushResult> pushSale(
    Map<String, Object?> sale,
    List<Map<String, Object?>> items,
  ) async {
    final data = await _call(
      () => _client.rpc(
        'push_sale',
        params: {'p_sale': sale, 'p_items': items},
      ),
    );
    final r = (data as List).cast<Map<String, dynamic>>().single;
    return PushResult(
      sale['id']! as String,
      r['result'] as String,
      (r['server_row'] as Map?)?.cast<String, Object?>(),
    );
  }

  @override
  Future<List<Map<String, Object?>>> pull(
    String table, {
    String? afterTime,
    String? afterKey,
    int limit = 500,
  }) async {
    final keyName = table == 'settings' ? 'owner_id' : 'id';
    final data = await _call(() {
      var q = _client.from(table).select();
      if (afterTime != null) {
        q = afterKey == null
            ? q.gt('server_updated_at', afterTime)
            : q.or(
                'server_updated_at.gt."$afterTime",'
                'and(server_updated_at.eq."$afterTime",$keyName.gt.$afterKey)',
              );
      }
      return q
          .order('server_updated_at', ascending: true)
          .order(keyName, ascending: true)
          .limit(limit);
    });
    return (data as List).cast<Map<String, dynamic>>();
  }

  Future<dynamic> _call(Future<dynamic> Function() run) async {
    try {
      return await run().timeout(_timeout);
    } on Object catch (e) {
      throw _map(e);
    }
  }

  static bool _looksOffline(String message) {
    final m = message.toLowerCase();
    return m.contains('socket') ||
        m.contains('failed host lookup') ||
        m.contains('connection') ||
        m.contains('timed out') ||
        m.contains('network');
  }

  static SyncException _map(Object e) {
    if (e is SyncException) return e;
    if (e is SocketException ||
        e is TimeoutException ||
        e is HttpException ||
        e is http.ClientException ||
        e is HandshakeException) {
      return SyncOffline(e.toString());
    }
    if (e is AuthException) {
      return _looksOffline(e.message)
          ? SyncOffline(e.message)
          : SyncSignInNeeded(e.message);
    }
    if (e is PostgrestException) {
      final code = e.code ?? '';
      // Only 3-digit codes are HTTP statuses. Postgres codes such as
      // 23514 (a rule refused the row) are also numbers but mean
      // "rejected", not "the server is down".
      final number = int.tryParse(code);
      final status = code.length == 3 ? number : null;
      if (status != null && (status >= 500 || status == 429 || status == 408)) {
        return SyncOffline(e.message);
      }
      // Missing table or function: an update in supabase/migrations
      // has not been run yet.
      if (const {'PGRST202', 'PGRST205', '42P01', '42883'}.contains(code)) {
        return SyncNotSetUp(e.message);
      }
      if (status == 401 ||
          code.startsWith('PGRST30') ||
          code == '28000' ||
          e.message.contains('JWT')) {
        return SyncSignInNeeded(e.message);
      }
      return SyncRejected(e.message);
    }
    return SyncRejected(e.toString());
  }
}
