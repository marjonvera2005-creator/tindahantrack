import 'dart:async';

import 'package:flutter/foundation.dart';

import '../core/database/app_database.dart';
import '../core/events/local_change_bus.dart';
import '../services/connectivity_service.dart';
import '../services/stock_alert_service.dart';
import 'sync_api.dart';
import '../repositories/transaction_numbers.dart';
import 'sync_store.dart';
import 'sync_tables.dart';

/// How a sync round ended.
enum SyncOutcome { done, offline, signInNeeded, disabled, busy }

/// What a cloud restore found (new phone, empty database).
enum RestoreOutcome { restored, nothingInCloud, offline, signInNeeded, disabled }

/// Backs up the phone to Supabase and brings cloud changes down
/// (docs section 10). The phone stays the main copy: everything works
/// without internet and waits here until a round succeeds.
///
/// Runs on app start, when the internet comes back, 10 seconds after the
/// last change, every 15 minutes, and on "Sync now". One round at a time.
class SyncService extends ChangeNotifier {
  SyncService({
    required this.database,
    required this.ownerId,
    required this.changes,
    required this.connectivity,
    required this.alerts,
    this.api,
    DateTime Function()? now,
    SyncStore? store,
    String? deviceCode,
  }) : _now = now ?? DateTime.now,
       store = store ?? SyncStore(database, ownerId, deviceCode: deviceCode);

  final AppDatabase database;
  final String ownerId;
  final LocalChangeBus changes;
  final ConnectivityService connectivity;
  final StockAlertService alerts;

  /// Null when cloud settings are missing (tests): sync stays off.
  final SyncApi? api;
  final SyncStore store;
  final DateTime Function() _now;

  static const Duration debounce = Duration(seconds: 10);
  /// While the app is open: a price changed on one phone shows on the
  /// other (for example the staff's) within about this long.
  static const Duration periodic = Duration(minutes: 2);
  static const List<Duration> backoff = [
    Duration(seconds: 5),
    Duration(seconds: 15),
    Duration(minutes: 1),
    Duration(minutes: 5),
    Duration(minutes: 15),
  ];

  bool get enabled => api != null;

  // ---- status shown on screen ----
  bool _syncing = false;
  bool _needsSignIn = false;
  int _waiting = 0;
  int _failed = 0;
  int _conflicts = 0;
  DateTime? _lastBackup;
  String? _lastError;

  bool get syncing => _syncing;
  bool get online => connectivity.online.value;
  bool get needsSignIn => _needsSignIn;

  /// Changes not yet confirmed by the server.
  int get waiting => _waiting;
  int get failed => _failed;
  int get conflicts => _conflicts;
  bool get hasProblems => _failed > 0 || _conflicts > 0;
  DateTime? get lastBackup => _lastBackup;
  String? get lastError => _lastError;

  Future<SyncOutcome>? _running;
  Timer? _debounceTimer;
  Timer? _periodicTimer;
  Timer? _retryTimer;
  Timer? _countsTimer;
  StreamSubscription<Set<AppTable>>? _changesSub;
  int _failures = 0;
  bool _stopped = false;
  bool _started = false;

  /// Begins automatic syncing. Safe to call once per session.
  Future<void> start() async {
    await refreshCounts();
    if (!enabled || _started) return;
    _started = true;
    connectivity.online.addListener(_onConnectivity);
    _changesSub = changes.changes.listen((_) {
      _scheduleCounts();
      _debounceTimer?.cancel();
      _debounceTimer = Timer(debounce, () async {
        await refreshCounts();
        if (_waiting > 0) unawaited(sync());
      });
    });
    _periodicTimer = Timer.periodic(periodic, (_) => sync());
    // After the first screen is up.
    _retryTimer = Timer(const Duration(seconds: 2), sync);
  }

  Future<void> stop() async {
    _stopped = true;
    connectivity.online.removeListener(_onConnectivity);
    _debounceTimer?.cancel();
    _periodicTimer?.cancel();
    _retryTimer?.cancel();
    _countsTimer?.cancel();
    await _changesSub?.cancel();
    final running = _running;
    if (running != null) {
      await running.timeout(
        const Duration(seconds: 5),
        onTimeout: () => SyncOutcome.busy,
      );
    }
  }

  void _onConnectivity() {
    notifyListeners();
    if (online) {
      _failures = 0;
      unawaited(sync());
    }
  }

  void _scheduleCounts() {
    _countsTimer?.cancel();
    _countsTimer = Timer(const Duration(milliseconds: 300), refreshCounts);
  }

  Future<void> refreshCounts() async {
    if (_stopped) return;
    try {
      final c = await store.counts();
      _waiting = c.waiting;
      _failed = c.failed;
      _conflicts = c.conflicts;
      _lastBackup = await store.lastBackup();
    } catch (_) {
      return; // database closing
    }
    if (!_stopped) notifyListeners();
  }

  /// One full round: upload everything waiting, then download changes.
  /// [manual] ("Sync now") checks the internet first and skips the wait.
  Future<SyncOutcome> sync({bool manual = false}) {
    if (!enabled) return Future.value(SyncOutcome.disabled);
    if (_stopped) return Future.value(SyncOutcome.disabled);
    final running = _running;
    if (running != null) return running;
    final run = _round(manual).whenComplete(() => _running = null);
    _running = run;
    return run;
  }

  Future<SyncOutcome> _round(bool manual) async {
    _retryTimer?.cancel();
    if (manual) await connectivity.check();
    if (!online) return SyncOutcome.offline;
    if (!api!.hasSession) {
      _setSignInNeeded();
      return SyncOutcome.signInNeeded;
    }

    _syncing = true;
    _lastError = null;
    notifyListeners();
    try {
      final more = await _guardAuth(_push);
      // Stock recalculated from another phone's movements goes up in the
      // same round, so the other phone sees it without waiting.
      if (await _guardAuth(_pull)) await _guardAuth(_push);
      _needsSignIn = false;
      _failures = 0;
      await refreshCounts();
      // "Last backed up" moves only when every change was confirmed.
      if (_waiting == 0) await store.setLastBackup(_now().toUtc());
      if (more && !_stopped) {
        _retryTimer = Timer(const Duration(seconds: 1), sync);
      }
      _log('done, waiting=$_waiting failed=$_failed conflicts=$_conflicts');
      return SyncOutcome.done;
    } on SyncSignInNeeded catch (e) {
      _lastError = e.message;
      _log('sign in needed: ${e.message}');
      _setSignInNeeded();
      return SyncOutcome.signInNeeded;
    } on SyncOffline catch (e) {
      _lastError = e.message;
      _log('offline: ${e.message}');
      _scheduleRetry();
      return SyncOutcome.offline;
    } catch (e) {
      // Unexpected (for example a local database error): try again later.
      _lastError = e.toString();
      _log('error: $e');
      _scheduleRetry();
      return SyncOutcome.offline;
    } finally {
      _syncing = false;
      await refreshCounts();
    }
  }

  final Set<String> _notSetUp = {};

  /// Tables the server does not have yet: their rows wait on the phone
  /// until the SQL update in supabase/migrations is run.
  Set<String> get tablesNotSetUp => Set.unmodifiable(_notSetUp);

  void _skipNotSetUp(SyncTable t, SyncNotSetUp e) {
    if (_notSetUp.add(t.name)) {
      _log('${t.name} not set up on the server yet: ${e.message}');
      notifyListeners();
    }
  }

  /// One line per round in the debug log (adb logcat), never data.
  static void _log(String message) => debugPrint('TindahanTrack sync: $message');

  void _setSignInNeeded() {
    _needsSignIn = true;
    notifyListeners();
  }

  void _scheduleRetry() {
    if (_stopped) return;
    final delay = backoff[_failures.clamp(0, backoff.length - 1)];
    _failures++;
    _retryTimer?.cancel();
    _retryTimer = Timer(delay, sync);
  }

  /// Runs [step]; on an expired session refreshes once and tries again.
  Future<T> _guardAuth<T>(Future<T> Function() step) async {
    try {
      return await step();
    } on SyncSignInNeeded {
      if (!await api!.refreshSession()) rethrow;
      return step();
    }
  }

  // ---- push ----

  static const int _batch = 500;

  /// Returns true when more rows are waiting than one round sends.
  Future<bool> _push() async {
    var more = false;
    for (final t in SyncTable.pushOrder) {
      final rows = await store.pending(t, limit: _batch);
      if (rows.isEmpty) continue;
      if (rows.length == _batch) more = true;
      try {
        if (t == SyncTable.sales) {
          await _pushSales(rows);
        } else {
          await _pushRows(t, rows);
        }
        _notSetUp.remove(t.name);
      } on SyncNotSetUp catch (e) {
        _skipNotSetUp(t, e);
      }
    }
    return more;
  }

  Future<void> _pushRows(SyncTable t, List<Map<String, Object?>> rows) async {
    final byKey = {for (final r in rows) r[t.key]! as String: r};
    List<PushResult> results;
    try {
      results = await api!.pushRows(
        t.name,
        rows.map(SyncFormat.toRemote).toList(),
      );
    } on SyncRejected {
      // One bad row fails the whole batch on the server; find it.
      results = [];
      for (final r in rows) {
        try {
          results.addAll(
            await api!.pushRows(t.name, [SyncFormat.toRemote(r)]),
          );
        } on SyncRejected catch (e) {
          _log('${t.name} row refused: ${e.message}');
          await store.markFailed(t, r[t.key]! as String, e.message);
        }
      }
    }
    for (final res in results) {
      final sent = byKey[res.key];
      if (sent == null) continue;
      await _applyResult(t, sent, res);
    }
  }

  Future<void> _pushSales(List<Map<String, Object?>> sales) async {
    const t = SyncTable.sales;
    for (var sale in sales) {
      final id = sale['id']! as String;
      final items = await store.saleItems(id);
      // A number another phone already used is renumbered and sent again.
      for (var attempt = 0; ; attempt++) {
        try {
          final res = await api!.pushSale(
            SyncFormat.toRemote(sale),
            items.map(SyncFormat.toRemote).toList(),
          );
          await _applyResult(t, sale, res);
          break;
        } on SyncRejected catch (e) {
          if (attempt < 3 && TransactionNumbers.isNumberTaken(e.message)) {
            final renamed = await store.renumberSale(id);
            if (renamed != null) {
              _log('sale number taken, now ${renamed['transaction_no']}');
              sale = renamed;
              continue;
            }
          }
          _log('sale refused: ${e.message}');
          await store.markFailed(t, id, e.message);
          break;
        }
      }
    }
  }

  Future<void> _applyResult(
    SyncTable t,
    Map<String, Object?> sent,
    PushResult res,
  ) async {
    if (res.saved) {
      await store.markSynced(t, sent);
    } else if (res.result == 'conflict' && res.serverRow != null) {
      if (await store.absorbStockConflict(t, sent, res.serverRow!)) return;
      await store.saveConflict(t, sent, res.serverRow!, _now());
    }
  }

  // ---- pull ----

  /// Returns true when stock was recalculated (rows wait for upload).
  Future<bool> _pull() async {
    var recalculated = false;
    final touched = <AppTable>{};
    for (final t in SyncTable.pullOrder) {
      try {
        if (await _pullTable(t)) touched.add(t.appTable);
        _notSetUp.remove(t.name);
      } on SyncNotSetUp catch (e) {
        _skipNotSetUp(t, e);
      }
    }
    // Two phones may have changed the same product's stock: the
    // movements from both are here now, so stock follows them.
    if (touched.contains(AppTable.stockMovements) ||
        touched.contains(AppTable.products)) {
      if (await store.recalculateStock()) {
        recalculated = true;
        touched.add(AppTable.products);
        _log('stock recalculated from movements');
      }
    }
    await _afterRemoteChanges(touched);
    return recalculated;
  }

  /// Downloads every row of [t] changed since the last pull.
  Future<bool> _pullTable(SyncTable t) async {
    var changed = false;
    var cursor = await store.cursor(t);
    while (true) {
      final rows = await api!.pull(
        t.name,
        afterTime: cursor.time,
        afterKey: t == SyncTable.settings ? null : cursor.key,
        limit: _batch,
      );
      if (rows.isEmpty) break;
      if (await store.applyRemote(t, rows, _now())) changed = true;
      final last = rows.last;
      final time = last['server_updated_at']! as String;
      final key = last[t.key]! as String;
      await store.saveCursor(t, time, key);
      cursor = (time: time, key: key);
      if (rows.length < _batch || t == SyncTable.settings) break;
    }
    return changed;
  }

  /// Stock states follow the downloaded numbers without phone alerts, then
  /// screens reload.
  Future<void> _afterRemoteChanges(Set<AppTable> touched) async {
    if (touched.isEmpty) return;
    await alerts.evaluate(notify: false);
    changes.emit(touched);
  }

  // ---- restore and conflicts ----

  /// New phone: download the store from the cloud. Used by store setup
  /// before asking for a store name.
  Future<RestoreOutcome> restore() async {
    if (!enabled) return RestoreOutcome.disabled;
    if (!await connectivity.check()) return RestoreOutcome.offline;
    if (!api!.hasSession) return RestoreOutcome.signInNeeded;
    final running = _running;
    if (running != null) await running;
    try {
      await _guardAuth(_pull);
    } on SyncSignInNeeded {
      return RestoreOutcome.signInNeeded;
    } on SyncException {
      return RestoreOutcome.offline;
    }
    await refreshCounts();
    final hasStore =
        (await database.db.query('settings', limit: 1)).isNotEmpty;
    return hasStore ? RestoreOutcome.restored : RestoreOutcome.nothingInCloud;
  }

  Future<List<SyncConflict>> openConflicts() => store.openConflicts();

  Future<List<FailedRow>> failedRows() => store.failedRows();

  Future<void> keepLocal(SyncConflict c) async {
    await store.keepLocal(c, _now());
    await refreshCounts();
    unawaited(sync());
  }

  Future<void> keepRemote(SyncConflict c) async {
    await store.keepRemote(c, _now());
    await _afterRemoteChanges({c.table.appTable});
    await refreshCounts();
  }

  /// After signing in again from the Sync screen.
  void signedInAgain() {
    _needsSignIn = false;
    notifyListeners();
    unawaited(sync(manual: true));
  }
}
