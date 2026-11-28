import 'dart:async';

import 'package:tindahantrack/app_services.dart';
import 'package:tindahantrack/core/storage/key_value_store.dart';
import 'package:tindahantrack/providers/app_lock_provider.dart';
import 'package:tindahantrack/providers/auth_provider.dart';
import 'package:tindahantrack/providers/session_provider.dart';
import 'package:tindahantrack/session/owner_session.dart';
import 'package:tindahantrack/services/auth_service.dart';
import 'package:tindahantrack/services/device_owner_store.dart';
import 'package:tindahantrack/services/pin_service.dart';

import 'db.dart';

/// Auth service that never touches the network.
class FakeAuthService implements AuthService {
  AuthOutcome nextOutcome = const AuthSuccess(
    DeviceOwner(userId: 'user-1', email: 'mila.santos@example.com'),
  );
  bool cloudSession = false;
  int signOutCalls = 0;
  final _changes = StreamController<bool>.broadcast();

  void emitCloudSession(bool active) {
    cloudSession = active;
    _changes.add(active);
  }

  @override
  Future<AuthOutcome> signIn(String email, String password) async =>
      nextOutcome;

  @override
  Future<AuthOutcome> createAccount(String email, String password) async =>
      nextOutcome;

  @override
  Future<void> signOut() async {
    signOutCalls++;
    cloudSession = false;
  }

  final _recoveries = StreamController<DeviceOwner>.broadcast();

  /// Simulates the reset link opening the app.
  void emitRecovery(DeviceOwner owner) => _recoveries.add(owner);

  @override
  Stream<DeviceOwner> get passwordRecoveries => _recoveries.stream;

  AuthFailure? nextResetFailure;
  AuthFailure? nextChangeFailure;
  final List<String> calls = [];

  @override
  Future<AuthFailure?> sendResetCode(String email) async {
    calls.add('code:$email');
    return nextResetFailure;
  }

  @override
  Future<AuthOutcome> resetWithCode(
    String email,
    String code,
    String newPassword,
  ) async {
    calls.add('reset:$email:$code:$newPassword');
    return nextOutcome;
  }

  @override
  Future<AuthFailure?> changePassword(String newPassword) async {
    calls.add('change:$newPassword');
    return nextChangeFailure;
  }

  @override
  bool get hasCloudSession => cloudSession;

  @override
  Stream<bool> get cloudSessionChanges => _changes.stream;
}

/// PIN service with a fast hash that runs inline (no isolate) for tests.
PinService fastPinService(KeyValueStore store, {DateTime Function()? now}) =>
    PinService(store, iterations: 10, runHashInIsolate: false, now: now);

class TestApp {
  TestApp._(
    this.store,
    this.authService,
    this.services,
    this.auth,
    this.lock,
    this.session,
    this.dbPath,
  );

  final InMemoryKeyValueStore store;
  final FakeAuthService authService;
  final AppServices services;
  final AuthProvider auth;
  final AppLockProvider lock;
  final SessionProvider session;

  /// The owner's database file (real SQLite, temporary folder).
  final String dbPath;

  /// Builds the same objects main.dart builds, with fakes underneath.
  static TestApp create({InMemoryKeyValueStore? store, String? dbPath}) {
    final kv = store ?? InMemoryKeyValueStore();
    final fakeAuth = FakeAuthService();
    final services = AppServices(
      keyValueStore: kv,
      authService: fakeAuth,
      pinService: fastPinService(kv),
    );
    final auth = AuthProvider(
      authService: fakeAuth,
      ownerStore: services.ownerStore,
      pinService: services.pinService,
    );
    final lock = AppLockProvider(services.pinService);
    var last = AuthStatus.loading;
    auth.addListener(() {
      final previous = last;
      last = auth.status;
      if (previous != AuthStatus.loading && previous != auth.status) {
        lock.reload();
      }
    });
    final path = dbPath ?? tempDbPath();
    final session = SessionProvider(
      auth: auth,
      notifier: services.notifications,
      opener: (owner) => OwnerSession.open(
        owner,
        factory: testDbFactory(),
        path: path,
        notifier: services.notifications,
        pinIterations: 10,
        hashPinsInIsolate: false,
      ),
    );
    return TestApp._(kv, fakeAuth, services, auth, lock, session, path);
  }

  /// Same start-up order as main.dart.
  Future<void> init() async {
    await Future.wait([auth.init(), lock.init()]);
    await session.init();
  }
}
