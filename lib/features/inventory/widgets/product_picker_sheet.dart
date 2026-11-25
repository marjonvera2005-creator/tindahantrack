import 'dart:async';

import 'package:flutter/material.dart';

import '../../../core/constants/app_strings.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_typography.dart';
import '../../../models/product.dart';
import '../../../models/product_query.dart';
import '../../../repositories/product_repository.dart';
import '../../products/widgets/product_tile.dart';

/// Product picker (I03). With [disableOutOfStock], products with no stock
/// are shown but cannot be picked (for Reduce stock and sales).
Future<Product?> showProductPicker(
  BuildContext context, {
  required ProductRepository products,
  bool disableOutOfStock = false,
  String? title,
}) => showModalBottomSheet<Product>(
  context: context,
  isScrollControlled: true,
  useSafeArea: true,
  builder: (_) => _ProductPicker(
    products: products,
    disableOutOfStock: disableOutOfStock,
    title: title,
  ),
);

class _ProductPicker extends StatefulWidget {
  const _ProductPicker({
    required this.products,
    required this.disableOutOfStock,
    this.title,
  });

  final ProductRepository products;
  final bool disableOutOfStock;
  final String? title;

  @override
  State<_ProductPicker> createState() => _ProductPickerState();
}

class _ProductPickerState extends State<_ProductPicker> {
  final _search = TextEditingController();
  Timer? _debounce;
  List<ProductListItem>? _items;
  int _request = 0;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _search.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final request = ++_request;
    final items = await widget.products.list(
      ProductQuery(search: _search.text),
    );
    // Alphabetical here: the owner is looking for a name.
    items.sort(
      (a, b) =>
          a.product.name.toLowerCase().compareTo(b.product.name.toLowerCase()),
    );
    if (mounted && request == _request) setState(() => _items = items);
  }

  @override
  Widget build(BuildContext context) {
    final items = _items;
    final keyboard = MediaQuery.viewInsetsOf(context).bottom;
    return Padding(
      padding: EdgeInsets.only(bottom: keyboard),
      child: SizedBox(
        height: MediaQuery.sizeOf(context).height * 0.85,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.xxl,
                0,
                AppSpacing.xxl,
                AppSpacing.md,
              ),
              child: Text(
                widget.title ?? AppStrings.chooseProduct,
                style: AppTypography.heading,
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.screen,
              ),
              child: TextField(
                controller: _search,
                autofocus: true,
                textInputAction: TextInputAction.search,
                decoration: InputDecoration(
                  hintText: AppStrings.searchProducts,
                  prefixIcon: Icon(Icons.search),
                ),
                onChanged: (_) {
                  _debounce?.cancel();
                  _debounce = Timer(const Duration(milliseconds: 200), _load);
                },
              ),
            ),
            const SizedBox(height: AppSpacing.sm),
            const Divider(),
            Expanded(
              child: items == null
                  ? const Center(child: CircularProgressIndicator())
                  : items.isEmpty
                  ? Center(
                      child: Padding(
                        padding: const EdgeInsets.all(AppSpacing.xxl),
                        child: Text(
                          _search.text.trim().isEmpty
                              ? AppStrings.noProductsToPick
                              : AppStrings.noPickMatches,
                          textAlign: TextAlign.center,
                          style: AppTypography.body.copyWith(
                            color: AppColors.textSecondary,
                          ),
                        ),
                      ),
                    )
                  : ListView.builder(
                      itemCount: items.length,
                      itemBuilder: (_, i) {
                        final item = items[i];
                        final disabled =
                            widget.disableOutOfStock &&
                            item.product.stockQtyMilli == 0;
                        return Opacity(
                          opacity: disabled ? 0.45 : 1,
                          child: IgnorePointer(
                            ignoring: disabled,
                            child: ProductTile(
                              item: item,
                              onTap: () =>
                                  Navigator.of(context).pop(item.product),
                            ),
                          ),
                        );
                      },
                    ),
            ),
          ],
        ),
      ),
    );
  }
}
