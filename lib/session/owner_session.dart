import 'package:flutter/foundation.dart';
import 'package:sqflite/sqflite.dart';
import 'package:uuid/uuid.dart';

import '../core/database/app_database.dart';
import '../core/database/daos/meta_dao.dart';
import '../core/database/daos/profile_dao.dart';
import '../core/events/local_change_bus.dart';
import '../core/utils/pin_hash.dart';
import '../models/profile.dart';
import '../repositories/category_repository.dart';
import '../repositories/customer_repository.dart';
import '../repositories/dashboard_repository.dart';
import '../repositories/integrity_check.dart';
import '../repositories/inventory_repository.dart';
import '../repositories/notification_repository.dart';
import '../repositories/product_repository.dart';
import '../repositories/report_repository.dart';
import '../repositories/restock_repository.dart';
import '../repositories/sales_repository.dart';
import '../repositories/settings_repository.dart';
import '../repositories/staff_repository.dart';
import '../repositories/transaction_numbers.dart';
import '../services/connectivity_service.dart';
import '../services/device_owner_store.dart';
import '../services/local_notification_service.dart';
import '../services/stock_alert_service.dart';
import '../sync/sync_api.dart';
import '../sync/sync_service.dart';

/// Everything tied to the signed-in owner's data on this phone: their
/// database file, the change bus, and the repositories screens use.
///
/// Screens never touch [database] directly; they go through repositories.
class OwnerSession {
  OwnerSession._({
    required this.owner,
    required this.database,
    required this.changes,
    required this.deviceId,
    required this.settings,
    required this.categories,
    required this.products,
    required this.dashboard,
    required this.sales,
    required this.inventory,
    required this.notifications,
    required this.customers,
    required this.alerts,
    required this.sync,
    required this.reports,
    required this.restock,
    required this.staff,
  });

  final DeviceOwner owner;
  final AppDatabase database;
  final LocalChangeBus changes;

  /// Random id for this phone, created with the database.
  final String deviceId;

  final SettingsRepository settings;
  final CategoryRepository categories;
  final ProductRepository products;
  final DashboardRepository dashboard;
  final SalesRepository sales;
  final InventoryRepository inventory;
  final NotificationRepository notifications;
  final CustomerRepository customers;

  /// Watches stock and creates low/out-of-stock alerts (Phase 7).
  final StockAlertService alerts;

  /// Cloud backup (Phase 9). Off when [SyncService.enabled] is false.
  final SyncService sync;
  final ReportRepository reports;
  final RestockRepository restock;

  /// Staff members and their PINs (Phase 19).
  final StaffRepository staff;

  String get ownerId => owner.userId;

  /// Opens (or creates) [owner]'s database and prepares the repositories.
  ///
  /// [notifier] shows phone pop-ups; tests leave it out (silent).
  static Future<OwnerSession> open(
    DeviceOwner owner, {
    DatabaseFactory? factory,
    String? path,
    DateTime Function()? now,
    LocalNotificationService? notifier,
    SyncApi? syncApi,
    ConnectivityService? connectivity,
    int pinIterations = PinHash.defaultIterations,
    bool hashPinsInIsolate = true,
  }) async {
    final clock = now ?? DateTime.now;
    final database =
        await AppDatabase.open(owner.userId, factory: factory, path: path);

    final at = clock();
    await const ProfileDao().insertIfMissing(
      database.db,
      Profile(
        id: owner.userId,
        email: owner.email,
        createdAt: at,
        updatedAt: at,
      ),
    );

    const meta = MetaDao();
    var deviceId = await meta.get(database.db, MetaDao.deviceId);
    if (deviceId == null) {
      deviceId = const Uuid().v4();
      await meta.set(database.db, MetaDao.deviceId, deviceId);
    }

    final changes = LocalChangeBus();
    final deviceCode = TransactionNumbers.deviceCode(deviceId);
    final sales = SalesRepository(
      database: database,
      ownerId: owner.userId,
      changes: changes,
      now: clock,
      deviceCode: deviceCode,
    );
    final products = ProductRepository(
      database: database,
      ownerId: owner.userId,
      changes: changes,
      now: clock,
    );
    final alerts = StockAlertService(
      database: database,
      ownerId: owner.userId,
      changes: changes,
      notifier: notifier ?? SilentNotificationService(),
      now: clock,
    );
    final session = OwnerSession._(
      owner: owner,
      database: database,
      changes: changes,
      deviceId: deviceId,
      settings: SettingsRepository(
        database: database,
        ownerId: owner.userId,
        changes: changes,
        now: clock,
      ),
      categories: CategoryRepository(
        database: database,
        ownerId: owner.userId,
        changes: changes,
        now: clock,
      ),
      products: products,
      dashboard: DashboardRepository(
        database: database,
        ownerId: owner.userId,
        now: clock,
      ),
      sales: sales,
      inventory: InventoryRepository(
        database: database,
        ownerId: owner.userId,
        changes: changes,
        sales: sales,
        now: clock,
      ),
      notifications: NotificationRepository(
        database: database,
        ownerId: owner.userId,
        changes: changes,
        now: clock,
      ),
      customers: CustomerRepository(
        database: database,
        ownerId: owner.userId,
        changes: changes,
        now: clock,
      ),
      alerts: alerts,
      sync: SyncService(
        database: database,
        ownerId: owner.userId,
        deviceCode: deviceCode,
        changes: changes,
        connectivity: connectivity ?? FixedConnectivity(),
        alerts: alerts,
        api: syncApi,
        now: clock,
      ),
      reports: ReportRepository(database: database, ownerId: owner.userId),
      restock: RestockRepository(
        database: database,
        ownerId: owner.userId,
        products: products,
        now: clock,
      ),
      staff: StaffRepository(
        database: database,
        ownerId: owner.userId,
        changes: changes,
        now: clock,
        iterations: pinIterations,
        runHashInIsolate: hashPinsInIsolate,
      ),
    );
    // Checks every product once now (app open), then after each change.
    await alerts.start();
    if (!kReleaseMode) await _logStockCheck(database);
    await session.sync.start();
    return session;
  }

  /// Developer check (docs section 7): stock must match its movements.
  static Future<void> _logStockCheck(AppDatabase database) async {
    try {
      final bad = await IntegrityCheck(database).stockMismatches();
      debugPrint(
        bad.isEmpty
            ? 'TindahanTrack check: stock matches movements'
            : 'TindahanTrack check: ${bad.length} stock mismatch(es): $bad',
      );
    } catch (e) {
      debugPrint('TindahanTrack check failed: $e');
    }
  }

  Future<void> close() async {
    await sync.stop();
    await alerts.stop();
    await changes.close();
    await database.close();
  }
}
