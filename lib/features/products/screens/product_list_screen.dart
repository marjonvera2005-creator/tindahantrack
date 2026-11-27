import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../providers/staff_mode.dart';
import '../../shell/app_shell.dart';
import '../../../core/constants/app_strings.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_icons.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/widgets/confirm_sheet.dart';
import '../../../core/widgets/empty_state.dart';
import '../../../core/widgets/load_view.dart';
import '../../../models/enums.dart';
import '../../../models/product_query.dart';
import '../../../providers/session_provider.dart';
import '../providers/product_list_provider.dart';
import '../widgets/product_tile.dart';
import '../../inventory/screens/count_stock_screen.dart';
import '../../inventory/screens/restock_screen.dart';
import 'edit_prices_screen.dart';
import '../../scanner/link_barcode.dart';
import 'categories_screen.dart';
import 'product_detail_screen.dart';
import 'product_form_screen.dart';

/// Products tab (P01), the Stock Monitoring filters, and Archived products.
class ProductListScreen extends StatelessWidget {
  const ProductListScreen({
    super.key,
    this.archived = false,
    this.initialStock = StockFilter.all,
  });

  /// Shows archived products (restorable) instead of active ones.
  final bool archived;

  /// Opens pre-filtered, e.g. from the Low stock tile on Home.
  final StockFilter initialStock;

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider(
      create: (ctx) => ProductListProvider(
        ctx.read<SessionProvider>().session,
        query: ProductQuery(
          stock: initialStock,
          status: archived ? ProductStatus.archived : ProductStatus.active,
        ),
      ),
      child: _ProductListView(archived: archived),
    );
  }
}

class _ProductListView extends StatefulWidget {
  const _ProductListView({required this.archived});

  final bool archived;

  @override
  State<_ProductListView> createState() => _ProductListViewState();
}

enum _Menu {
  countStock,
  restock,
  editPrices,
  linkBarcodes,
  categories,
  archived,
}

class _ProductListViewState extends State<_ProductListView> {
  final _search = TextEditingController();

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  Future<void> _emptyTrash(int count) async {
    final ok = await ConfirmSheet.show(
      context,
      title: AppStrings.emptyTrashTitle,
      message: AppStrings.emptyTrashMessage(count),
      confirmLabel: AppStrings.emptyTrash,
      isDanger: true,
    );
    if (!ok || !mounted) return;
    final messenger = ScaffoldMessenger.of(context);
    final result =
        await context.read<SessionProvider>().session.products.emptyTrash();
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(
            result.isOk ? AppStrings.trashEmptied : AppStrings.saveFailed,
          ),
        ),
      );
  }

  void _open(Widget screen) => Navigator.of(
    context,
  ).push(MaterialPageRoute<void>(builder: (_) => screen));

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<ProductListProvider>();
    final query = provider.query;
    // Staff look up prices and stock; adding and editing is for the owner.
    final staff = context.isStaff;

    return Scaffold(
      appBar: AppBar(
        title: Text(
          widget.archived
              ? AppStrings.archivedProductsTitle
              : AppStrings.navProducts,
        ),
        leading: const TabBackButton(),
        actions: [
          if (widget.archived && (provider.data?.items.isNotEmpty ?? false))
            // An icon fits the bar in every language and font size.
            IconButton(
              tooltip: AppStrings.emptyTrash,
              color: AppColors.onHeader,
              icon: const Icon(Icons.delete_sweep_outlined),
              onPressed: () => _emptyTrash(provider.data!.items.length),
            ),
          if (!widget.archived && !staff)
            PopupMenuButton<_Menu>(
              onSelected: (m) => switch (m) {
                _Menu.countStock => _open(const CountStockScreen()),
                _Menu.restock => _open(const RestockScreen()),
                _Menu.editPrices => _open(const EditPricesScreen()),
                _Menu.linkBarcodes => openLinkBarcodes(
                  context,
                  products: context.read<SessionProvider>().session.products,
                ),
                _Menu.categories => _open(const CategoriesScreen()),
                _Menu.archived => _open(
                  const ProductListScreen(archived: true),
                ),
              },
              itemBuilder: (_) => [
                PopupMenuItem(
                  value: _Menu.countStock,
                  child: ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: Icon(Icons.fact_check_outlined),
                    title: Text(AppStrings.countTitle),
                  ),
                ),
                PopupMenuItem(
                  value: _Menu.restock,
                  child: ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: Icon(Icons.shopping_cart_outlined),
                    title: Text(AppStrings.restockTitle),
                  ),
                ),
                PopupMenuItem(
                  value: _Menu.editPrices,
                  child: ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: Icon(Icons.sell_outlined),
                    title: Text(AppStrings.pricesTitle),
                  ),
                ),
                PopupMenuItem(
                  value: _Menu.linkBarcodes,
                  child: ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: Icon(Icons.qr_code_scanner),
                    title: Text(AppStrings.linkBarcodesTitle),
                  ),
                ),
                PopupMenuItem(
                  value: _Menu.categories,
                  child: Text(AppStrings.categoriesTitle),
                ),
                PopupMenuItem(
                  value: _Menu.archived,
                  child: ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: Icon(Icons.delete_outline),
                    title: Text(AppStrings.archivedProductsTitle),
                  ),
                ),
              ],
            ),
        ],
      ),
      floatingActionButton: widget.archived || staff
          ? null
          : FloatingActionButton.extended(
              // No shared-element animation between screens.
              heroTag: null,
              onPressed: () => _open(const ProductFormScreen()),
              icon: const Icon(AppIcons.plus),
              label: Text(AppStrings.addProduct),
            ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.screen,
              AppSpacing.md,
              AppSpacing.screen,
              AppSpacing.sm,
            ),
            child: TextField(
              controller: _search,
              textInputAction: TextInputAction.search,
              onChanged: provider.setSearch,
              decoration: InputDecoration(
                hintText: AppStrings.searchProducts,
                prefixIcon: const Icon(Icons.search),
                suffixIcon: query.search.isEmpty
                    ? null
                    : IconButton(
                        tooltip: AppStrings.clearSearch,
                        icon: const Icon(Icons.close),
                        onPressed: () {
                          _search.clear();
                          provider.setSearch('');
                        },
                      ),
              ),
            ),
          ),
          if (!widget.archived) _StockFilterRow(provider: provider),
          _CategoryRow(provider: provider),
          const Divider(),
          Expanded(
            child: LoadView<ProductListData>(
              provider: provider,
              errorMessage: AppStrings.loadProductsFailed,
              builder: (context, data) => _buildList(context, provider, data),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildList(
    BuildContext context,
    ProductListProvider provider,
    ProductListData data,
  ) {
    if (data.items.isEmpty) {
      if (provider.query.isFiltered) {
        return EmptyState(
          icon: Icons.search_off,
          title: AppStrings.noMatchesTitle(provider.query.search),
          message: AppStrings.noMatchesMessage,
          actionLabel: AppStrings.clearFilters,
          onAction: () {
            _search.clear();
            provider.clearFilters();
          },
        );
      }
      if (widget.archived) {
        return EmptyState(
          icon: Icons.inventory_outlined,
          title: AppStrings.noArchivedTitle,
          message: AppStrings.noArchivedMessage,
        );
      }
      return EmptyState(
        icon: AppIcons.package,
        title: AppStrings.noProductsTitle,
        message: AppStrings.noProductsMessage,
        actionLabel: AppStrings.addProduct,
        actionIcon: AppIcons.plus,
        onAction: () => _open(const ProductFormScreen()),
      );
    }
    return ListView.builder(
      // Room so the last row is not hidden behind the Add button.
      padding: const EdgeInsets.only(bottom: 96),
      itemCount: data.items.length,
      itemBuilder: (_, i) {
        final item = data.items[i];
        return ProductTile(
          item: item,
          showBadge: !widget.archived,
          onTap: () => _open(ProductDetailScreen(productId: item.product.id)),
        );
      },
    );
  }
}

class _StockFilterRow extends StatelessWidget {
  const _StockFilterRow({required this.provider});

  final ProductListProvider provider;

  static final _labels = {
    StockFilter.all: AppStrings.filterAll,
    StockFilter.low: AppStrings.filterLow,
    StockFilter.out: AppStrings.filterOut,
    StockFilter.available: AppStrings.filterAvailable,
  };

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 52,
      child: ListView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.screen),
        children: [
          for (final f in StockFilter.values) ...[
            ChoiceChip(
              label: Text(_labels[f]!),
              selected: provider.query.stock == f,
              onSelected: (_) => provider.setStockFilter(f),
            ),
            const SizedBox(width: AppSpacing.sm),
          ],
        ],
      ),
    );
  }
}

class _CategoryRow extends StatelessWidget {
  const _CategoryRow({required this.provider});

  final ProductListProvider provider;

  @override
  Widget build(BuildContext context) {
    final categories = provider.data?.categories ?? const [];
    if (categories.isEmpty) return const SizedBox.shrink();
    final selected = provider.query.category;

    Widget chip(String label, CategoryFilter value) => Padding(
      padding: const EdgeInsets.only(right: AppSpacing.sm),
      child: FilterChip(
        label: Text(label),
        selected:
            selected == value ||
            (value is AnyCategory && selected is AnyCategory) ||
            (value is Uncategorized && selected is Uncategorized),
        onSelected: (_) => provider.setCategory(value),
        selectedColor: AppColors.green50,
      ),
    );

    return SizedBox(
      height: 52,
      child: ListView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.screen),
        children: [
          chip(AppStrings.allCategories, const AnyCategory()),
          for (final c in categories)
            chip(c.category.name, InCategory(c.category.id)),
          chip(AppStrings.uncategorized, const Uncategorized()),
        ],
      ),
    );
  }
}
