import 'dart:async';

import 'package:uuid/uuid.dart';

import '../core/constants/app_strings.dart';
import '../core/database/app_database.dart';
import '../core/database/daos/alert_state_dao.dart';
import '../core/database/daos/notification_dao.dart';
import '../core/database/daos/product_dao.dart';
import '../core/database/daos/settings_dao.dart';
import '../core/events/local_change_bus.dart';
import '../core/utils/quantity.dart';
import '../core/utils/stock_state.dart';
import '../models/app_notification.dart';
import '../models/enums.dart';
import '../models/product.dart';
import 'local_notification_service.dart';

/// Decides when to warn about low or out-of-stock products
/// (docs/PHASE-1-PLAN.md section 6.2). Runs fully on the phone.
///
/// After any product change (sale, stock change, min-stock edit, archive)
/// every active product's state is compared with the last saved state in
/// `product_alert_state`. Only a change for the worse creates an alert:
///
/// | From -> To        | Alert         |
/// |-------------------|---------------|
/// | AVAILABLE -> LOW  | low stock     |
/// | AVAILABLE -> OUT  | out of stock  |
/// | LOW -> OUT        | out of stock  |
/// | LOW -> LOW        | none          |
/// | OUT -> LOW        | none (better) |
/// | any -> AVAILABLE  | none, resets  |
///
/// A product seen for the first time (new product, or the first run after
/// installing this version) only has its state saved, with no alert.
///
/// Each alert is saved in `notifications` (the in-app history, always) and
/// shown as a phone pop-up when the owner's preference for that kind is on.
class StockAlertService {
  StockAlertService({
    required this.database,
    required this.ownerId,
    required this.changes,
    required this.notifier,
    DateTime Function()? now,
    String Function()? newId,
  })  : _now = now ?? DateTime.now,
        _newId = newId ?? const Uuid().v4;

  final AppDatabase database;
  final String ownerId;
  final LocalChangeBus changes;
  final LocalNotificationService notifier;
  final DateTime Function() _now;
  final String Function() _newId;

  static const _products = ProductDao();
  static const _states = AlertStateDao();
  static const _notifications = NotificationDao();
  static const _settings = SettingsDao();

  StreamSubscription<Set<AppTable>>? _sub;
  Future<void> _queue = Future.value();
  bool _stopped = false;

  /// Which alert a state change deserves, or null for none.
  static NotificationType? alertFor(StockState? from, StockState to) {
    if (from == null || from == to) return null;
    if (to == StockState.out) return NotificationType.outOfStock;
    if (to == StockState.low && from == StockState.available) {
      return NotificationType.lowStock;
    }
    return null;
  }

  /// Worse to better: out, low, available.
  static int _rank(StockState s) => switch (s) {
        StockState.out => 0,
        StockState.low => 1,
        StockState.available => 2,
      };

  static String messageFor(Product p, NotificationType type) => switch (type) {
        NotificationType.lowStock => AppStrings.alertLowMessage(
            p.name,
            Quantity.format(p.stockQtyMilli, p.unit),
          ),
        NotificationType.outOfStock => AppStrings.alertOutMessage(p.name),
      };

  /// Checks every product now (app open), then after each product change.
  Future<void> start() async {
    _sub ??= changes
        .watch({AppTable.products})
        .listen((_) => _evaluateLogged());
    await _evaluateLogged();
  }

  /// Stops listening and waits (briefly) for a running check to finish, so
  /// the database can close safely.
  Future<void> stop() async {
    _stopped = true;
    await _sub?.cancel();
    _sub = null;
    await _queue.timeout(const Duration(seconds: 2), onTimeout: () {});
  }

  Future<List<AppNotification>> _evaluateLogged() =>
      evaluate().catchError((Object e, StackTrace s) {
        logNotificationError(e, s);
        return const <AppNotification>[];
      });

  /// Compares every active product with its last state and records alerts.
  /// With [notify] false (after a cloud restore) states are only saved.
  ///
  /// Checks run one at a time, so two quick sales never double-alert.
  Future<List<AppNotification>> evaluate({bool notify = true}) {
    final run = _queue.then((_) => _evaluate(notify));
    _queue = run.then((_) {}, onError: (Object _) {});
    return run;
  }

  Future<List<AppNotification>> _evaluate(bool notify) async {
    if (_stopped) return const [];
    final now = _now();
    final created = <AppNotification>[];
    var cleared = 0;

    await database.transaction((txn) async {
      final products = await _products.active(txn, ownerId);
      final saved = await _states.all(txn);
      for (final p in products) {
        final state = evaluateStockState(
          stockMilli: p.stockQtyMilli,
          minStockMilli: p.minStockMilli,
        );
        final before = saved[p.id];
        if (before == state) continue;
        await _states.set(txn, p.id, state, now);

        // Stock was added: the old low / out alerts are done.
        if (before != null && _rank(state) > _rank(before)) {
          cleared += await _notifications.markReadForProduct(txn, p.id, now);
        }

        final type = alertFor(before, state);
        if (type == null || !notify) continue;
        final n = AppNotification(
          id: _newId(),
          ownerId: ownerId,
          productId: p.id,
          type: type,
          message: messageFor(p, type),
          stockQtyMilli: p.stockQtyMilli,
          createdAt: now,
          updatedAt: now,
        );
        await _notifications.insert(txn, n);
        created.add(n);
      }
    });

    if (created.isEmpty) {
      if (cleared > 0) changes.emit({AppTable.notifications});
      return created;
    }
    changes.emit({AppTable.notifications});
    await _popUp(created);
    return created;
  }

  Future<void> _popUp(List<AppNotification> alerts) async {
    final prefs = await _settings.find(database.db, ownerId);
    for (final n in alerts) {
      final wanted = switch (n.type) {
        NotificationType.lowStock => prefs?.notifyLowStock ?? true,
        NotificationType.outOfStock => prefs?.notifyOutOfStock ?? true,
      };
      if (!wanted) continue;
      try {
        await notifier.show(
          AlertPopup(
            productId: n.productId,
            notificationId: n.id,
            title: switch (n.type) {
              NotificationType.lowStock => AppStrings.alertLowTitle,
              NotificationType.outOfStock => AppStrings.alertOutTitle,
            },
            body: n.message,
          ),
        );
      } catch (e, s) {
        logNotificationError(e, s);
      }
    }
  }
}
