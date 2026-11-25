import 'package:flutter/material.dart';

import '../../../core/constants/app_strings.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/utils/quantity.dart';
import '../../../core/widgets/money_text.dart';
import '../../../core/widgets/stock_badge.dart';
import '../../../models/product_query.dart';
import 'product_photo.dart';

/// One row on the Products list: photo, name, category, price, stock, badge.
class ProductTile extends StatelessWidget {
  const ProductTile({
    super.key,
    required this.item,
    required this.onTap,
    this.showBadge = true,
  });

  final ProductListItem item;
  final VoidCallback onTap;
  final bool showBadge;

  @override
  Widget build(BuildContext context) {
    final p = item.product;
    final subtitle =
        '${item.categoryName ?? AppStrings.uncategorized} · '
        '${AppStrings.perUnit(p.unit.singular)}';

    return Material(
      color: AppColors.surface,
      child: InkWell(
        onTap: onTap,
        child: Container(
          constraints: const BoxConstraints(minHeight: AppSizes.listRow),
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.screen,
            vertical: AppSpacing.md,
          ),
          decoration: const BoxDecoration(
            border: Border(bottom: BorderSide(color: AppColors.border)),
          ),
          child: Row(
            children: [
              ProductPhoto(path: p.imagePath),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                flex: 2,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      p.name,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: AppTypography.bodyStrong,
                    ),
                    const SizedBox(height: 2),
                    Text(
                      subtitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTypography.caption,
                    ),
                    if (showBadge) ...[
                      const SizedBox(height: AppSpacing.sm),
                      StockBadge(state: p.stockState),
                    ],
                  ],
                ),
              ),
              const SizedBox(width: AppSpacing.md),
              // At most a third of the row, so the name keeps its room.
              Flexible(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    MoneyText(
                      p.sellingPriceCentavos,
                      textAlign: TextAlign.end,
                    ),
                    const SizedBox(height: 2),
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerRight,
                      child: Text(
                        Quantity.format(p.stockQtyMilli, p.unit),
                        style: AppTypography.numeric(AppTypography.caption),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
