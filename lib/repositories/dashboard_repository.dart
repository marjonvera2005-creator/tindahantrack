import '../core/database/app_database.dart';
import '../core/database/daos/product_dao.dart';
import '../core/database/daos/sale_dao.dart';
import '../core/database/daos/stock_movement_dao.dart';
import '../core/database/db_values.dart';
import '../core/utils/date_utils.dart';
import '../models/customer.dart';
import '../models/product_query.dart';
import 'customer_repository.dart';

/// Read-only numbers for the Home tab. Everything comes from the phone, so
/// it works the same with or without internet.
class DashboardRepository {
  DashboardRepository({
    required this.database,
    required this.ownerId,
    DateTime Function()? now,
  }) : _now = now ?? DateTime.now;

  final AppDatabase database;
  final String ownerId;
  final DateTime Function() _now;

  static const _products = ProductDao();
  static const _sales = SaleDao();
  static const _movements = StockMovementDao();

  Future<DashboardSummary> load() async {
    final db = database.db;
    final today = AppDates.today(_now());
    final counts = await _products.stockCounts(db, ownerId);
    final totals = await _sales.totals(
      db,
      ownerId,
      DbValues.ms(today.start),
      DbValues.ms(today.end),
    );
    return DashboardSummary(
      activeProducts: counts.total,
      lowStock: counts.low,
      outOfStock: counts.out,
      todaySalesCentavos: totals.totalCentavos,
      todaySalesCount: totals.count,
      todayCostCentavos: totals.costCentavos,
      recentSales: await _sales.recent(db, ownerId),
      recentMovements: await _movements.recent(db, ownerId),
      streak: await streak(),
      utang: await _utang(),
    );
  }

  Future<UtangSummary?> _utang() async {
    final any = await database.db.rawQuery(
      'SELECT 1 FROM customers WHERE owner_id = ? LIMIT 1',
      [ownerId],
    );
    if (any.isEmpty) return null;
    return CustomerRepository.summaryOf(database.db, ownerId, _now());
  }

  /// Selling streak from completed sales of the last 400 days.
  Future<SalesStreak> streak() async {
    final now = _now();
    const dayMs = 86400000;
    final offset = now.toLocal().timeZoneOffset.inMilliseconds;
    final today = (now.millisecondsSinceEpoch + offset) ~/ dayMs;
    final rows = await database.db.rawQuery(
      '''
      SELECT DISTINCT (transaction_at + ?) / $dayMs AS d FROM sales
      WHERE owner_id = ? AND status = 'completed' AND transaction_at >= ?
      ''',
      [offset, ownerId, now.millisecondsSinceEpoch - 400 * dayMs],
    );
    return SalesStreak.fromDays(
      {for (final r in rows) r['d']! as int},
      today,
    );
  }
}
