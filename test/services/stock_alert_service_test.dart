import 'package:flutter_test/flutter_test.dart';
import 'package:tindahantrack/core/database/app_database.dart';
import 'package:tindahantrack/core/database/daos/alert_state_dao.dart';
import 'package:tindahantrack/core/utils/result.dart';
import 'package:tindahantrack/models/app_notification.dart';
import 'package:tindahantrack/models/enums.dart';
import 'package:tindahantrack/models/product.dart';
import 'package:tindahantrack/repositories/inventory_repository.dart';
import 'package:tindahantrack/repositories/product_repository.dart';
import 'package:tindahantrack/services/local_notification_service.dart';
import 'package:tindahantrack/services/stock_alert_service.dart';
import 'package:tindahantrack/session/owner_session.dart';

import '../helpers/db.dart';

class _BrokenNotifier extends SilentNotificationService {
  @override
  Future<void> show(AlertPopup popup) async =>
      throw StateError('notifications are broken on this phone');
}

void main() {
  late OwnerSession session;
  late SilentNotificationService notifier;
  var clock = DateTime.utc(2026, 11, 26, 1);

  Future<void> open(SilentNotificationService n) async {
    notifier = n;
    session = await openTestSession(now: () => clock, notifier: n);
    await session.settings.createStore('Tindahan ni Mila');
  }

  setUp(() async {
    clock = DateTime.utc(2026, 11, 26, 1);
    await open(SilentNotificationService());
  });
  tearDown(() => session.close());

  /// Lets the background check that follows each change finish.
  Future<void> settle() async {
    await Future<void>.delayed(Duration.zero);
    await session.alerts.evaluate();
  }

  Future<List<AppNotification>> alerts() => session.notifications.list();

  Future<Product> product({
    String name = 'Coke Mismo 290ml',
    int stock = 10000,
    int min = 5000,
  }) async {
    final p = (await session.products.create(ProductDraft(
      name: name,
      unit: ProductUnit.bottle,
      sellingPriceCentavos: 2000,
      purchasePriceCentavos: 1500,
      openingStockMilli: stock,
      minStockMilli: min,
    )) as Ok<Product>)
        .value;
    await settle();
    return p;
  }

  Future<void> reduce(Product p, int units,
      {ReduceReason reason = ReduceReason.damagedOrExpired}) async {
    final r = await session.inventory.reduceStock(p.id, units * 1000, reason);
    expect(r.isOk, isTrue, reason: '$r');
    await settle();
  }

  Future<void> add(Product p, int units) async {
    expect((await session.inventory.addStock(p.id, units * 1000)).isOk, isTrue);
    await settle();
  }

  group('transition table', () {
    test('alertFor covers every row of section 6.2', () {
      const a = StockState.available, l = StockState.low, o = StockState.out;
      expect(StockAlertService.alertFor(a, l), NotificationType.lowStock);
      expect(StockAlertService.alertFor(a, o), NotificationType.outOfStock);
      expect(StockAlertService.alertFor(l, o), NotificationType.outOfStock);
      expect(StockAlertService.alertFor(l, l), isNull);
      expect(StockAlertService.alertFor(o, o), isNull);
      expect(StockAlertService.alertFor(o, l), isNull);
      expect(StockAlertService.alertFor(l, a), isNull);
      expect(StockAlertService.alertFor(o, a), isNull);
      expect(StockAlertService.alertFor(null, l), isNull);
      expect(StockAlertService.alertFor(null, o), isNull);
    });

    test('a new product only saves its state, even when already low', () async {
      final p = await product(stock: 3000, min: 5000);
      expect(await alerts(), isEmpty);
      expect(notifier.shown, isEmpty);
      expect(await const AlertStateDao().get(session.database.db, p.id),
          StockState.low);
    });

    test('AVAILABLE -> LOW alerts once; LOW -> LOW does not', () async {
      final p = await product();
      await reduce(p, 5, reason: ReduceReason.soldToCustomer);

      final list = await alerts();
      expect(list, hasLength(1));
      expect(list.single.type, NotificationType.lowStock);
      expect(list.single.message, startsWith('Coke Mismo 290ml is low: 5'));
      expect(list.single.message, endsWith('left'));
      expect(list.single.stockQtyMilli, 5000);
      expect(list.single.isRead, isFalse);
      expect(list.single.sync.status, SyncStatus.pending);

      expect(notifier.shown.single.title, 'Low stock');
      expect(notifier.shown.single.body, list.single.message);
      expect(notifier.shown.single.notificationId, list.single.id);

      await reduce(p, 1);
      await reduce(p, 1, reason: ReduceReason.soldToCustomer);
      expect(await alerts(), hasLength(1));
      expect(notifier.shown, hasLength(1));
    });

    test('LOW -> OUT alerts out of stock', () async {
      final p = await product();
      await reduce(p, 6);
      await reduce(p, 4);
      // One line per product: its latest alert (out replaces low).
      final list = await alerts();
      expect(list.map((n) => n.type), [NotificationType.outOfStock]);
      expect(list.first.message, 'Coke Mismo 290ml is out of stock');
      expect(notifier.shown.last.title, 'Out of stock');
    });

    test('AVAILABLE -> OUT alerts out of stock (min stock 0)', () async {
      final p = await product(stock: 3000, min: 0);
      await reduce(p, 3);
      expect((await alerts()).single.type, NotificationType.outOfStock);
    });

    test('OUT -> LOW (partial restock) does not alert', () async {
      final p = await product();
      await reduce(p, 10);
      expect(await alerts(), hasLength(1));
      await add(p, 3);
      expect(await alerts(), hasLength(1));
      expect(await const AlertStateDao().get(session.database.db, p.id),
          StockState.low);
    });

    test('back to AVAILABLE resets, so the next drop alerts again', () async {
      final p = await product();
      await reduce(p, 5);
      expect(await alerts(), hasLength(1));
      expect(await session.notifications.unreadCount(), 1);
      // Stock added: the alert is done, it leaves the list and the badge.
      await add(p, 20);
      expect(await alerts(), isEmpty);
      expect(await session.notifications.unreadCount(), 0);
      // Low again: a new alert.
      await reduce(p, 20);
      final list = await alerts();
      expect(list.single.type, NotificationType.lowStock);
      expect(list.single.isRead, isFalse);
    });

    test('raising the minimum stock level alerts', () async {
      final p = await product(stock: 10000, min: 2000);
      final r = await session.products.update(
        p.id,
        ProductDraft(
          name: p.name,
          unit: p.unit,
          sellingPriceCentavos: p.sellingPriceCentavos,
          purchasePriceCentavos: p.purchasePriceCentavos,
          minStockMilli: 12000,
        ),
      );
      expect(r.isOk, isTrue);
      await settle();
      expect((await alerts()).single.type, NotificationType.lowStock);
    });

    test('archived products never alert', () async {
      final p = await product(stock: 10000, min: 2000);
      await session.products.archive(p.id);
      await session.products.update(
        p.id,
        ProductDraft(
          name: p.name,
          unit: p.unit,
          sellingPriceCentavos: p.sellingPriceCentavos,
          minStockMilli: 12000,
        ),
      );
      await settle();
      expect(await alerts(), isEmpty);
    });

    test('quick changes in a row never double-alert', () async {
      final p = await product();
      await session.inventory.reduceStock(
          p.id, 5000, ReduceReason.damagedOrExpired);
      await Future.wait([
        session.alerts.evaluate(),
        session.alerts.evaluate(),
        session.alerts.evaluate(),
      ]);
      await settle();
      expect(await alerts(), hasLength(1));
    });
  });

  group('phone pop-ups', () {
    test('preferences turn off pop-ups but alerts are still saved', () async {
      await session.settings.setAlertPreferences(notifyLowStock: false);
      final p = await product();
      await reduce(p, 5);
      expect(await alerts(), hasLength(1));
      expect(notifier.shown, isEmpty);

      await reduce(p, 5); // out of stock pop-ups are still on
      expect(notifier.shown.single.title, 'Out of stock');
    });

    test('a broken notifier never blocks the alert history', () async {
      await session.close();
      await open(_BrokenNotifier());
      final p = await product();
      await reduce(p, 5);
      expect(await alerts(), hasLength(1));
    });

    test('pop-up id is stable per product and fits Android', () {
      const id = '7f1c2a9e-0d4b-4c51-9b8e-3a6f5d2c1e07';
      final a = LocalNotificationService.popupIdFor(id);
      expect(a, LocalNotificationService.popupIdFor(id));
      expect(a, isNot(LocalNotificationService.popupIdFor('$id-x')));
      expect(a, inInclusiveRange(0, 0x7FFFFFFF));
    });

    test('an alert emits a notifications change', () async {
      final p = await product();
      final seen = <Set<AppTable>>[];
      final sub = session.changes.changes.listen(seen.add);
      await reduce(p, 5);
      expect(seen.any((t) => t.contains(AppTable.notifications)), isTrue);
      await sub.cancel();
    });
  });

  group('notification history', () {
    test('unread count, mark read and mark all read', () async {
      final a = await product(name: 'Lucky Me Pancit Canton');
      final b = await product(name: 'Bear Brand 33g');
      await reduce(a, 5);
      await reduce(b, 10);
      expect(await session.notifications.unreadCount(), 2);

      final first = (await alerts()).last;
      clock = clock.add(const Duration(minutes: 5));
      final read = await session.notifications.markRead(first.id);
      final updated = (read as Ok<AppNotification?>).value!;
      expect(updated.isRead, isTrue);
      expect(updated.sync.version, first.sync.version + 1);
      expect(updated.sync.status, SyncStatus.pending);
      expect(updated.updatedAt, clock);
      expect(await session.notifications.unreadCount(), 1);

      // Reading twice changes nothing.
      final again = await session.notifications.markRead(first.id);
      expect((again as Ok<AppNotification?>).value!.sync.version,
          updated.sync.version);

      final all = await session.notifications.markAllRead();
      expect((all as Ok<int>).value, 1);
      expect(await session.notifications.unreadCount(), 0);
    });

    test('an unknown id (old pop-up) returns null', () async {
      final r = await session.notifications.markRead('missing');
      expect((r as Ok<AppNotification?>).value, isNull);
    });

    test('the permission step is remembered', () async {
      expect(await session.notifications.permissionPromptDone(), isFalse);
      await session.notifications.markPermissionPromptDone();
      expect(await session.notifications.permissionPromptDone(), isTrue);
    });
  });
}
