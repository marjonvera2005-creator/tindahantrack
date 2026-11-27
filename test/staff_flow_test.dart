import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tindahantrack/core/utils/result.dart';
import 'package:tindahantrack/features/authentication/screens/pin_lock_screen.dart';
import 'package:tindahantrack/features/shell/app_shell.dart';
import 'package:tindahantrack/models/enums.dart';
import 'package:tindahantrack/models/product.dart';
import 'package:tindahantrack/repositories/product_repository.dart';
import 'package:tindahantrack/services/device_owner_store.dart';
import 'package:tindahantrack/session/owner_session.dart';

import 'helpers/db.dart';
import 'helpers/fakes.dart';
import 'widget_test.dart' show pumpApp, settleSession, tapPinDigits;

void main() {
  testWidgets('staff PIN opens staff mode; Lock hands the phone back',
      (tester) async {
    tester.view.physicalSize = const Size(1080, 2340);
    tester.view.devicePixelRatio = 2.625;
    addTearDown(tester.view.reset);

    final app = TestApp.create();
    const owner =
        DeviceOwner(userId: 'user-1', email: 'mila.santos@example.com');
    await tester.runAsync(() async {
      await app.services.ownerStore.save(owner);
      await app.services.pinService.setPin('4827');
      final s = await OwnerSession.open(
        owner,
        factory: testDbFactory(),
        path: app.dbPath,
        pinIterations: 10,
        hashPinsInIsolate: false,
      );
      await s.settings.createStore('Tindahan ni Aling Nena');
      await s.products.create(const ProductDraft(
        name: 'Coke Mismo 290ml',
        unit: ProductUnit.bottle,
        sellingPriceCentavos: 2000,
        purchasePriceCentavos: 1500,
        openingStockMilli: 30000,
      )) as Ok<Product>;
      await s.staff.add(
        name: 'Ana',
        pin: '5678',
        pinLength: 4,
        isOwnerPin: app.services.pinService.isOwnerPin,
      );
      await s.close();
    });
    await pumpApp(tester, app: app);
    await settleSession(tester, app);
    expect(find.byType(PinLockScreen), findsOneWidget);

    Future<void> typePin(String pin) async {
      await tester.runAsync(() => tapPinDigits(tester, pin));
      for (var i = 0; i < 5; i++) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 20)),
        );
        await tester.pump(const Duration(milliseconds: 50));
      }
      await tester.pumpAndSettle();
    }

    // Ana's PIN: staff mode with three tabs and her name above them.
    await typePin('5678');
    expect(find.byType(PinLockScreen), findsNothing);
    expect(find.text('Staff: Ana'), findsOneWidget);
    final bar = find.byType(NavigationBar);
    expect(find.descendant(of: bar, matching: find.text('Sales')),
        findsOneWidget);
    expect(find.descendant(of: bar, matching: find.text('Reports')),
        findsNothing);
    expect(find.descendant(of: bar, matching: find.text('Settings')),
        findsNothing);
    expect(find.text('Add product'), findsNothing);

    // Products: price and stock, but no cost, profit or edit button.
    await tester.tap(find.descendant(of: bar, matching: find.text('Products')));
    await tester.pumpAndSettle();
    expect(find.byType(FloatingActionButton), findsNothing);
    await tester.tap(find.text('Coke Mismo 290ml'));
    await tester.pumpAndSettle();
    expect(find.text('₱20.00'), findsWidgets);
    expect(find.text('₱15.00'), findsNothing);
    expect(find.byIcon(Icons.edit_outlined), findsNothing);
    expect(find.text('Add stock'), findsNothing);
    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();

    // Lock: the PIN screen comes back; the owner's PIN opens everything.
    await tester.tap(find.text('Lock'));
    await tester.pumpAndSettle();
    expect(find.byType(PinLockScreen), findsOneWidget);
    await typePin('4827');
    expect(find.text('Staff: Ana'), findsNothing);
    expect(find.byType(AppShell), findsOneWidget);
    expect(
      find.descendant(
        of: find.byType(NavigationBar),
        matching: find.text('Settings'),
      ),
      findsOneWidget,
    );

    await tester.runAsync(() => app.session.session.close());
  });
}
