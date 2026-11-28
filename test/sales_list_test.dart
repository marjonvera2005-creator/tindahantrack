import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tindahantrack/app.dart';
import 'package:tindahantrack/core/utils/result.dart';
import 'package:tindahantrack/features/sales/screens/sales_history_screen.dart';
import 'package:tindahantrack/models/enums.dart';
import 'package:tindahantrack/models/product.dart';
import 'package:tindahantrack/repositories/product_repository.dart';
import 'package:tindahantrack/repositories/sales_repository.dart';
import 'package:tindahantrack/services/device_owner_store.dart';
import 'package:tindahantrack/session/owner_session.dart';

import 'helpers/db.dart';
import 'helpers/fakes.dart';
import 'products_flow_test.dart' show settle;

void main() {
  testWidgets('a busy day shows 10 sales, then "See all"', (tester) async {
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
      final coke = (await s.products.create(const ProductDraft(
        name: 'Coke',
        unit: ProductUnit.bottle,
        sellingPriceCentavos: 2000,
        openingStockMilli: 50000,
      )) as Ok<Product>)
          .value;
      String? firstId;
      for (var i = 0; i < 12; i++) {
        final id = s.sales.newSaleId();
        firstId ??= id;
        await s.sales.createSale(SaleDraft(
          id: id,
          lines: [
            SaleLineDraft(
              productId: coke.id,
              quantityMilli: 1000,
              unitPriceCentavos: 2000,
            ),
          ],
        ));
      }
      // The first sale (receipt 001) was a mistake.
      await s.sales.reverseSale(firstId!, ReverseReason.wrongEntry);
      await s.close();
    });

    await tester.pumpWidget(TindahanTrackApp(
      services: app.services,
      auth: app.auth,
      lock: app.lock,
      session: app.session,
    ));
    await tester.runAsync(app.init);
    await settle(tester, () => find.byType(NavigationBar).evaluate().isNotEmpty);
    await tester.tap(find.descendant(
        of: find.byType(NavigationBar), matching: find.text('Sales')));
    await settle(tester, () => find.text('11 sales').evaluate().isNotEmpty);
    await tester.pumpAndSettle();

    final list = find.descendant(
      of: find.byType(SalesHistoryScreen),
      matching: find.byType(ListView),
    );
    // Scrolls the Sales list down until [target] is on screen.
    Future<void> scrollTo(Finder target) async {
      for (var i = 0; i < 30 && target.hitTestable().evaluate().isEmpty; i++) {
        await tester.drag(list, const Offset(0, -250));
        await tester.pumpAndSettle();
      }
      expect(target.hitTestable(), findsOneWidget);
    }

    await scrollTo(find.text('See all 12 sales'));
    // Newest first: receipts 012 down to 003 are shown, 002 and 001 wait.
    expect(find.textContaining('-003'), findsOneWidget);
    expect(find.textContaining('-002', skipOffstage: false), findsNothing);
    expect(find.textContaining('-001', skipOffstage: false), findsNothing);

    await tester.tap(find.text('See all 12 sales'));
    await tester.pumpAndSettle();
    await scrollTo(find.text('Show fewer'));
    expect(find.textContaining('-002'), findsOneWidget);
    expect(find.textContaining('-001'), findsOneWidget);

    // "Hide reversed sales": the reversed 001 leaves the list.
    await tester.drag(list, const Offset(0, 3000));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Hide reversed sales'));
    await tester.pumpAndSettle();
    await scrollTo(find.textContaining('-002'));
    expect(find.textContaining('-001', skipOffstage: false), findsNothing);
    await tester.drag(list, const Offset(0, 3000));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Hide reversed sales'));
    await tester.pumpAndSettle();

    await tester.runAsync(() => app.session.session.close());
  });
}
