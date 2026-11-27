import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../providers/staff_mode.dart';
import '../../../core/constants/app_strings.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_icons.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/utils/date_utils.dart';
import '../../../core/utils/money.dart';
import '../../../core/utils/quantity.dart';
import '../../../core/widgets/app_button.dart';
import '../../../core/widgets/confirm_sheet.dart';
import '../../../core/widgets/empty_state.dart';
import '../../../core/widgets/load_view.dart';
import '../../../core/widgets/section_header.dart';
import '../../../core/widgets/stock_badge.dart';
import '../../../models/enums.dart';
import '../../../models/product.dart';
import '../../../models/stock_movement.dart';
import '../../../providers/session_provider.dart';
import '../../inventory/stock_actions.dart';
import '../providers/product_detail_provider.dart';
import '../widgets/product_photo.dart';
import 'product_form_screen.dart';

/// Product detail (P02): stock, prices, and the full stock history.
class ProductDetailScreen extends StatelessWidget {
  const ProductDetailScreen({super.key, required this.productId});

  final String productId;

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider(
      create: (ctx) =>
          ProductDetailProvider(ctx.read<SessionProvider>().session, productId),
      child: const _ProductDetailView(),
    );
  }
}

enum _Menu { archive, restore, deleteForever }

class _ProductDetailView extends StatelessWidget {
  const _ProductDetailView();

  Future<void> _archive(BuildContext context, Product p) async {
    final stockLeft = p.stockQtyMilli > 0
        ? Quantity.format(p.stockQtyMilli, p.unit)
        : null;
    final ok = await ConfirmSheet.show(
      context,
      title: AppStrings.deleteProductTitle,
      message: AppStrings.archiveConfirmMessage(p.name, stockLeft),
      confirmLabel: AppStrings.archiveProduct,
      isDanger: true,
    );
    if (!ok || !context.mounted) return;
    final repo = context.read<ProductDetailProvider>().session.products;
    final result = await repo.archive(p.id);
    if (!context.mounted) return;
    _snack(
      context,
      result.isOk ? AppStrings.productArchived : AppStrings.saveFailed,
    );
  }

  Future<void> _restore(BuildContext context, Product p) async {
    final repo = context.read<ProductDetailProvider>().session.products;
    final result = await repo.restore(p.id);
    if (!context.mounted) return;
    _snack(
      context,
      result.isOk ? AppStrings.productRestored : AppStrings.saveFailed,
    );
  }

  Future<void> _deleteForever(BuildContext context, Product p) async {
    final ok = await ConfirmSheet.show(
      context,
      title: AppStrings.deleteForeverTitle,
      message: AppStrings.deleteForeverMessage(p.name),
      confirmLabel: AppStrings.deleteForever,
      isDanger: true,
    );
    if (!ok || !context.mounted) return;
    final repo = context.read<ProductDetailProvider>().session.products;
    final messenger = ScaffoldMessenger.of(context);
    final navigator = Navigator.of(context);
    final result = await repo.deleteForever(p.id);
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(
            result.isOk
                ? AppStrings.productDeletedForever
                : AppStrings.saveFailed,
          ),
        ),
      );
    if (result.isOk) navigator.pop();
  }

  void _snack(BuildContext context, String text) =>
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<ProductDetailProvider>();
    final product = provider.data?.item?.product;

    return Scaffold(
      appBar: AppBar(
        title: Text(AppStrings.productDetails),
        actions: [
          // A product deleted forever can only be looked at (it can still
          // be opened from an old alert or a past sale).
          // Staff only look: no editing, deleting or restoring.
          if (product != null && product.deletedAt == null && !context.isStaff) ...[
            IconButton(
              tooltip: AppStrings.editProduct,
              icon: const Icon(Icons.edit_outlined),
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => ProductFormScreen(productId: product.id),
                ),
              ),
            ),
            PopupMenuButton<_Menu>(
              onSelected: (m) => switch (m) {
                _Menu.archive => _archive(context, product),
                _Menu.restore => _restore(context, product),
                _Menu.deleteForever => _deleteForever(context, product),
              },
              itemBuilder: (_) => [
                if (product.status == ProductStatus.active)
                  PopupMenuItem(
                    value: _Menu.archive,
                    child: ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: Icon(
                        Icons.delete_outline,
                        color: AppColors.danger,
                      ),
                      title: Text(AppStrings.archiveProduct),
                    ),
                  )
                else ...[
                  PopupMenuItem(
                    value: _Menu.restore,
                    child: ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: Icon(Icons.restore_from_trash_outlined),
                      title: Text(AppStrings.restoreProduct),
                    ),
                  ),
                  PopupMenuItem(
                    value: _Menu.deleteForever,
                    child: ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: Icon(
                        Icons.delete_forever_outlined,
                        color: AppColors.danger,
                      ),
                      title: Text(AppStrings.deleteForever),
                    ),
                  ),
                ],
              ],
            ),
          ],
        ],
      ),
      body: LoadView<ProductDetailData>(
        provider: provider,
        errorMessage: AppStrings.loadProductsFailed,
        builder: (context, data) {
          final item = data.item;
          if (item == null) {
            return EmptyState(
              icon: AppIcons.package,
              title: AppStrings.productNotFound,
              message: '',
            );
          }
          return _Body(
            product: item.product,
            categoryName: item.categoryName,
            movements: data.movements,
            hasMore: data.hasMoreMovements,
            onShowMore: provider.showMore,
            onRestore: () => _restore(context, item.product),
            onDeleteForever: () => _deleteForever(context, item.product),
          );
        },
      ),
    );
  }
}

class _Body extends StatelessWidget {
  const _Body({
    required this.product,
    required this.categoryName,
    required this.movements,
    required this.hasMore,
    required this.onShowMore,
    required this.onRestore,
    required this.onDeleteForever,
  });

  final Product product;
  final String? categoryName;
  final List<StockMovement> movements;
  final bool hasMore;
  final VoidCallback onShowMore;
  final VoidCallback onRestore;
  final VoidCallback onDeleteForever;

  @override
  Widget build(BuildContext context) {
    final p = product;
    final gone = p.deletedAt != null;
    final archived = p.status == ProductStatus.archived;
    final now = DateTime.now();
    final staff = context.isStaff;

    return ListView(
      padding: const EdgeInsets.only(bottom: AppSpacing.xxxl),
      children: [
        if (gone)
          Container(
            color: AppColors.dangerTint,
            padding: const EdgeInsets.all(AppSpacing.lg),
            child: Row(
              children: [
                const Icon(
                  Icons.delete_forever_outlined,
                  color: AppColors.dangerText,
                ),
                const SizedBox(width: AppSpacing.md),
                Expanded(
                  child: Text(
                    AppStrings.deletedForeverBanner,
                    style: AppTypography.body.copyWith(
                      color: AppColors.dangerText,
                    ),
                  ),
                ),
              ],
            ),
          )
        else if (archived && !staff)
          Container(
            color: AppColors.warningTint,
            padding: const EdgeInsets.all(AppSpacing.lg),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Icon(
                      Icons.delete_outline,
                      color: AppColors.warningText,
                    ),
                    const SizedBox(width: AppSpacing.md),
                    Expanded(
                      child: Text(
                        AppStrings.archivedBanner,
                        style: AppTypography.body.copyWith(
                          color: AppColors.warningText,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.md),
                Row(
                  children: [
                    Expanded(
                      child: AppButton.secondary(
                        label: AppStrings.restoreProduct,
                        icon: Icons.restore_from_trash_outlined,
                        onPressed: onRestore,
                      ),
                    ),
                    const SizedBox(width: AppSpacing.md),
                    Expanded(
                      child: AppButton.danger(
                        label: AppStrings.deleteForever,
                        large: false,
                        onPressed: onDeleteForever,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        Padding(
          padding: const EdgeInsets.all(AppSpacing.screen),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              ProductPhoto(path: p.imagePath, size: 96),
              const SizedBox(width: AppSpacing.lg),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(p.name, style: AppTypography.title),
                    const SizedBox(height: AppSpacing.xs),
                    Text(
                      categoryName ?? AppStrings.uncategorized,
                      style: AppTypography.caption,
                    ),
                    if (!archived) ...[
                      const SizedBox(height: AppSpacing.sm),
                      StockBadge(state: p.stockState),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
        Card(
          margin: AppSpacing.screenPadding,
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.lg),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  Quantity.format(p.stockQtyMilli, p.unit),
                  style: AppTypography.numeric(AppTypography.display),
                ),
                const SizedBox(height: AppSpacing.xs),
                Text(
                  p.minStockMilli > 0
                      ? AppStrings.alertWhen(
                          Quantity.format(p.minStockMilli, p.unit),
                        )
                      : AppStrings.noAlertLevel,
                  style: AppTypography.caption,
                ),
                if (p.barcode case final code?)
                  Text(
                    AppStrings.barcodeValue(code),
                    style: AppTypography.caption,
                  ),
                if (!archived && !staff) ...[
                  const SizedBox(height: AppSpacing.lg),
                  Row(
                    children: [
                      Expanded(
                        child: AppButton.primary(
                          label: AppStrings.addStock,
                          icon: Icons.add,
                          large: false,
                          onPressed: () =>
                              StockActions.addStock(context, product: p),
                        ),
                      ),
                      const SizedBox(width: AppSpacing.md),
                      Expanded(
                        child: AppButton.secondary(
                          label: AppStrings.reduceStock,
                          icon: Icons.remove,
                          onPressed: p.stockQtyMilli == 0
                              ? null
                              : () => StockActions.reduceStock(
                                  context,
                                  product: p,
                                ),
                        ),
                      ),
                    ],
                  ),
                ],
              ],
            ),
          ),
        ),
        const SizedBox(height: AppSpacing.section),
        Card(
          margin: AppSpacing.screenPadding,
          child: Column(
            children: [
              _InfoRow(
                label: AppStrings.sellingPriceLabel,
                value: Money.format(p.sellingPriceCentavos),
              ),
              if (!staff)
              _InfoRow(
                label: AppStrings.purchaseCostLabel,
                value: p.purchasePriceCentavos == 0
                    ? AppStrings.costNotSet
                    : Money.format(p.purchasePriceCentavos),
              ),
              if (p.purchasePriceCentavos > 0 && !staff)
                _InfoRow(label: AppStrings.profitPerUnit, value: _profit(p)),
              _InfoRow(label: AppStrings.unitLabel, value: p.unit.plural),
              if (p.hasPack)
                _InfoRow(
                  label: AppStrings.packLabel,
                  value: AppStrings.packSummary(
                    p.packName!,
                    Quantity.format(p.packSizeMilli!, p.unit),
                    p.packPriceCentavos == null
                        ? null
                        : Money.format(p.packPriceCentavos!),
                  ),
                ),
              _InfoRow(
                label: AppStrings.lastUpdated,
                value: AppDates.relative(p.updatedAt, now),
                last: true,
              ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.section),
        SectionHeader(title: AppStrings.stockHistory),
        const SizedBox(height: AppSpacing.sm),
        if (movements.isEmpty)
          Padding(
            padding: AppSpacing.screenPadding,
            child: Text(
              AppStrings.noStockHistory,
              style: AppTypography.caption,
            ),
          )
        else
          Card(
            margin: AppSpacing.screenPadding,
            child: Column(
              children: [
                for (var i = 0; i < movements.length; i++)
                  MovementRow(
                    movement: movements[i],
                    unit: p.unit,
                    now: now,
                    last: i == movements.length - 1,
                  ),
              ],
            ),
          ),
        if (hasMore)
          Padding(
            padding: const EdgeInsets.all(AppSpacing.sm),
            child: AppButton.text(
              label: AppStrings.showMore,
              expand: true,
              onPressed: onShowMore,
            ),
          ),
      ],
    );
  }

  static String _profit(Product p) {
    final profit = p.sellingPriceCentavos - p.purchasePriceCentavos;
    final pct = profit * 1000 ~/ p.sellingPriceCentavos; // tenths of percent
    final sign = pct < 0 ? '-' : '';
    final abs = pct.abs();
    return '${Money.format(profit)} ($sign${abs ~/ 10}.${abs % 10}%)';
  }
}

class _InfoRow extends StatelessWidget {
  const _InfoRow({required this.label, required this.value, this.last = false});

  final String label;
  final String value;
  final bool last;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.lg,
        vertical: AppSpacing.md,
      ),
      decoration: BoxDecoration(
        border: last
            ? null
            : const Border(bottom: BorderSide(color: AppColors.border)),
      ),
      child: Row(
        children: [
          Expanded(
            child: Text(
              label,
              style: AppTypography.body.copyWith(
                color: AppColors.textSecondary,
              ),
            ),
          ),
          const SizedBox(width: AppSpacing.md),
          Flexible(
            child: Text(
              value,
              textAlign: TextAlign.end,
              style: AppTypography.numeric(AppTypography.bodyStrong),
            ),
          ),
        ],
      ),
    );
  }
}

/// One stock change: type, signed quantity, before -> after, reason, time.
class MovementRow extends StatelessWidget {
  const MovementRow({
    super.key,
    required this.movement,
    required this.unit,
    required this.now,
    this.productName,
    this.last = false,
  });

  final StockMovement movement;
  final ProductUnit unit;
  final DateTime now;
  final String? productName;
  final bool last;

  @override
  Widget build(BuildContext context) {
    final m = movement;
    final up = m.quantityChangeMilli > 0;
    final reason = m.reason;
    final title = productName ?? AppStrings.movementLabel(m.type);
    final detail = [
      if (productName != null) AppStrings.movementLabel(m.type),
      '${Quantity.format(m.previousQtyMilli, unit, withUnit: false)} → '
          '${Quantity.format(m.newQtyMilli, unit)}',
      if (reason != null && reason.isNotEmpty) reason,
    ].join(' · ');

    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.lg,
        vertical: AppSpacing.md,
      ),
      decoration: BoxDecoration(
        border: last
            ? null
            : const Border(bottom: BorderSide(color: AppColors.border)),
      ),
      child: Row(
        children: [
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              color: up ? AppColors.successTint : AppColors.warningTint,
              shape: BoxShape.circle,
            ),
            child: Icon(
              up ? Icons.arrow_upward : Icons.arrow_downward,
              size: 18,
              color: up ? AppColors.successText : AppColors.warningText,
            ),
          ),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTypography.bodyStrong,
                ),
                Text(
                  detail,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: AppTypography.caption,
                ),
                Text(
                  AppDates.relative(m.createdAt, now),
                  style: AppTypography.caption,
                ),
              ],
            ),
          ),
          const SizedBox(width: AppSpacing.sm),
          Text(
            Quantity.formatSigned(m.quantityChangeMilli, unit),
            style: AppTypography.numeric(AppTypography.bodyStrong).copyWith(
              color: up ? AppColors.successText : AppColors.textPrimary,
            ),
          ),
        ],
      ),
    );
  }
}
