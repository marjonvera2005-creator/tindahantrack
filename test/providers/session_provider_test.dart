import 'package:flutter_test/flutter_test.dart';
import 'package:tindahantrack/providers/session_provider.dart';
import 'package:tindahantrack/services/auth_service.dart';
import 'package:tindahantrack/services/device_owner_store.dart';

import '../helpers/fakes.dart';

Future<void> until(bool Function() condition) async {
  for (var i = 0; i < 200 && !condition(); i++) {
    await Future<void>.delayed(const Duration(milliseconds: 5));
  }
  expect(condition(), isTrue);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('signed-out phone has no session', () async {
    final app = TestApp.create();
    await app.init();
    expect(app.session.state, SessionState.idle);
    expect(app.session.hasSession, isFalse);
  });

  test('sign-in opens the database and reaches ready', () async {
    // Regression: the session used to stay "opening" forever after sign-in.
    final app = TestApp.create();
    await app.init();
    await app.auth.signIn('mila.santos@example.com', 'pw12345678');
    await until(() => app.session.state == SessionState.ready);
    expect(app.session.needsStoreSetup, isTrue);

    await app.session.createStore('Tindahan ni Aling Nena');
    expect(app.session.needsStoreSetup, isFalse);
    expect(app.session.settings?.storeName, 'Tindahan ni Aling Nena');
  });

  test('renaming the store updates the provider through the change bus',
      () async {
    final app = TestApp.create();
    await app.init();
    await app.auth.signIn('mila.santos@example.com', 'pw12345678');
    await until(() => app.session.state == SessionState.ready);
    await app.session.createStore('Tindahan ni Aling Nena');

    await app.session.session.settings.renameStore('Nena Store');
    await until(() => app.session.settings?.storeName == 'Nena Store');
  });

  test('sign-out closes the session; signing back in reopens the same data',
      () async {
    final app = TestApp.create();
    await app.init();
    await app.auth.signIn('mila.santos@example.com', 'pw12345678');
    await until(() => app.session.state == SessionState.ready);
    await app.session.createStore('Tindahan ni Aling Nena');

    await app.auth.signOut();
    await until(() => app.session.state == SessionState.idle);
    expect(app.session.hasSession, isFalse);

    await app.auth.signIn('mila.santos@example.com', 'pw12345678');
    await until(() => app.session.state == SessionState.ready);
    expect(app.session.settings?.storeName, 'Tindahan ni Aling Nena');
  });

  test('restart while signed in opens straight to ready', () async {
    final first = TestApp.create();
    await first.init();
    await first.auth.signIn('mila.santos@example.com', 'pw12345678');
    await until(() => first.session.state == SessionState.ready);
    await first.session.createStore('Tindahan ni Aling Nena');
    await first.session.session.close();

    final restarted =
        TestApp.create(store: first.store, dbPath: first.dbPath);
    restarted.authService.nextOutcome = const AuthSuccess(
      DeviceOwner(userId: 'user-1', email: 'mila.santos@example.com'),
    );
    await restarted.init();
    await until(() => restarted.session.state == SessionState.ready);
    expect(restarted.session.needsStoreSetup, isFalse);
  });
}
