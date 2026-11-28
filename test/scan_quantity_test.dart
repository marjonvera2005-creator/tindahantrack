import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tindahantrack/app.dart';
import 'package:tindahantrack/core/utils/result.dart';
import 'package:tindahantrack/features/scanner/barcode_scanner_screen.dart';
import 'package:tindahantrack/features/shell/app_shell.dart';
import 'package:tindahantrack/models/enums.dart';
import 'package:tindahantrack/models/product.dart';
import 'package:tindahantrack/repositories/product_repository.dart';
import 'package:tindahantrack/services/device_owner_store.dart';
import 'package:tindahantrack/session/owner_session.dart';

import 'helpers/db.dart';
import 'helpers/fakes.dart';
import 'products_flow_test.dart' show settle;

void main() {
  testWidgets('scan once, then set 6 on the scanner (no 6 scans)',
      (tester) async {
    BarcodeScannerScreen.useCamera = false;
    addTearDown(() => BarcodeScannerScreen.useCamera = true);
    tester.view.physicalSize = const Size(1080, 2340);
    tester.view.devicePixelRatio = 2.625;
    addTearDown(tester.view.reset);

    final app = TestApp.create();
    const owner =
        DeviceOwner(userId: 'user-1', email: 'mila.santos@example.com');
    await tester.runAsync(() async {
      await app.services.ownerStore.save(owner);
      await app.services.pinService.markOfferDone();
      final s = await OwnerSession.open(owner,
          factory: testDbFactory(), path: app.dbPath);
      await s.settings.createStore('Tindahan ni Aling Nena');
      await s.products.create(const ProductDraft(
        name: 'Coke Mismo 290ml',
        unit: ProductUnit.bottle,
        sellingPriceCentavos: 2000,
        openingStockMilli: 8000,
        barcode: '4801981116072',
      )) as Ok<Product>;
      await s.close();
    });

    await tester.pumpWidget(TindahanTrackApp(
      services: app.services,
      auth: app.auth,
      lock: app.lock,
      session: app.session,
    ));
    await tester.runAsync(app.init);
    await settle(tester, () => find.byType(AppShell).evaluate().isNotEmpty);
    await tester.pumpAndSettle();

    await tester.tap(find.text('Record sale').first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Scan'));
    await tester.pumpAndSettle();
    expect(find.byType(BarcodeScannerScreen), findsOneWidget);

    Future<void> idle() async {
      for (var i = 0; i < 4; i++) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 20)),
        );
        await tester.pump(const Duration(milliseconds: 50));
      }
      await tester.pumpAndSettle();
    }

    // The camera doesn't run in tests: type the barcode instead.
    await tester.tap(find.text('Type the code'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).last, '4801981116072');
    await tester.tap(find.text('Use code'));
    await idle();
    expect(find.byIcon(Icons.add), findsOneWidget);

    // Tap the number and type 6.
    await tester.tap(find.byIcon(Icons.edit_outlined));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).last, '6');
    await tester.tap(find.text('OK'));
    await idle();
    expect(find.textContaining('(6 bottles)'), findsOneWidget);

    // More than in stock (8) is refused.
    await tester.tap(find.byIcon(Icons.edit_outlined));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).last, '9');
    await tester.tap(find.text('OK'));
    await idle();
    expect(find.textContaining('Only 8 bottles of Coke'), findsOneWidget);

    // + once: 7.
    await tester.tap(find.byIcon(Icons.add));
    await idle();
    expect(find.textContaining('(7 bottles)'), findsOneWidget);

    await tester.tap(find.text('Done'));
    await tester.pumpAndSettle();
    expect(find.text('₱140.00'), findsWidgets);

    await tester.runAsync(() => app.session.session.close());
  });
}
