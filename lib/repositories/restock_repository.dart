import '../core/database/app_database.dart';
import '../core/database/db_values.dart';
import '../models/product.dart';
import '../models/product_query.dart';
import 'product_repository.dart';

/// One product to buy again.
class RestockItem {
  const RestockItem({
    required this.product,
    required this.categoryName,
    required this.soldMilli,
    required this.suggestedMilli,
  });

  final Product product;
  final String? categoryName;

  /// Sold in the last [RestockRepository.days] days (completed sales).
  final int soldMilli;

  /// Enough for about a week of sales (at least twice the alert level),
  /// minus what is left. Null when there is nothing to go on (no sales and
  /// no alert level): the owner decides.
  final int? suggestedMilli;
}

/// The restock list: Low and Out products with a suggested amount.
class RestockRepository {
  RestockRepository({
    required this.database,
    required this.ownerId,
    required this.products,
    DateTime Function()? now,
  }) : _now = now ?? DateTime.now;

  final AppDatabase database;
  final String ownerId;
  final ProductRepository products;
  final DateTime Function() _now;

  static const int days = 14;
  static const int coverDays = 7;

  Future<List<RestockItem>> load() async {
    final since = _now().subtract(const Duration(days: days));
    final sold = {
      for (final r in await database.db.rawQuery(
        '''
        SELECT i.product_id, SUM(i.quantity_milli) AS q
        FROM sale_items i JOIN sales s ON s.id = i.sale_id
        WHERE s.owner_id = ? AND s.status = 'completed'
          AND s.transaction_at >= ?
        GROUP BY i.product_id
        ''',
        [ownerId, DbValues.ms(since)],
      ))
        r['product_id']! as String: r['q']! as int,
    };

    final items = [
      for (final filter in [StockFilter.out, StockFilter.low])
        ...await products.list(ProductQuery(stock: filter)),
    ];
    final out = [
      for (final i in items)
        RestockItem(
          product: i.product,
          categoryName: i.categoryName,
          soldMilli: sold[i.product.id] ?? 0,
          suggestedMilli: suggest(i.product, sold[i.product.id] ?? 0),
        ),
    ];
    out.sort((a, b) {
      final ca = a.categoryName ?? '￿', cb = b.categoryName ?? '￿';
      final c = ca.toLowerCase().compareTo(cb.toLowerCase());
      return c != 0
          ? c
          : a.product.name.toLowerCase().compareTo(b.product.name.toLowerCase());
    });
    return out;
  }

  /// See [RestockItem.suggestedMilli].
  static int? suggest(Product p, int soldMilli) {
    if (soldMilli == 0 && p.minStockMilli == 0) return null;
    var target = (soldMilli * coverDays / days).ceil();
    if (p.minStockMilli * 2 > target) target = p.minStockMilli * 2;
    var need = target - p.stockQtyMilli;
    if (need <= 0) return null;
    if (!p.unit.allowsDecimal) need = (need / 1000).ceil() * 1000;
    return need;
  }
}
