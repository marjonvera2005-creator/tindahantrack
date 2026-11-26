import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tindahantrack/app.dart';
import 'package:tindahantrack/core/constants/app_strings.dart';
import 'package:tindahantrack/core/utils/result.dart';
import 'package:tindahantrack/features/dashboard/widgets/owner_avatar.dart';
import 'package:tindahantrack/features/customers/screens/customers_screen.dart';
import 'package:tindahantrack/features/inventory/screens/count_stock_screen.dart';
import 'package:tindahantrack/models/customer.dart';
import 'package:tindahantrack/features/inventory/screens/restock_screen.dart';
import 'package:tindahantrack/features/products/screens/edit_prices_screen.dart';
import 'package:tindahantrack/features/notifications/screens/notification_list_screen.dart';
import 'package:tindahantrack/features/products/screens/product_detail_screen.dart';
import 'package:tindahantrack/features/products/screens/product_form_screen.dart';
import 'package:tindahantrack/features/products/screens/product_list_screen.dart';
import 'package:tindahantrack/features/reports/screens/no_cost_products_screen.dart';
import 'package:tindahantrack/features/sales/screens/record_sale_screen.dart';
import 'package:tindahantrack/features/sales/screens/sale_detail_screen.dart';
import 'package:tindahantrack/features/products/screens/categories_screen.dart';
import 'package:tindahantrack/features/sync/screens/sync_backup_screen.dart';
import 'package:tindahantrack/models/enums.dart';
import 'package:tindahantrack/models/product.dart';
import 'package:tindahantrack/models/sale.dart';
import 'package:tindahantrack/repositories/product_repository.dart';
import 'package:tindahantrack/repositories/sales_repository.dart';
import 'package:tindahantrack/services/device_owner_store.dart';
import 'package:tindahantrack/session/owner_session.dart';

import 'helpers/db.dart';
import 'helpers/fakes.dart';
import 'products_flow_test.dart' show settle;

/// Phase 11: a small phone (360 dp wide) with Android font size at 130%.
/// Any layout overflow fails the test.
void main() {
  for (final (width, scale, language) in [
    (360.0, 1.3, AppLanguage.english),
    (320.0, 1.0, AppLanguage.english),
    (360.0, 1.3, AppLanguage.taglish),
  ]) {
    testWidgets(
        'every screen fits at ${width.toInt()} dp, text x$scale, '
        '${language.name}', (tester) async {
      AppStrings.language.value = language;
      addTearDown(() => AppStrings.language.value = AppLanguage.english);
      tester.view.devicePixelRatio = 2.0;
      tester.view.physicalSize = Size(width * 2, 640 * 2);
      tester.platformDispatcher.textScaleFactorTestValue = scale;
      addTearDown(tester.view.reset);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);

      final app = TestApp.create();
      const owner =
          DeviceOwner(userId: 'user-1', email: 'mila.santos@example.com');
      late String productId, saleId, archivedId, goneId, customerId;
      await tester.runAsync(() async {
        await app.services.ownerStore.save(owner);
        await app.services.pinService.markOfferDone();
        final s = await OwnerSession.open(owner,
            factory: testDbFactory(), path: app.dbPath);
        await s.settings.createStore('Sari-Sari Store ni Aling Nena sa Kanto');
        await s.categories.create('Inumin at mga pampalamig');
        // Long names and big numbers are the usual trouble makers.
        final rice = ((await s.products.create(const ProductDraft(
          name: 'Dinorado Premium Well-Milled Rice (Sack, Local Harvest)',
          unit: ProductUnit.kilogram,
          sellingPriceCentavos: 9999900,
          purchasePriceCentavos: 8888800,
          openingStockMilli: 99999000,
          minStockMilli: 5000,
          barcode: '4801981118502',
          packName: 'sack',
          packSizeMilli: 25000,
        ))) as Ok<Product>).value;
        productId = rice.id;
        final coke = ((await s.products.create(const ProductDraft(
          name: 'Coca-Cola Mismo 290ml Returnable Glass Bottle',
          unit: ProductUnit.bottle,
          sellingPriceCentavos: 2000,
          openingStockMilli: 8000,
          minStockMilli: 6000,
        ))) as Ok<Product>).value;
        final candy = ((await s.products.create(const ProductDraft(
          name: 'Old stock candy',
          unit: ProductUnit.piece,
          sellingPriceCentavos: 100,
        ))) as Ok<Product>).value;
        await s.products.archive(candy.id);
        archivedId = candy.id;
        final gone = ((await s.products.create(const ProductDraft(
          name: 'Deleted forever product',
          unit: ProductUnit.piece,
          sellingPriceCentavos: 100,
        ))) as Ok<Product>).value;
        await s.products.archive(gone.id);
        await s.products.deleteForever(gone.id);
        goneId = gone.id;
        await s.inventory.addStock(coke.id, 24000,
            unitCostCentavos: 1500, note: 'Delivery from supplier');
        final sale = ((await s.sales.createSale(SaleDraft(
          id: s.sales.newSaleId(),
          amountReceivedCentavos: 99999900,
          lines: [
            SaleLineDraft(
                productId: rice.id,
                quantityMilli: 9250,
                unitPriceCentavos: 9999900),
            SaleLineDraft(
                productId: coke.id,
                quantityMilli: 27000,
                unitPriceCentavos: 2000),
          ],
        ))) as Ok<Sale>).value;
        saleId = sale.id;
        await s.sales.reverseSale(saleId, ReverseReason.customerReturned,
            note: 'Customer brought back the whole order the next morning');
        await s.sales.createSale(SaleDraft(
          id: s.sales.newSaleId(),
          lines: [
            SaleLineDraft(
                productId: coke.id,
                quantityMilli: 30000,
                unitPriceCentavos: 2000),
          ],
        ));
        final rosa = ((await s.customers.create(
          name: 'Aling Rosario dela Cruz-Santiago ng Purok Tres',
          phone: '0917 123 4567',
          note: 'Pays every Friday after payday',
          creditLimitCentavos: 50000,
        )) as Ok<Customer>).value;
        customerId = rosa.id;
        await s.sales.createSale(SaleDraft(
          id: s.sales.newSaleId(),
          paymentMethod: PaymentMethod.utang,
          customerId: rosa.id,
          lines: [
            SaleLineDraft(
                productId: rice.id,
                quantityMilli: 1000,
                unitPriceCentavos: 9999900),
          ],
        ));
        await s.customers.recordPayment(rosa.id, 1250050, note: 'Partial');
        await s.close();
      });

      await tester.pumpWidget(TindahanTrackApp(
        services: app.services,
        auth: app.auth,
        lock: app.lock,
        session: app.session,
      ));
      await tester.runAsync(app.init);
      await settle(
          tester, () => find.byType(NavigationBar).evaluate().isNotEmpty);
      await settleData(tester);

      // Tabs (they stay built in an IndexedStack, but visit each anyway).
      for (final tab in [
        AppStrings.navProducts,
        AppStrings.navSales,
        AppStrings.navReports,
        AppStrings.navSettings,
        AppStrings.navHome,
      ]) {
        await tester.tap(find.descendant(
            of: find.byType(NavigationBar), matching: find.text(tab)));
        await settleData(tester);
        await scrollToEnd(tester);
      }

      // Profile sheet with the streak (from the photo on Home).
      await tester.tap(find.byType(OwnerAvatar));
      await settleData(tester);
      expect(find.text(AppStrings.takePhoto), findsOneWidget);
      await scrollToEnd(tester);
      expect(tester.takeException(), isNull, reason: 'profile sheet');
      await tester.tapAt(const Offset(10, 10));
      await tester.pumpAndSettle();

      final navigator = tester.state<NavigatorState>(find.byType(Navigator).first);
      final screens = <String, Widget>{
        'product detail': ProductDetailScreen(productId: productId),
        'archived product': ProductDetailScreen(productId: archivedId),
        'deleted product': ProductDetailScreen(productId: goneId),
        'edit product': ProductFormScreen(productId: productId),
        'new product': const ProductFormScreen(),
        'trash': const ProductListScreen(archived: true),
        'record sale': const RecordSaleScreen(),
        'sale detail': SaleDetailScreen(saleId: saleId),
        'notifications': const NotificationListScreen(),
        'sync and backup': const SyncBackupScreen(),
        'categories': const CategoriesScreen(),
        'no cost products': const NoCostProductsScreen(),
        'count stock': const CountStockScreen(),
        'utang list': const CustomersScreen(),
        'utang customer': CustomerDetailScreen(customerId: customerId),
        'restock list': const RestockScreen(),
        'edit prices': const EditPricesScreen(),
      };
      for (final MapEntry(key: name, value: screen) in screens.entries) {
        navigator.push(MaterialPageRoute<void>(builder: (_) => screen));
        await settleData(tester);
        if (screen is RecordSaleScreen) {
          // Lines, the product picker and the cash box need room too.
          for (final name in [
            'Dinorado Premium Well-Milled Rice (Sack, Local Harvest)',
            'Coca-Cola Mismo 290ml Returnable Glass Bottle',
          ]) {
            final add = find.text(AppStrings.addProductToSale);
            for (var i = 0; i < 10 && add.hitTestable().evaluate().isEmpty; i++) {
              await tester.drag(find.byType(Scrollable).hitTestable().first,
                  const Offset(0, -200),
                  warnIfMissed: false);
              await tester.pumpAndSettle();
            }
            await tester.tap(add);
            await settleData(tester);
            final inSheet = find.descendant(
                of: find.byType(BottomSheet), matching: find.text(name));
            await settle(tester, () => inSheet.evaluate().isNotEmpty);
            await tester.pumpAndSettle();
            await tester.ensureVisible(inSheet);
            await tester.pumpAndSettle();
            await tester.tap(inSheet);
            await tester.pumpAndSettle();
          }
        }
        if (name == 'deleted product') {
          expect(find.text(AppStrings.deleteForever), findsNothing);
          expect(find.text(AppStrings.restoreProduct), findsNothing);
          expect(find.byTooltip(AppStrings.editProduct), findsNothing);
          expect(find.text(AppStrings.deletedForeverBanner), findsOneWidget);
        }
        await scrollToEnd(tester);
        final problem = tester.takeException();
        expect(problem, isNull,
            reason: '$name: '
                '${problem is FlutterError ? problem.toStringDeep() : problem}');
        navigator.pop();
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull, reason: 'closing $name');
      }

      await tester.runAsync(() => app.session.session.close());
    });
  }
}

/// Lets database loads finish and animations end.
Future<void> settleData(WidgetTester tester) async {
  for (var i = 0; i < 8; i++) {
    await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 15)));
    await tester.pump(const Duration(milliseconds: 50));
  }
  await tester.pumpAndSettle();
}

/// Scrolls the front-most list to the bottom so every row is laid out.
Future<void> scrollToEnd(WidgetTester tester) async {
  final lists = find.byWidgetPredicate(
    (w) => w is Scrollable && w.axisDirection == AxisDirection.down,
  );
  final hits = lists.hitTestable();
  if (hits.evaluate().isEmpty) return;
  for (var i = 0; i < 6; i++) {
    await tester.drag(hits.first, const Offset(0, -600), warnIfMissed: false);
    await tester.pump(const Duration(milliseconds: 50));
  }
  await tester.pumpAndSettle();
}
