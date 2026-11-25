import '../../../core/database/app_database.dart';
import '../../../models/product_query.dart';
import '../../../models/stock_movement.dart';
import '../../../providers/reloading_provider.dart';
import '../../../session/owner_session.dart';

class ProductDetailData {
  const ProductDetailData(this.item, this.movements, this.hasMoreMovements);

  /// Null when the product does not exist.
  final ProductListItem? item;
  final List<StockMovement> movements;
  final bool hasMoreMovements;
}

/// One product plus its stock history (20 at a time, "Show more" for more).
class ProductDetailProvider extends ReloadingProvider<ProductDetailData> {
  ProductDetailProvider(this._session, this.productId)
    : super(_session.changes, {
        AppTable.products,
        AppTable.categories,
        AppTable.stockMovements,
      }) {
    reload();
  }

  final OwnerSession _session;
  final String productId;

  static const int pageSize = 20;
  int _shown = pageSize;

  OwnerSession get session => _session;

  @override
  Future<ProductDetailData> fetch() async {
    final item = await _session.products.find(productId);
    // Ask for one extra row to know whether "Show more" is needed.
    final rows = await _session.products.movements(
      productId,
      limit: _shown + 1,
    );
    return ProductDetailData(
      item,
      rows.take(_shown).toList(),
      rows.length > _shown,
    );
  }

  Future<void> showMore() {
    _shown += pageSize;
    return reload();
  }
}
