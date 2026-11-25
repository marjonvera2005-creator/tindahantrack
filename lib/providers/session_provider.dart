import 'dart:async';

import 'package:flutter/foundation.dart';

import '../core/database/app_database.dart';
import '../core/utils/result.dart';
import '../models/store_settings.dart';
import '../services/device_owner_store.dart';
import '../services/backup_service.dart';
import '../services/connectivity_service.dart';
import '../services/local_notification_service.dart';
import '../sync/sync_api.dart';
import '../session/owner_session.dart';
import 'auth_provider.dart';

enum SessionState { idle, opening, ready, failed }

typedef SessionOpener = Future<OwnerSession> Function(DeviceOwner owner);

/// Opens the signed-in owner's database and closes it on sign-out.
///
/// Also keeps the store settings handy, because the first screen shown
/// depends on whether store setup is finished.
class SessionProvider extends ChangeNotifier {
  SessionProvider({
    required AuthProvider auth,
    SessionOpener? opener,
    LocalNotificationService? notifier,
    SyncApi? syncApi,
    ConnectivityService? connectivity,
  })  // Named parameters cannot be private, so assign explicitly.
      // ignore: prefer_initializing_formals
      : _auth = auth,
        _notifier = notifier ?? SilentNotificationService(),
        _opener = opener ??
            ((owner) => OwnerSession.open(
                  owner,
                  notifier: notifier,
                  syncApi: syncApi,
                  connectivity: connectivity,
                )) {
    _auth.addListener(_onAuthChanged);
  }

  final AuthProvider _auth;
  final SessionOpener _opener;
  final LocalNotificationService _notifier;

  SessionState _state = SessionState.idle;
  OwnerSession? _session;
  StoreSettings? _settings;
  String? _error;
  bool _needsNotificationPrompt = false;
  int _generation = 0;
  StreamSubscription<Set<AppTable>>? _settingsSub;

  SessionState get state => _state;
  String? get error => _error;
  StoreSettings? get settings => _settings;

  /// The open session. Only call while [state] is ready.
  OwnerSession get session => _session!;
  bool get hasSession => _session != null;

  bool get needsStoreSetup => _state == SessionState.ready && _settings == null;

  /// True once per owner per phone, until the "Allow notifications?" step
  /// is answered. Skipped when notifications are already allowed.
  bool get needsNotificationPrompt =>
      _state == SessionState.ready && _needsNotificationPrompt;

  Future<void> finishNotificationPrompt() async {
    _needsNotificationPrompt = false;
    notifyListeners();
    final s = _session;
    if (s != null) await s.notifications.markPermissionPromptDone();
  }

  /// Call once at start-up, after AuthProvider.init().
  Future<void> init() => _onAuthChanged();

  Future<void> retry() => _open(force: true);

  Future<Result<StoreSettings>> createStore(String storeName) async {
    final result = await session.settings.createStore(storeName);
    if (result case Ok(:final value)) {
      _settings = value;
      notifyListeners();
    }
    return result;
  }

  /// Replaces this phone's data with a backup file (docs section 10.8).
  ///
  /// The file is checked first; a safety backup of the current data is
  /// saved before anything changes. Returns a problem, or null when done.
  Future<BackupProblem?> restoreFromFile(
    String path,
    BackupService backups,
  ) async {
    final current = _session;
    if (current == null) return BackupProblem.notBackup;
    final problem = await backups.check(path, current.ownerId);
    if (problem != null) return problem;

    await backups.create(current.database, label: 'before-restore');
    final dbPath = current.database.path;
    await _close(notify: false);
    await BackupService.replaceDatabaseFile(path, dbPath);
    await _open(force: true);

    final reopened = _session;
    if (reopened != null) {
      await reopened.sync.store.markAllPending();
      await reopened.sync.refreshCounts();
      unawaited(reopened.sync.sync());
    }
    return null;
  }

  Future<void> _onAuthChanged() async {
    final owner = _auth.owner;
    if (_auth.status == AuthStatus.signedIn && owner != null) {
      if (_session?.ownerId != owner.userId) await _open();
    } else if (_auth.status == AuthStatus.signedOut) {
      await _close();
    }
  }

  Future<void> _open({bool force = false}) async {
    final owner = _auth.owner;
    if (owner == null) return;
    if (!force && _state == SessionState.opening) return;
    // Close first: _close() bumps the generation, so take ours after it.
    // A later sign-out or re-open bumps it again and this open is dropped.
    await _close(notify: false);
    final generation = ++_generation;
    _state = SessionState.opening;
    _error = null;
    notifyListeners();
    try {
      final session = await _opener(owner);
      final settings = await session.settings.load();
      final needsPrompt = await _checkNotificationPrompt(session);
      if (generation != _generation) {
        await session.close();
        return;
      }
      _session = session;
      _settings = settings;
      _needsNotificationPrompt = needsPrompt;
      _settingsSub = session.changes
          .watch({AppTable.settings})
          .listen((_) => _reloadSettings());
      _state = SessionState.ready;
    } catch (e) {
      if (generation != _generation) return;
      _error = e.toString();
      _state = SessionState.failed;
    }
    notifyListeners();
  }

  Future<bool> _checkNotificationPrompt(OwnerSession session) async {
    if (await session.notifications.permissionPromptDone()) return false;
    bool allowed;
    try {
      allowed = await _notifier.areEnabled();
    } catch (_) {
      allowed = true; // Can't ask on this phone; don't block start-up.
    }
    if (allowed) await session.notifications.markPermissionPromptDone();
    return !allowed;
  }

  Future<void> _reloadSettings() async {
    final s = _session;
    if (s == null) return;
    _settings = await s.settings.load();
    notifyListeners();
  }

  Future<void> _close({bool notify = true}) async {
    _generation++;
    await _settingsSub?.cancel();
    _settingsSub = null;
    final s = _session;
    _session = null;
    _settings = null;
    _needsNotificationPrompt = false;
    _state = SessionState.idle;
    if (s != null) await s.close();
    if (notify) notifyListeners();
  }

  @override
  void dispose() {
    _auth.removeListener(_onAuthChanged);
    _settingsSub?.cancel();
    _session?.close();
    super.dispose();
  }
}
