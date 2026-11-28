import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tindahantrack/core/utils/password_rule.dart';
import 'package:tindahantrack/features/authentication/screens/auth_screen.dart';
import 'package:tindahantrack/features/authentication/screens/forgot_password_screen.dart';
import 'package:tindahantrack/providers/auth_provider.dart';
import 'package:tindahantrack/services/auth_service.dart';
import 'package:tindahantrack/services/device_owner_store.dart';

import 'helpers/fakes.dart';
import 'widget_test.dart' show pumpApp;

void main() {
  test('new owner passwords: 8+ characters with a symbol', () {
    expect(PasswordRule.check(''), PasswordProblem.empty);
    expect(PasswordRule.check('ab@1'), PasswordProblem.tooShort);
    expect(PasswordRule.check('tindahan2026'), PasswordProblem.noSymbol);
    expect(PasswordRule.check('1234 5678'), PasswordProblem.noSymbol);
    for (final ok in ['tindahan@2026', 'kerlyn#store', 'Sari!sari', r'pera$pera']) {
      expect(PasswordRule.check(ok), isNull, reason: ok);
    }
  });

  group('provider', () {
    TestWidgetsFlutterBinding.ensureInitialized();

    test('change password checks the current one first', () async {
      final app = TestApp.create();
      await app.auth.init();
      await app.auth.signIn('mila.santos@example.com', 'old@pass1');

      app.authService.nextOutcome =
          const AuthFailed(AuthFailure.invalidCredentials);
      expect(await app.auth.changePassword('wrong', 'new@pass1'),
          AuthFailure.invalidCredentials);
      expect(app.authService.calls.where((c) => c.startsWith('change')),
          isEmpty);

      app.authService.nextOutcome = const AuthSuccess(
        DeviceOwner(userId: 'user-1', email: 'mila.santos@example.com'),
      );
      expect(await app.auth.changePassword('old@pass1', 'new@pass1'), isNull);
      expect(app.authService.calls, contains('change:new@pass1'));
      expect(app.auth.status, AuthStatus.signedIn);
    });

    test('reset with the emailed code signs the owner in', () async {
      final app = TestApp.create();
      await app.auth.init();
      expect(await app.auth.sendResetCode('mila.santos@example.com'), isNull);
      final outcome = await app.auth
          .resetWithCode('mila.santos@example.com', '123456', 'new@pass1');
      expect(outcome, isA<AuthSuccess>());
      expect(app.auth.status, AuthStatus.signedIn);
    });
  });

  testWidgets('forgot password: code, then a new password with a symbol',
      (tester) async {
    tester.view.physicalSize = const Size(1080, 2340);
    tester.view.devicePixelRatio = 2.625;
    addTearDown(tester.view.reset);
    final app = await pumpApp(tester);
    await tester.tap(find.text('I already have an account'));
    await tester.pumpAndSettle();
    expect(find.textContaining("Staff: don't type your PIN"), findsOneWidget);

    await tester.ensureVisible(find.text('Forgot password?'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Forgot password?'));
    await tester.pumpAndSettle();
    expect(find.byType(ForgotPasswordScreen), findsOneWidget);
    await tester.enterText(find.byType(TextField), 'mila.santos@example.com');
    await tester.tap(find.text('Send reset email'));
    await tester.pumpAndSettle();
    expect(find.textContaining('We sent an email'), findsOneWidget);
    expect(find.textContaining('tap "Reset password"'), findsOneWidget);
    await tester.tap(find.text('The email has a number code instead'));
    await tester.pumpAndSettle();

    final fields = find.byType(TextField);
    await tester.enterText(fields.at(1), '123456');
    await tester.enterText(fields.at(2), 'newpass2026');
    await tester.enterText(fields.at(3), 'newpass2026');
    await tester.scrollUntilVisible(find.text('Save new password'), 200,
        scrollable: find
            .descendant(
              of: find.byType(ForgotPasswordScreen),
              matching: find.byType(Scrollable),
            )
            .first);
    await tester.tap(find.text('Save new password'));
    await tester.pumpAndSettle();
    expect(find.text('Add a symbol, like @ # ! or \$.'), findsOneWidget);
    expect(app.authService.calls.where((c) => c.startsWith('reset')), isEmpty);

    await tester.enterText(fields.at(2), 'new@pass2026');
    await tester.enterText(fields.at(3), 'new@pass2026');
    await tester.scrollUntilVisible(find.text('Save new password'), 200,
        scrollable: find
            .descendant(
              of: find.byType(ForgotPasswordScreen),
              matching: find.byType(Scrollable),
            )
            .first);
    await tester.tap(find.text('Save new password'));
    await tester.runAsync(() => Future<void>.delayed(Duration.zero));
    await tester.pumpAndSettle();
    expect(app.authService.calls,
        contains('reset:mila.santos@example.com:123456:new@pass2026'));
    expect(app.auth.status, AuthStatus.signedIn);
    expect(find.byType(AuthScreen), findsNothing);
  });

  testWidgets('the email link opens "Choose a new password", then signs in',
      (tester) async {
    tester.view.physicalSize = const Size(1080, 2340);
    tester.view.devicePixelRatio = 2.625;
    addTearDown(tester.view.reset);
    final app = await pumpApp(tester);
    expect(app.auth.status, AuthStatus.signedOut);

    app.authService.emitRecovery(const DeviceOwner(
      userId: 'user-1',
      email: 'mila.santos@example.com',
    ));
    await tester.pumpAndSettle();
    expect(find.text('Choose a new password'), findsOneWidget);

    final fields = find.byType(TextField);
    await tester.enterText(fields.at(0), 'short');
    await tester.enterText(fields.at(1), 'short');
    await tester.tap(find.text('Save new password'));
    await tester.pumpAndSettle();
    expect(find.text('Use at least 8 characters.'), findsOneWidget);

    await tester.enterText(fields.at(0), 'kerlyn@store');
    await tester.enterText(fields.at(1), 'kerlyn@store');
    await tester.tap(find.text('Save new password'));
    await tester.runAsync(() => Future<void>.delayed(Duration.zero));
    await tester.pumpAndSettle();
    expect(app.authService.calls, contains('change:kerlyn@store'));
    expect(app.auth.status, AuthStatus.signedIn);
    expect(find.text('Choose a new password'), findsNothing);
  });
}
