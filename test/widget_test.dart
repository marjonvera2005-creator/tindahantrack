import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tindahantrack/app.dart';
import 'package:tindahantrack/core/theme/app_icons.dart';
import 'package:tindahantrack/core/theme/app_theme.dart';
import 'package:tindahantrack/core/widgets/quantity_input.dart';
import 'package:tindahantrack/features/authentication/screens/pin_lock_screen.dart';
import 'package:tindahantrack/features/settings/screens/component_gallery_screen.dart';
import 'package:tindahantrack/features/shell/app_shell.dart';
import 'package:tindahantrack/models/enums.dart';
import 'package:tindahantrack/providers/session_provider.dart';
import 'package:tindahantrack/services/device_owner_store.dart';
import 'package:tindahantrack/session/owner_session.dart';

import 'helpers/db.dart';
import 'helpers/fakes.dart';

Future<TestApp> pumpApp(WidgetTester tester, {TestApp? app}) async {
  final t = app ?? TestApp.create();
  await tester.pumpWidget(
    TindahanTrackApp(
      services: t.services,
      auth: t.auth,
      lock: t.lock,
      session: t.session,
    ),
  );
  await tester.runAsync(t.init);
  await tester.pumpAndSettle();
  return t;
}

/// Lets database work finish: it may use real I/O (runAsync) and timers
/// (pump), so alternate both until the session is ready.
Future<void> settleSession(WidgetTester tester, TestApp app) async {
  for (var i = 0; i < 100; i++) {
    if (app.session.state == SessionState.ready ||
        app.session.state == SessionState.failed) {
      break;
    }
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 10)),
    );
    await tester.pump(const Duration(milliseconds: 20));
  }
  expect(app.session.state, SessionState.ready, reason: app.session.error);
  await tester.pumpAndSettle();
}

Future<void> tapPinDigits(WidgetTester tester, String pin) async {
  for (final d in pin.split('')) {
    await tester.tap(find.text(d).last);
    await tester.pump();
  }
}

void main() {
  testWidgets(
      'new owner: welcome, create account, store name, skip PIN, reach Home',
      (tester) async {
    final app = await pumpApp(tester);
    expect(find.text('Get started'), findsOneWidget);

    await tester.tap(find.text('Get started'));
    await tester.pumpAndSettle();
    expect(find.text('Create your account'), findsOneWidget);

    // Submitting empty fields shows inline errors, nothing is sent.
    final submit = find.widgetWithText(FilledButton, 'Create account');
    await tester.ensureVisible(submit);
    await tester.tap(submit);
    await tester.pumpAndSettle();
    expect(find.text('Enter a valid email address.'), findsOneWidget);

    final fields = find.byType(TextField);
    await tester.enterText(fields.at(0), 'mila.santos@example.com');
    await tester.enterText(fields.at(1), 'tindahan@2026');
    await tester.enterText(fields.at(2), 'tindahan@2026');
    await tester.ensureVisible(submit);
    await tester.tap(submit);
    await tester.runAsync(() => Future<void>.delayed(Duration.zero));
    await tester.pumpAndSettle();
    await settleSession(tester, app);

    // Store information step (saved in the phone database).
    expect(find.text("What's your store called?"), findsOneWidget);
    await tester.tap(find.widgetWithText(FilledButton, 'Continue'));
    await tester.pumpAndSettle();
    expect(find.text('Enter your store name.'), findsOneWidget);
    await tester.enterText(find.byType(TextField), 'Tindahan ni Aling Nena');
    await tester.tap(find.widgetWithText(FilledButton, 'Continue'));
    await tester.runAsync(() => Future<void>.delayed(Duration.zero));
    await tester.pumpAndSettle();

    expect(find.text('Lock the app with a PIN?'), findsOneWidget);
    await tester.tap(find.text('Skip for now'));
    await tester.runAsync(() => Future<void>.delayed(Duration.zero));
    await tester.pumpAndSettle();
    expect(find.byType(AppShell), findsOneWidget);
    // Home shows the store name from the database.
    expect(find.text('Tindahan ni Aling Nena'), findsOneWidget);
    await tester.runAsync(() => app.session.session.close());
  });

  testWidgets('returning owner with a PIN must unlock first', (tester) async {
    final app = TestApp.create();
    const owner =
        DeviceOwner(userId: 'user-1', email: 'mila.santos@example.com');
    await tester.runAsync(() async {
      await app.services.ownerStore.save(owner);
      await app.services.pinService.setPin('4827');
      // Store already set up on this phone.
      final s = await OwnerSession.open(owner,
          factory: testDbFactory(), path: app.dbPath);
      await s.settings.createStore('Tindahan ni Aling Nena');
      await s.close();
    });
    await pumpApp(tester, app: app);
    // The PIN screen waits for the store data (staff PINs live there).
    await settleSession(tester, app);

    expect(find.byType(PinLockScreen), findsOneWidget);

    await tester.runAsync(() => tapPinDigits(tester, '1111'));
    await tester.runAsync(() => Future<void>.delayed(Duration.zero));
    await tester.pumpAndSettle();
    expect(find.textContaining('Wrong PIN'), findsOneWidget);

    await tester.runAsync(() => tapPinDigits(tester, '4827'));
    await tester.runAsync(() => Future<void>.delayed(Duration.zero));
    await tester.pumpAndSettle();
    expect(find.byType(PinLockScreen), findsNothing);
    expect(find.byType(AppShell), findsOneWidget);
    expect(find.text('Tindahan ni Aling Nena'), findsOneWidget);
    await tester.runAsync(() => app.session.session.close());
  });

  testWidgets('component gallery renders every section without errors',
      (tester) async {
    await tester.pumpWidget(
      MaterialApp(theme: AppTheme.light(), home: const ComponentGalleryScreen()),
    );
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text('Loading placeholder'),
      400,
      scrollable: find.byType(Scrollable).first,
    );
    expect(tester.takeException(), isNull);
  });

  group('QuantityInput', () {
    Future<TextEditingController> pumpInput(
      WidgetTester tester,
      ProductUnit unit,
    ) async {
      final controller = TextEditingController();
      addTearDown(controller.dispose);
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light(),
          home: Scaffold(
            body: Padding(
              padding: const EdgeInsets.all(16),
              child: QuantityInput(
                label: 'Quantity',
                controller: controller,
                unit: unit,
              ),
            ),
          ),
        ),
      );
      return controller;
    }

    testWidgets('pcs field refuses a decimal point', (tester) async {
      final controller = await pumpInput(tester, ProductUnit.piece);
      await tester.enterText(find.byType(TextField), '1.5');
      expect(controller.text, isEmpty);
      await tester.enterText(find.byType(TextField), '24');
      expect(controller.text, '24');
    });

    testWidgets('kg field accepts up to 3 decimals', (tester) async {
      final controller = await pumpInput(tester, ProductUnit.kilogram);
      await tester.enterText(find.byType(TextField), '1.25');
      expect(controller.text, '1.25');
      await tester.enterText(find.byType(TextField), '1.2345');
      expect(controller.text, '1.25');
    });

    testWidgets('plus and minus step by 1 and never go below 0',
        (tester) async {
      final controller = await pumpInput(tester, ProductUnit.kilogram);
      await tester.tap(find.byIcon(AppIcons.plus));
      await tester.tap(find.byIcon(AppIcons.plus));
      expect(controller.text, '2');
      controller.text = '0.5';
      await tester.tap(find.byIcon(AppIcons.minus));
      expect(controller.text, '0');
      await tester.tap(find.byIcon(AppIcons.minus));
      expect(controller.text, '0');
    });
  });
}
