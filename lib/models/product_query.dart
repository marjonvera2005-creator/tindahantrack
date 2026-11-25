import 'customer.dart';
import 'enums.dart';
import 'product.dart';
import 'sale.dart';
import 'stock_movement.dart';

/// Stock filter on the Products tab (also the Stock Monitoring view).
enum StockFilter { all, low, out, available }

/// Which category to show: everything, one category, or none set.
sealed class CategoryFilter {
  const CategoryFilter();
}

class AnyCategory extends CategoryFilter {
  const AnyCategory();
}

class InCategory extends CategoryFilter {
  const InCategory(this.categoryId);
  final String categoryId;

  @override
  bool operator ==(Object other) =>
      other is InCategory && other.categoryId == categoryId;

  @override
  int get hashCode => categoryId.hashCode;
}

class Uncategorized extends CategoryFilter {
  const Uncategorized();
}

class ProductQuery {
  const ProductQuery({
    this.search = '',
    this.category = const AnyCategory(),
    this.stock = StockFilter.all,
    this.status = ProductStatus.active,
  });

  final String search;
  final CategoryFilter category;
  final StockFilter stock;
  final ProductStatus status;

  bool get isFiltered =>
      search.trim().isNotEmpty ||
      category is! AnyCategory ||
      stock != StockFilter.all;

  ProductQuery copyWith({
    String? search,
    CategoryFilter? category,
    StockFilter? stock,
  }) =>
      ProductQuery(
        search: search ?? this.search,
        category: category ?? this.category,
        stock: stock ?? this.stock,
        status: status,
      );
}

/// A product with its category name for list rows and details.
class ProductListItem {
  const ProductListItem(this.product, this.categoryName);
  final Product product;
  final String? categoryName;
}

/// A stock movement with the product it belongs to (for activity lists).
class MovementListItem {
  const MovementListItem(this.movement, this.productName, this.unit);
  final StockMovement movement;
  final String productName;
  final ProductUnit unit;
}

/// Everything the Home tab shows.
class DashboardSummary {
  const DashboardSummary({
    required this.activeProducts,
    required this.lowStock,
    required this.outOfStock,
    required this.todaySalesCentavos,
    required this.todaySalesCount,
    required this.todayCostCentavos,
    required this.recentSales,
    required this.recentMovements,
    this.streak = const SalesStreak.none(),
    this.utang,
  });

  /// Utang totals (null before the first customer exists).
  final UtangSummary? utang;

  /// Days in a row with at least one recorded sale.
  final SalesStreak streak;

  final int activeProducts;
  final int lowStock;
  final int outOfStock;
  final int todaySalesCentavos;
  final int todaySalesCount;

  /// Product cost of today's completed sales (for gross profit).
  final int todayCostCentavos;
  final List<Sale> recentSales;
  final List<MovementListItem> recentMovements;

  int get todayGrossProfitCentavos => todaySalesCentavos - todayCostCentavos;
}

/// Selling streak: days in a row (phone's local days) with at least one
/// completed sale. A streak is still alive today until midnight even if
/// nothing was sold yet, so the owner is nudged to keep it going.
class SalesStreak {
  const SalesStreak({
    required this.current,
    required this.best,
    required this.soldToday,
    required this.lastSevenDays,
  });

  const SalesStreak.none()
    : current = 0,
      best = 0,
      soldToday = false,
      lastSevenDays = const [false, false, false, false, false, false, false];

  final int current;
  final int best;
  final bool soldToday;

  /// Oldest first; the last entry is today.
  final List<bool> lastSevenDays;

  /// [days] are day numbers (days since 1970 in local time) that had a
  /// sale; [today] is today's day number.
  factory SalesStreak.fromDays(Set<int> days, int today) {
    final soldToday = days.contains(today);
    var current = 0;
    for (var d = soldToday ? today : today - 1; days.contains(d); d--) {
      current++;
    }
    var best = 0;
    for (final d in days) {
      if (days.contains(d - 1)) continue; // not the start of a run
      var run = 0;
      while (days.contains(d + run)) {
        run++;
      }
      if (run > best) best = run;
    }
    return SalesStreak(
      current: current,
      best: best,
      soldToday: soldToday,
      lastSevenDays: [for (var i = 6; i >= 0; i--) days.contains(today - i)],
    );
  }
}
