import 'package:intl/intl.dart';

import '../core/database/app_database.dart';
import '../core/database/daos/sale_dao.dart';
import '../core/utils/date_utils.dart';
import '../models/enums.dart';

enum ReportPeriodKind { daily, weekly, monthly }

/// A report period in local time: [start] <= time < [end].
/// Weeks start on Monday.
class ReportPeriod {
  const ReportPeriod._(this.kind, this.start, this.end);

  final ReportPeriodKind kind;
  final DateTime start;
  final DateTime end;

  /// The period containing [now].
  static ReportPeriod current(ReportPeriodKind kind, DateTime now) {
    final d = AppDates.today(now).start;
    return switch (kind) {
      ReportPeriodKind.daily =>
        ReportPeriod._(kind, d, DateTime(d.year, d.month, d.day + 1)),
      ReportPeriodKind.weekly => _week(d),
      ReportPeriodKind.monthly => ReportPeriod._(
        kind,
        DateTime(d.year, d.month),
        DateTime(d.year, d.month + 1),
      ),
    };
  }

  static ReportPeriod _week(DateTime day) {
    final monday = DateTime(day.year, day.month, day.day - (day.weekday - 1));
    return ReportPeriod._(
      ReportPeriodKind.weekly,
      monday,
      DateTime(monday.year, monday.month, monday.day + 7),
    );
  }

  ReportPeriod get previous => switch (kind) {
    ReportPeriodKind.daily => ReportPeriod._(
      kind,
      DateTime(start.year, start.month, start.day - 1),
      start,
    ),
    ReportPeriodKind.weekly =>
      _week(DateTime(start.year, start.month, start.day - 7)),
    ReportPeriodKind.monthly => ReportPeriod._(
      kind,
      DateTime(start.year, start.month - 1),
      start,
    ),
  };

  ReportPeriod get next => switch (kind) {
    ReportPeriodKind.daily => ReportPeriod._(
      kind,
      end,
      DateTime(end.year, end.month, end.day + 1),
    ),
    ReportPeriodKind.weekly => _week(end),
    ReportPeriodKind.monthly =>
      ReportPeriod._(kind, end, DateTime(end.year, end.month + 1)),
  };

  /// The future has no sales; the "next" arrow stops at the current period.
  bool isCurrentOrLater(DateTime now) => !end.isBefore(
    current(kind, now).end,
  );

  String label(DateTime now) {
    switch (kind) {
      case ReportPeriodKind.daily:
        final today = AppDates.today(now).start;
        if (start == today) return 'Today';
        if (start == DateTime(today.year, today.month, today.day - 1)) {
          return 'Yesterday';
        }
        return DateFormat('EEE, MMM d, y').format(start);
      case ReportPeriodKind.weekly:
        final last = DateTime(end.year, end.month, end.day - 1);
        return '${DateFormat('MMM d').format(start)} to '
            '${DateFormat('MMM d').format(last)}';
      case ReportPeriodKind.monthly:
        return DateFormat('MMMM y').format(start);
    }
  }

  /// Chart bars: hours of the day, days of the week, or days of the month.
  int get bucketCount => switch (kind) {
    ReportPeriodKind.daily => 24,
    ReportPeriodKind.weekly => 7,
    ReportPeriodKind.monthly => DateTime(start.year, start.month + 1, 0).day,
  };

  int bucketOf(DateTime local) => switch (kind) {
    ReportPeriodKind.daily => local.hour,
    ReportPeriodKind.weekly => local.weekday - 1,
    ReportPeriodKind.monthly => local.day - 1,
  };

  /// Short axis label for bar [i] ("6a", "Mon", "15").
  String bucketLabel(int i) => switch (kind) {
    ReportPeriodKind.daily => i == 0
        ? '12a'
        : i < 12
        ? '${i}a'
        : i == 12
        ? '12p'
        : '${i - 12}p',
    ReportPeriodKind.weekly => const [
      'Mon',
      'Tue',
      'Wed',
      'Thu',
      'Fri',
      'Sat',
      'Sun',
    ][i],
    ReportPeriodKind.monthly => '${i + 1}',
  };

  /// Longer name for the tapped bar ("2 PM to 3 PM", "Wednesday", "Nov 15").
  String bucketTitle(int i) {
    switch (kind) {
      case ReportPeriodKind.daily:
        final from = DateTime(start.year, start.month, start.day, i);
        final f = DateFormat('h a');
        return '${f.format(from)} to '
            '${f.format(from.add(const Duration(hours: 1)))}';
      case ReportPeriodKind.weekly:
        return DateFormat('EEEE, MMM d').format(
          DateTime(start.year, start.month, start.day + i),
        );
      case ReportPeriodKind.monthly:
        return DateFormat('MMM d').format(
          DateTime(start.year, start.month, i + 1),
        );
    }
  }
}

/// One product's sales in the period.
class BestSeller {
  const BestSeller({
    required this.productId,
    required this.name,
    required this.unit,
    required this.quantityMilli,
    required this.revenueCentavos,
  });

  final String productId;
  final String name;
  final ProductUnit unit;
  final int quantityMilli;
  final int revenueCentavos;
}

/// Current stock value (not period-based).
class InventoryValue {
  const InventoryValue({
    required this.atCostCentavos,
    required this.atPriceCentavos,
    required this.productsWithoutCost,
  });

  final int atCostCentavos;
  final int atPriceCentavos;
  final int productsWithoutCost;
}

class ReportData {
  const ReportData({
    required this.period,
    required this.revenueCentavos,
    required this.costCentavos,
    required this.saleCount,
    required this.buckets,
    required this.bestSellers,
    required this.inventory,
    this.utangSalesCentavos = 0,
    this.collectedCentavos = 0,
  });

  final ReportPeriod period;

  /// Part of [revenueCentavos] sold on utang (not cash yet).
  final int utangSalesCentavos;

  /// Utang payments received in the period.
  final int collectedCentavos;
  final int revenueCentavos;
  final int costCentavos;
  final int saleCount;

  /// Revenue per chart bar.
  final List<int> buckets;

  /// Every product sold in the period (sort as needed).
  final List<BestSeller> bestSellers;
  final InventoryValue inventory;

  int get profitCentavos => revenueCentavos - costCentavos;

  /// Profit as a share of revenue, or null with no sales.
  double? get margin =>
      revenueCentavos == 0 ? null : profitCentavos / revenueCentavos;

  /// Top 10 by money earned.
  List<BestSeller> get topByRevenue =>
      ([...bestSellers]..sort((a, b) {
            final c = b.revenueCentavos.compareTo(a.revenueCentavos);
            return c != 0 ? c : a.name.compareTo(b.name);
          }))
          .take(10)
          .toList();

  /// Top 10 by amount sold, per unit (pcs and kg can't be added together).
  Map<ProductUnit, List<BestSeller>> get topByQuantity {
    final out = <ProductUnit, List<BestSeller>>{};
    for (final b in bestSellers) {
      out.putIfAbsent(b.unit, () => []).add(b);
    }
    for (final list in out.values) {
      list.sort((a, b) {
        final c = b.quantityMilli.compareTo(a.quantityMilli);
        return c != 0 ? c : a.name.compareTo(b.name);
      });
      if (list.length > 10) list.removeRange(10, list.length);
    }
    return out;
  }
}

/// Read-only report numbers. Reversed sales are never counted.
class ReportRepository {
  ReportRepository({required this.database, required this.ownerId});

  final AppDatabase database;
  final String ownerId;

  static const _sales = SaleDao();

  Future<ReportData> load(ReportPeriod period) async {
    final db = database.db;
    final startMs = period.start.millisecondsSinceEpoch;
    final endMs = period.end.millisecondsSinceEpoch;

    final totals = await _sales.totals(db, ownerId, startMs, endMs);

    final buckets = List<int>.filled(period.bucketCount, 0);
    final rows = await db.rawQuery(
      '''
      SELECT transaction_at, total_centavos FROM sales
      WHERE owner_id = ? AND status = 'completed'
        AND transaction_at >= ? AND transaction_at < ?
      ''',
      [ownerId, startMs, endMs],
    );
    for (final r in rows) {
      final local = DateTime.fromMillisecondsSinceEpoch(
        r['transaction_at']! as int,
      );
      buckets[period.bucketOf(local)] += r['total_centavos']! as int;
    }

    final sold = await db.rawQuery(
      '''
      SELECT i.product_id AS product_id,
             i.unit_snapshot AS unit,
             COALESCE(p.name, MAX(i.product_name_snapshot)) AS name,
             SUM(i.quantity_milli) AS qty,
             SUM(i.subtotal_centavos) AS revenue
      FROM sale_items i
      JOIN sales s ON s.id = i.sale_id
      LEFT JOIN products p ON p.id = i.product_id
      WHERE s.owner_id = ? AND s.status = 'completed'
        AND s.transaction_at >= ? AND s.transaction_at < ?
      GROUP BY i.product_id, i.unit_snapshot
      ''',
      [ownerId, startMs, endMs],
    );

    final inv = (await db.rawQuery(
      '''
      SELECT
        COALESCE(SUM((stock_qty_milli * purchase_price_centavos + 500) / 1000), 0)
          AS at_cost,
        COALESCE(SUM((stock_qty_milli * selling_price_centavos + 500) / 1000), 0)
          AS at_price,
        COALESCE(SUM(CASE WHEN purchase_price_centavos = 0 THEN 1 ELSE 0 END), 0)
          AS no_cost
      FROM products
      WHERE owner_id = ? AND status = 'active' AND deleted_at IS NULL
      ''',
      [ownerId],
    )).first;

    final utang = await db.rawQuery(
      '''
      SELECT COALESCE(SUM(total_centavos), 0) AS t FROM sales
      WHERE owner_id = ? AND status = 'completed' AND payment_method = 'utang'
        AND transaction_at >= ? AND transaction_at < ?
      ''',
      [ownerId, startMs, endMs],
    );
    final collected = await db.rawQuery(
      '''
      SELECT COALESCE(SUM(amount_centavos), 0) AS t FROM customer_payments
      WHERE owner_id = ? AND voided_at IS NULL
        AND paid_at >= ? AND paid_at < ?
      ''',
      [ownerId, startMs, endMs],
    );

    return ReportData(
      period: period,
      utangSalesCentavos: utang.first['t']! as int,
      collectedCentavos: collected.first['t']! as int,
      revenueCentavos: totals.totalCentavos,
      costCentavos: totals.costCentavos,
      saleCount: totals.count,
      buckets: buckets,
      bestSellers: [
        for (final r in sold)
          BestSeller(
            productId: r['product_id']! as String,
            name: r['name']! as String,
            unit: ProductUnit.fromCode(r['unit']! as String),
            quantityMilli: r['qty']! as int,
            revenueCentavos: r['revenue']! as int,
          ),
      ],
      inventory: InventoryValue(
        atCostCentavos: inv['at_cost']! as int,
        atPriceCentavos: inv['at_price']! as int,
        productsWithoutCost: inv['no_cost']! as int,
      ),
    );
  }

  /// Active products with no purchase cost (profit can't be estimated).
  Future<List<({String id, String name})>> productsWithoutCost() async {
    final rows = await database.db.query(
      'products',
      columns: ['id', 'name'],
      where:
          "owner_id = ? AND status = 'active' AND deleted_at IS NULL "
          'AND purchase_price_centavos = 0',
      whereArgs: [ownerId],
      orderBy: 'name COLLATE NOCASE',
    );
    return [
      for (final r in rows) (id: r['id']! as String, name: r['name']! as String),
    ];
  }
}
