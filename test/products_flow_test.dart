import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tindahantrack/app.dart';
import 'package:tindahantrack/core/utils/result.dart';
import 'package:tindahantrack/models/enums.dart';
import 'package:tindahantrack/models/product.dart';
import 'package:tindahantrack/repositories/product_repository.dart';
import 'package:tindahantrack/repositories/sales_repository.dart';
import 'package:tindahantrack/core/widgets/field_shell.dart';
import 'package:tindahantrack/features/notifications/screens/notification_list_screen.dart';
import 'package:tindahantrack/features/products/screens/product_detail_screen.dart';
import 'package:tindahantrack/repositories/inventory_repository.dart';
import 'package:tindahantrack/services/local_notification_service.dart';
import 'package:tindahantrack/services/device_owner_store.dart';
import 'package:tindahantrack/session/owner_session.dart';

import 'helpers/db.dart';
import 'helpers/fakes.dart';

/// Lets database work finish: alternate real I/O time and frame pumps
/// until [done] is true.
Future<void> settle(WidgetTester tester, bool Function() done) async {
  for (var i = 0; i < 150 && !done(); i++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 10)),
    );
    await tester.pump(const Duration(milliseconds: 20));
  }
  expect(done(), isTrue);
}

/// Types into the field whose label is [label], scrolling to it first.
Future<void> fill(WidgetTester tester, String label, String text) async {
  // Required fields show "Label *".
  final labelFinder =
      find.textContaining(RegExp('^${RegExp.escape(label)}' r'( \*)?$'));
  for (var i = 0; i < 10 && labelFinder.evaluate().isEmpty; i++) {
    await tester.drag(find.byType(ListView).last, const Offset(0, -300));
    await tester.pump();
  }
  await tester.ensureVisible(labelFinder);
  await tester.pump();
  final field = find.descendant(
    of: find.ancestor(of: labelFinder, matching: find.byType(FieldShell)),
    matching: find.byType(TextField),
  );
  await tester.enterText(field, text);
  await tester.pump();
}

void main() {
  testWidgets('add a product from the Products tab and see it everywhere',
      (tester) async {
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
      await s.close();
    });

    await tester.pumpWidget(TindahanTrackApp(
      services: app.services,
      auth: app.auth,
      lock: app.lock,
      session: app.session,
    ));
    await tester.runAsync(app.init);
    await settle(tester,
        () => find.text('Add product').evaluate().isNotEmpty);

    // Empty catalog on Home offers Add product.
    expect(find.text('Add your first product to start tracking stock.'),
        findsOneWidget);

    // Products tab -> Add product.
    await tester.tap(find.descendant(
        of: find.byType(NavigationBar), matching: find.text('Products')));
    await settle(tester, () => find.text('No products yet').evaluate().isNotEmpty);
    await tester.tap(find.byType(FloatingActionButton));
    await settle(tester,
        () => find.text('Save product').evaluate().isNotEmpty);
    await tester.pumpAndSettle(); // let the screen finish sliding in

    // Saving empty shows errors and saves nothing.
    await tester.tap(find.text('Save product'));
    await tester.pumpAndSettle();
    expect(find.text('Enter the product name.'), findsOneWidget);

    await fill(tester, 'Product name', 'Coke Mismo 290ml');
    await tester.tap(find.text('bottles'));
    await tester.pump();
    await fill(tester, 'Selling price', '20');
    await fill(tester, 'Purchase cost', '15.50');
    await fill(tester, 'Starting stock', '24');
    await fill(tester, 'Alert me at', '6');
    await tester.tap(find.text('Save product'));
    await settle(tester,
        () => find.byType(ProductDetailScreen).evaluate().isNotEmpty);
    await settle(tester, () => find.text('24 bottles').evaluate().isNotEmpty);

    expect(find.text('Coke Mismo 290ml'), findsWidgets);
    expect(find.text('Alert when 6 bottles or less'), findsOneWidget);
    expect(find.text('Opening stock'), findsNothing); // reason is in detail line
    expect(find.textContaining('Opening stock'), findsOneWidget);
    expect(find.text('+24 bottles'), findsOneWidget);
    expect(find.textContaining('₱4.50'), findsOneWidget); // profit per unit

    // Back to the list: the product is there.
    // Let the page and snackbar animations finish first.
    await tester.pumpAndSettle();
    await tester.tap(find.byType(BackButton).last);
    await settle(tester,
        () => find.text('Coke Mismo 290ml').evaluate().isNotEmpty);

    await tester.pumpAndSettle();
    expect(find.byType(ProductDetailScreen), findsNothing);

    // Home updated through the change bus.
    await tester.tap(find.descendant(
        of: find.byType(NavigationBar), matching: find.text('Home')));
    await settle(tester,
        () => find.text('1 active product').evaluate().isNotEmpty);

    await tester.runAsync(() => app.session.session.close());
  });

  testWidgets('add stock, then sell through Reduce stock, from product detail',
      (tester) async {
    tester.view.physicalSize = const Size(1080, 2340);
    tester.view.devicePixelRatio = 2.625;
    addTearDown(tester.view.reset);

    final app = TestApp.create();
    const owner =
        DeviceOwner(userId: 'user-1', email: 'mila.santos@example.com');
    late String productId;
    await tester.runAsync(() async {
      await app.services.ownerStore.save(owner);
      await app.services.pinService.markOfferDone();
      final s = await OwnerSession.open(owner,
          factory: testDbFactory(), path: app.dbPath);
      await s.settings.createStore('Tindahan ni Aling Nena');
      final created = await s.products.create(const ProductDraft(
        name: 'Coke Mismo 290ml',
        unit: ProductUnit.bottle,
        sellingPriceCentavos: 2000,
        purchasePriceCentavos: 1500,
        openingStockMilli: 6000,
        minStockMilli: 6000,
      ));
      productId = (created as Ok<Product>).value.id;
      await s.close();
    });

    await tester.pumpWidget(TindahanTrackApp(
      services: app.services,
      auth: app.auth,
      lock: app.lock,
      session: app.session,
    ));
    await tester.runAsync(app.init);
    await settle(tester, () => find.text('Low stock').evaluate().isNotEmpty);

    // Open the product from the Low stock tile on Home.
    await tester.tap(find.text('Low stock').first);
    await settle(tester,
        () => find.text('Coke Mismo 290ml').evaluate().isNotEmpty);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Coke Mismo 290ml'));
    await settle(tester,
        () => find.byType(ProductDetailScreen).evaluate().isNotEmpty);
    await settle(tester, () => find.text('6 bottles').evaluate().isNotEmpty);
    await tester.pumpAndSettle();

    // Add 24.
    await tester.tap(find.widgetWithText(FilledButton, 'Add stock'));
    await tester.pumpAndSettle();
    await fill(tester, 'Quantity to add', '24');
    expect(find.text('New stock will be 30 bottles.'), findsOneWidget);
    await tester.tap(find.widgetWithText(FilledButton, 'Add stock').last);
    await tester.pumpAndSettle();
    expect(
      find.text('Add 24 bottles to Coke Mismo 290ml? '
          'Stock goes from 6 to 30.'),
      findsOneWidget,
    );
    await tester.tap(find.widgetWithText(FilledButton, 'Add stock').last);
    await settle(tester,
        () => find.text('Stock updated: 30 bottles').evaluate().isNotEmpty);
    await settle(tester, () => find.text('30 bottles').evaluate().isNotEmpty);
    await tester.pumpAndSettle();

    // Sell 3 through Reduce stock.
    await tester.tap(find.widgetWithText(OutlinedButton, 'Reduce stock'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Sold to customer'));
    await tester.pump();
    await fill(tester, 'Quantity to remove', '3');
    expect(find.text('Stock will be 27 bottles.'), findsOneWidget);
    expect(find.text('Total: ₱60.00'), findsOneWidget);

    // Asking for more than is in stock is blocked in the sheet.
    await fill(tester, 'Quantity to remove', '31');
    expect(find.text('Only 30 bottles in stock.'), findsOneWidget);
    await fill(tester, 'Quantity to remove', '3');

    await tester.tap(find.widgetWithText(FilledButton, 'Record sale').last);
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Record sale').last);
    await settle(tester, () => find.textContaining('recorded: ₱60.00')
        .evaluate().isNotEmpty);
    await settle(tester, () => find.text('27 bottles').evaluate().isNotEmpty);
    expect(find.text('-3 bottles'), findsOneWidget);
    expect(find.text('+24 bottles'), findsOneWidget);

    // The database agrees.
    await tester.runAsync(() async {
      final item = await app.session.session.products.find(productId);
      expect(item!.product.stockQtyMilli, 27000);
      final today = await app.session.session.dashboard.load();
      expect(today.todaySalesCentavos, 6000);
    });

    await tester.pumpAndSettle();
    await tester.runAsync(() => app.session.session.close());
  });

  testWidgets('selling down to low stock shows an alert under the bell',
      (tester) async {
    tester.view.physicalSize = const Size(1080, 2340);
    tester.view.devicePixelRatio = 2.625;
    addTearDown(tester.view.reset);

    final app = TestApp.create();
    final popups = app.services.notifications as SilentNotificationService;
    const owner =
        DeviceOwner(userId: 'user-1', email: 'mila.santos@example.com');
    late String productId;
    await tester.runAsync(() async {
      await app.services.ownerStore.save(owner);
      await app.services.pinService.markOfferDone();
      final s = await OwnerSession.open(owner,
          factory: testDbFactory(), path: app.dbPath);
      await s.settings.createStore('Tindahan ni Aling Nena');
      await s.notifications.markPermissionPromptDone();
      final created = await s.products.create(const ProductDraft(
        name: 'Coke Mismo 290ml',
        unit: ProductUnit.bottle,
        sellingPriceCentavos: 2000,
        openingStockMilli: 10000,
        minStockMilli: 5000,
      ));
      productId = (created as Ok<Product>).value.id;
      await s.close(); // the open-time check saved AVAILABLE, no alert
    });

    await tester.pumpWidget(TindahanTrackApp(
      services: app.services,
      auth: app.auth,
      lock: app.lock,
      session: app.session,
    ));
    await tester.runAsync(app.init);
    await settle(tester, () => find.byTooltip('Stock alerts').evaluate().isNotEmpty);

    // Sell 5 (stock 10 -> 5, at the alert level).
    await tester.runAsync(() async {
      final r = await app.session.session.inventory.reduceStock(
          productId, 5000, ReduceReason.soldToCustomer);
      expect(r.isOk, isTrue);
    });
    // The alert check runs in the background; frames let it finish.
    await settle(tester,
        () => find.byTooltip('1 unread stock alert').evaluate().isNotEmpty);
    expect(popups.shown.single.body, 'Coke Mismo 290ml is low: 5 bottles left');

    await tester.tap(find.byTooltip('1 unread stock alert'));
    await settle(tester, () => find
        .text('Coke Mismo 290ml is low: 5 bottles left')
        .evaluate()
        .isNotEmpty);
    expect(find.byType(NotificationListScreen), findsOneWidget);
    expect(find.byKey(const ValueKey('unread-dot')), findsOneWidget);
    expect(find.byTooltip('Mark all as read'), findsOneWidget);

    // Tapping the alert marks it read and opens the product.
    await tester.pumpAndSettle(); // let the screen finish sliding in
    await tester.tap(find.text('Coke Mismo 290ml is low: 5 bottles left'));
    await settle(tester,
        () => find.byType(ProductDetailScreen).evaluate().isNotEmpty);
    await tester.runAsync(() async {
      expect(await app.session.session.notifications.unreadCount(), 0);
    });

    await tester.pumpAndSettle();
    await tester.runAsync(() => app.session.session.close());
  });

  testWidgets('record a two-product sale with change, then reverse it',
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
      cokeId = ((await s.products.create(const ProductDraft(
        name: 'Coke Mismo 290ml',
        unit: ProductUnit.bottle,
        sellingPriceCentavos: 2000,
        purchasePriceCentavos: 1500,
        openingStockMilli: 30000,
      ))) as Ok<Product>).value.id;
      await s.products.create(const ProductDraft(
        name: 'Lucky Me Pancit Canton',
        unit: ProductUnit.pack,
        sellingPriceCentavos: 1500,
        openingStockMilli: 10000,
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
    await settle(tester, () => find.text('Record sale').evaluate().isNotEmpty);

    await tester.tap(find.text('Record sale').first);
    await tester.pumpAndSettle();
    expect(find.text('Add the products the customer bought.'), findsOneWidget);

    // Saving with no products is refused.
    await tester.tap(find.widgetWithText(FilledButton, 'Record sale'));
    await tester.pumpAndSettle();
    expect(find.text('Add at least one product.'), findsOneWidget);

    Future<void> pick(String name) async {
      // Below the customer box and any products already added.
      await tester.scrollUntilVisible(find.text('Add product'), 200,
          scrollable: find.byType(Scrollable).first);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Add product'));
      await settle(tester, () => find
          .descendant(of: find.byType(BottomSheet), matching: find.text(name))
          .evaluate()
          .isNotEmpty);
      await tester.pumpAndSettle(); // let the sheet finish sliding up
      await tester.tap(find.descendant(
          of: find.byType(BottomSheet), matching: find.text(name)));
      await tester.pumpAndSettle();
    }

    await pick('Coke Mismo 290ml');
    await pick('Lucky Me Pancit Canton');
    await pick('Coke Mismo 290ml'); // merges: Coke qty 2
    expect(find.text('Coke Mismo 290ml'), findsOneWidget);
    // Each line shows what the stock becomes after the sale.
    expect(find.text('In stock: 30 bottles → 28 bottles after this sale'),
        findsOneWidget);

    // 2 x 20 + 1 x 15 = 55.00; customer pays 100.
    expect(find.text('₱55.00'), findsWidgets);
    await fill(tester, 'Cash received', '50');
    expect(find.text('Cash received is less than the total.'), findsOneWidget);
    await fill(tester, 'Cash received', '100');
    expect(find.text('₱45.00'), findsOneWidget); // change

    await tester.tap(find.widgetWithText(FilledButton, 'Record sale'));
    await tester.pumpAndSettle();
    expect(find.text('Record this sale?'), findsOneWidget);
    await tester.tap(find.widgetWithText(FilledButton, 'Record sale').last);
    await settle(tester,
        () => find.textContaining('recorded').evaluate().isNotEmpty);
    expect(find.text('New sale'), findsOneWidget);
    // The success screen shows how much was taken off the shelf.
    expect(find.text('Stock left'), findsOneWidget);
    expect(find.text('30 bottles → 28 bottles'), findsOneWidget);
    expect(find.text('10 packs → 9 packs'), findsOneWidget);
    await tester.runAsync(() async {
      expect((await app.session.session.products.find(cokeId))!
          .product.stockQtyMilli, 28000);
    });

    await tester.tap(find.text('Done'));
    await tester.pumpAndSettle();

    // Sales tab shows it; open and reverse.
    await tester.tap(find.descendant(
        of: find.byType(NavigationBar), matching: find.text('Sales')));
    await settle(tester, () => find.text('1 sale').evaluate().isNotEmpty);
    await tester.pumpAndSettle();
    await tester.tap(find.textContaining('-001').first);
    await settle(tester,
        () => find.text('Reverse sale').evaluate().isNotEmpty);
    await tester.pumpAndSettle();
    expect(find.text('Completed'), findsOneWidget);
    expect(find.text('Estimated gross profit ₱25.00'), findsOneWidget);

    await tester.tap(find.text('Reverse sale'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Reverse sale'));
    await tester.pumpAndSettle();
    expect(find.text('Choose a reason.'), findsOneWidget);
    await tester.tap(find.text('Wrong entry'));
    await tester.pump();
    await tester.tap(find.widgetWithText(FilledButton, 'Reverse sale'));
    await settle(tester, () => find
        .text('Sale reversed. Stock returned.')
        .evaluate()
        .isNotEmpty);
    await settle(tester, () => find.text('Reversed').evaluate().isNotEmpty);
    expect(find.textContaining('Reason: Wrong entry'), findsOneWidget);
    await tester.runAsync(() async {
      expect((await app.session.session.products.find(cokeId))!
          .product.stockQtyMilli, 30000);
    });

    await tester.pumpAndSettle();
    await tester.runAsync(() => app.session.session.close());
  });

  testWidgets('Reports tab shows sales, switches periods, lists sellers',
      (tester) async {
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
      final coke = ((await s.products.create(const ProductDraft(
        name: 'Coke Mismo 290ml',
        unit: ProductUnit.bottle,
        sellingPriceCentavos: 2000,
        purchasePriceCentavos: 1500,
        openingStockMilli: 30000,
      ))) as Ok<Product>).value;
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

    await tester.tap(find.descendant(
        of: find.byType(NavigationBar), matching: find.text('Reports')));
    await settle(tester, () => find.text('Sales revenue').evaluate().isNotEmpty);
    await tester.pumpAndSettle();
    expect(find.text('₱60.00'), findsWidgets);
    expect(find.text('₱15.00'), findsWidgets); // profit
    expect(find.text('From 1 sale'), findsOneWidget);
    await tester.scrollUntilVisible(find.text('Best sellers'), 200,
        scrollable: find.byType(Scrollable).last);
    expect(find.text('Coke Mismo 290ml'), findsOneWidget);

    await tester.tap(find.text('By quantity'));
    await tester.pumpAndSettle();
    expect(find.text('Sold in bottles'), findsOneWidget);
    await tester.drag(find.byType(Scrollable).last, const Offset(0, 2000));
    await tester.pumpAndSettle();

    for (final period in ['Weekly', 'Monthly', 'Daily']) {
      await tester.tap(find.text(period));
      await settle(tester,
          () => find.text('Sales revenue').evaluate().isNotEmpty);
      await tester.pumpAndSettle();
    }
    await tester.tap(find.byTooltip('Previous period'));
    await settle(tester, () => find.text('Yesterday').evaluate().isNotEmpty);
    await tester.pumpAndSettle();
    expect(find.text('No sales in this period.'), findsWidgets);

    await tester.runAsync(() => app.session.session.close());
  });
}
