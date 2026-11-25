import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/constants/app_strings.dart';
import '../../core/utils/money.dart';
import '../../core/utils/quantity.dart';
import '../../models/product.dart';
import '../../providers/session_provider.dart';
import '../../repositories/inventory_repository.dart';
import 'widgets/add_stock_sheet.dart';
import 'widgets/product_picker_sheet.dart';
import 'widgets/reduce_stock_sheet.dart';

/// Entry points used by Home and Product detail.
abstract final class StockActions {
  /// Opens Add stock for [product], or a product picker first when null.
  static Future<void> addStock(BuildContext context, {Product? product}) async {
    final session = context.read<SessionProvider>().session;
    final messenger = ScaffoldMessenger.of(context);
    final p =
        product ?? await showProductPicker(context, products: session.products);
    if (p == null || !context.mounted) return;
    final change = await showAddStockSheet(
      context,
      product: p,
      inventory: session.inventory,
    );
    if (change != null) _announce(messenger, change);
  }

  /// Opens Reduce stock for [product], or a product picker first when null.
  static Future<void> reduceStock(
    BuildContext context, {
    Product? product,
  }) async {
    final session = context.read<SessionProvider>().session;
    final messenger = ScaffoldMessenger.of(context);
    final p =
        product ??
        await showProductPicker(
          context,
          products: session.products,
          disableOutOfStock: true,
        );
    if (p == null || !context.mounted) return;
    final change = await showReduceStockSheet(
      context,
      product: p,
      inventory: session.inventory,
      sales: session.sales,
    );
    if (change != null) _announce(messenger, change);
  }

  static void _announce(ScaffoldMessengerState messenger, StockChange c) {
    final sale = c.sale;
    final text = sale == null
        ? AppStrings.stockUpdated(
            Quantity.format(c.after.stockQtyMilli, c.after.unit),
          )
        : AppStrings.saleRecorded(
            sale.transactionNo,
            Money.format(sale.totalCentavos),
          );
    // Replace any earlier message instead of queueing behind it.
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(text)));
  }
}
