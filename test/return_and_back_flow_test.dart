import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tindahantrack/app.dart';
import 'package:tindahantrack/core/utils/result.dart';
import 'package:tindahantrack/features/sales/screens/sale_detail_screen.dart';
import 'package:tindahantrack/features/shell/app_shell.dart';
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
  testWidgets('tab back arrow, then return some items of a sale',
      (tester) async {
    tester.view.physicalSize = const Size(1080, 2340);
    tester.view.devicePixelRatio = 2.625;
    addTearDown(tester.view.reset);

    final app = TestApp.create();
    const owner =
        DeviceOwner(userId: 'user-1', email: 'mila.santos@example.com');
    late String cokeId;
    await tester.runAsync(() async {
      await app.services.ownerStore.save(owner);
      await app.services.pinService.markOfferDone();
      final s = await OwnerSession.open(owner,
          factory: testDbFactory(), path: app.dbPath);
      await s.settings.createStore('Tindahan ni Aling Nena');
      final coke = (await s.products.create(const ProductDraft(
        name: 'Coke Mismo 290ml',
        unit: ProductUnit.bottle,
        sellingPriceCentavos: 2000,
        openingStockMilli: 30000,
      )) as Ok<Product>)
          .value;
      cokeId = coke.id;
      await s.sales.createSale(SaleDraft(
        id: s.sales.newSaleId(),
        lines: [
          SaleLineDraft(
              productId: coke.id, quantityMilli: 3000, unitPriceCentavos: 2000),
        ],
      ));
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

    // Reports, then Sales; the back arrow walks back through them.
    await tester.tap(find.descendant(
        of: find.byType(NavigationBar), matching: find.text('Reports')));
    await tester.pumpAndSettle();
    await tester.tap(find.descendant(
        of: find.byType(NavigationBar), matching: find.text('Sales')));
    await settle(tester, () => find.text('1 sale').evaluate().isNotEmpty);
    await tester.pumpAndSettle();
    expect(find.byType(TabBackButton), findsWidgets);

    // Open the sale and return 1 of the 3 Cokes.
    await tester.tap(find.textContaining('-001').first);
    await settle(tester,
        () => find.text('Return some items').evaluate().isNotEmpty);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Return some items'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).first, '1');
    await tester.pump();
    expect(find.text('₱20.00'), findsWidgets); // give back
    await tester.tap(find.text('Save return'));
    await settle(tester,
        () => find.textContaining('Return saved').evaluate().isNotEmpty);
    await tester.pumpAndSettle();
    // Now showing the new receipt for the 2 kept.
    expect(find.byType(SaleDetailScreen), findsOneWidget);
    expect(find.text('₱40.00'), findsWidgets);
    await tester.runAsync(() async {
      final p = (await app.session.session.products.find(cokeId))!.product;
      expect(p.stockQtyMilli, 28000);
    });

    // Back to the Sales tab, then the tab arrow goes to Reports, then Home.
    await tester.tap(find.byType(BackButton).last);
    await tester.pumpAndSettle();
    await tester.tap(find.byType(TabBackButton).hitTestable().first);
    await tester.pumpAndSettle();
    expect(find.text('Sales revenue'), findsOneWidget); // Reports
    await tester.tap(find.byType(TabBackButton).hitTestable().first);
    await tester.pumpAndSettle();
    expect(find.text('Record sale'), findsWidgets); // Home

    await tester.runAsync(() => app.session.session.close());
  });
}
