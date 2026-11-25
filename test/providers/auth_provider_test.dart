import 'package:flutter_test/flutter_test.dart';
import 'package:tindahantrack/providers/auth_provider.dart';
import 'package:tindahantrack/services/auth_service.dart';

import '../helpers/fakes.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('starts signed out on a new phone', () async {
    final app = TestApp.create();
    await app.auth.init();
    expect(app.auth.status, AuthStatus.signedOut);
  });

  test('successful sign-in is remembered on the phone', () async {
    final app = TestApp.create();
    await app.auth.init();
    final outcome = await app.auth.signIn('mila.santos@example.com', 'pw12345678');
    expect(outcome, isA<AuthSuccess>());
    expect(app.auth.status, AuthStatus.signedIn);

    // A fresh start (no cloud session, e.g. offline) is still signed in.
    final restarted = TestApp.create(store: app.store);
    await restarted.auth.init();
    expect(restarted.auth.status, AuthStatus.signedIn);
    expect(restarted.auth.owner?.email, 'mila.santos@example.com');
    expect(restarted.auth.hasCloudSession, isFalse);
  });

  test('losing the cloud session does not sign the owner out', () async {
    final app = TestApp.create();
    await app.auth.init();
    await app.auth.signIn('mila.santos@example.com', 'pw12345678');
    app.authService.emitCloudSession(false);
    await Future<void>.delayed(Duration.zero);
    expect(app.auth.status, AuthStatus.signedIn);
    expect(app.auth.hasCloudSession, isFalse);
  });

  test('failed sign-in keeps the phone signed out', () async {
    final app = TestApp.create();
    await app.auth.init();
    app.authService.nextOutcome = const AuthFailed(AuthFailure.noInternet);
    final outcome = await app.auth.signIn('a@b.co', 'x');
    expect((outcome as AuthFailed).failure, AuthFailure.noInternet);
    expect(app.auth.status, AuthStatus.signedOut);
    expect(await app.services.ownerStore.read(), isNull);
  });

  test('sign-out clears the owner and the PIN', () async {
    final app = TestApp.create();
    await app.auth.init();
    await app.auth.signIn('mila.santos@example.com', 'pw12345678');
    await app.services.pinService.setPin('4827');

    await app.auth.signOut();
    expect(app.auth.status, AuthStatus.signedOut);
    expect(await app.services.ownerStore.read(), isNull);
    expect(await app.services.pinService.hasPin(), isFalse);
    expect(await app.services.pinService.isOfferDone(), isFalse);
    expect(app.authService.signOutCalls, 1);
  });
}
