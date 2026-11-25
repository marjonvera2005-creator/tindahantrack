import 'dart:async';

import '../../../core/database/app_database.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../models/category.dart';
import '../../../models/product_query.dart';
import '../../../providers/reloading_provider.dart';
import '../../../session/owner_session.dart';

class ProductListData {
  const ProductListData(this.items, this.categories);
  final List<ProductListItem> items;
  final List<CategoryWithCount> categories;
}

/// Products tab state: search text, filters, and the matching products.
class ProductListProvider extends ReloadingProvider<ProductListData> {
  ProductListProvider(
    this._session, {
    ProductQuery query = const ProductQuery(),
  })
    // Named parameters cannot be private.
    // ignore: prefer_initializing_formals
    : _query = query,
       super(_session.changes, {AppTable.products, AppTable.categories}) {
    reload();
  }

  final OwnerSession _session;
  ProductQuery _query;
  Timer? _debounce;

  ProductQuery get query => _query;

  @override
  Future<ProductListData> fetch() async => ProductListData(
    await _session.products.list(_query),
    await _session.categories.list(),
  );

  /// Waits a moment after typing before searching.
  void setSearch(String text) {
    _query = _query.copyWith(search: text);
    _debounce?.cancel();
    _debounce = Timer(AppDurations.searchDebounce, reload);
    notifyListeners();
  }

  void setStockFilter(StockFilter filter) {
    _query = _query.copyWith(stock: filter);
    reload();
    notifyListeners();
  }

  void setCategory(CategoryFilter category) {
    _query = _query.copyWith(category: category);
    reload();
    notifyListeners();
  }

  void clearFilters() {
    _query = ProductQuery(status: _query.status);
    reload();
    notifyListeners();
  }

  @override
  void dispose() {
    _debounce?.cancel();
    super.dispose();
  }
}
