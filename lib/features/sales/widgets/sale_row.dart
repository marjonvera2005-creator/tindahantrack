import 'package:flutter/material.dart';

import '../../../core/constants/app_strings.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/utils/date_formats.dart';
import '../../../core/utils/date_utils.dart';
import '../../../core/widgets/money_text.dart';
import '../../../models/sale.dart';

/// One sale in a list: transaction no., time, item count, total, and a
/// "Reversed" tag. Used on Home and in Sales history.
class SaleRow extends StatelessWidget {
  const SaleRow({
    super.key,
    required this.sale,
    required this.now,
    this.last = false,
    this.timeOnly = false,
    this.onTap,
  });

  final Sale sale;
  final DateTime now;
  final bool last;

  /// Show "2:14 PM" instead of "Today, 2:14 PM" (lists grouped by day).
  final bool timeOnly;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final reversed = sale.isReversed;
    final when = timeOnly
        ? AppDateFormats.time.format(sale.transactionAt.toLocal())
        : AppDates.relative(sale.transactionAt, now);
    return InkWell(
      onTap: onTap,
      child: Container(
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
              flex: 3,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    sale.transactionNo,
                    style: AppTypography.numeric(AppTypography.bodyStrong),
                  ),
                  Text(
                    '$when · ${AppStrings.itemCount(sale.itemCount)}',
                    style: AppTypography.caption,
                  ),
                ],
              ),
            ),
            const SizedBox(width: AppSpacing.sm),
            Flexible(
              flex: 2,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  MoneyText(
                    sale.totalCentavos,
                    textAlign: TextAlign.end,
                    color: reversed ? AppColors.textSecondary : null,
                  ),
                  if (reversed)
                    Container(
                      margin: const EdgeInsets.only(top: 2),
                      padding: const EdgeInsets.symmetric(
                        horizontal: AppSpacing.sm,
                        vertical: 2,
                      ),
                      decoration: const BoxDecoration(
                        color: AppColors.dangerTint,
                        borderRadius: AppRadius.pillAll,
                      ),
                      child: Text(
                        AppStrings.reversedTag,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppTypography.caption.copyWith(
                          color: AppColors.dangerText,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
